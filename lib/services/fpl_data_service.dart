import 'dart:convert';
import 'dart:async';
import 'dart:math';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:lineupgenius/models/player.dart';
import 'package:lineupgenius/models/team.dart';
import 'package:lineupgenius/models/fixture.dart';
import 'package:lineupgenius/services/api_service.dart';
import 'package:lineupgenius/services/auth_service.dart';
import 'package:lineupgenius/services/realtime_service.dart';
import 'package:lineupgenius/services/notification_service.dart';

class FPLDataService {
  static final FPLDataService _instance = FPLDataService._internal();
  factory FPLDataService() => _instance;
  FPLDataService._internal();

  final APIService _api = APIService();
  final AuthService _auth = AuthService();
  final RealtimeService _realtime = RealtimeService();
  final NotificationService _notifications = NotificationService();

  // Stream controllers for reactive data
  final StreamController<List<Player>> _playersController = 
      StreamController<List<Player>>.broadcast();
  final StreamController<FPLTeam> _teamController = 
      StreamController<FPLTeam>.broadcast();
  final StreamController<List<Fixture>> _fixturesController = 
      StreamController<List<Fixture>>.broadcast();
  final StreamController<Map<String, dynamic>> _liveDataController = 
      StreamController<Map<String, dynamic>>.broadcast();

  // Public streams
  Stream<List<Player>> get playersStream => _playersController.stream;
  Stream<FPLTeam> get teamStream => _teamController.stream;
  Stream<List<Fixture>> get fixturesStream => _fixturesController.stream;
  Stream<Map<String, dynamic>> get liveDataStream => _liveDataController.stream;

  bool _isInitialized = false;
  Timer? _refreshTimer;
  final Random _random = Random();
  
  // Static data for fallback
  final List<String> _teams = [
    'Arsenal', 'Aston Villa', 'Brighton', 'Bournemouth', 'Chelsea', 'Crystal Palace',
    'Everton', 'Fulham', 'Liverpool', 'Luton Town', 'Man City', 'Man Utd',
    'Newcastle', 'Nottm Forest', 'Sheffield Utd', 'Tottenham', 'West Ham', 'Wolves',
    'Brentford', 'Burnley'
  ];
  
  // Cache for processed data
  List<Player>? _cachedPlayers;
  FPLTeam? _cachedTeam;
  List<Fixture>? _cachedFixtures;
  Map<String, dynamic>? _cachedBootstrap;
  DateTime? _lastDataRefresh;

  /// Initialize the service and all dependencies
  Future<void> initialize() async {
    if (_isInitialized) return;

    await _api.initialize();
    await _auth.loadStoredAuth();
    await _realtime.initialize();
    await _notifications.initialize();
    
    _setupRealtimeListeners();
    _startPeriodicRefresh();
    
    _isInitialized = true;
    print('FPL Data Service initialized with real-time integration');
  }

  void _setupRealtimeListeners() {
    // Listen to live score updates
    _realtime.liveScoresStream.listen((data) {
      _liveDataController.add(data);
      _updatePlayersWithLiveData(data);
    });

    // Listen to player updates
    _realtime.playerUpdatesStream.listen((update) {
      _handlePlayerUpdate(update);
    });

    // Listen to injury news
    _realtime.injuryNewsStream.listen((news) {
      _handleInjuryNews(news);
    });
  }

  void _startPeriodicRefresh() {
    _refreshTimer = Timer.periodic(const Duration(minutes: 15), (timer) async {
      await _refreshAllData();
    });
  }

  Future<void> _refreshAllData() async {
    try {
      // Refresh players data
      final players = await getAllPlayers();
      _playersController.add(players);

      // Refresh team data if authenticated
      if (_auth.isAuthenticated) {
        final team = await getUserTeam();
        _teamController.add(team);
      }

      // Refresh fixtures
      final fixtures = await getUpcomingFixtures();
      _fixturesController.add(fixtures);

      _lastDataRefresh = DateTime.now();
    } catch (e) {
      print('Error refreshing data: $e');
    }
  }

  Future<List<Player>> getAllPlayers() async {
    if (_cachedPlayers != null && _isDataFresh()) {
      return _cachedPlayers!;
    }
    
    try {
      // Try to fetch real data from API first
      final bootstrapData = await _api.getBootstrapData();
      _cachedBootstrap = bootstrapData;
      
      final players = await _processBootstrapPlayers(bootstrapData);
      _cachedPlayers = players;
      
      await _savePlayers(players);
      return players;
    } catch (e) {
      print('Failed to fetch real data, using cached: $e');
      
      // Fallback to cached data
      final prefs = await SharedPreferences.getInstance();
      final cached = prefs.getString('players_data');
      
      if (cached != null) {
        final List<dynamic> jsonList = jsonDecode(cached);
        _cachedPlayers = jsonList.map((json) => Player.fromJson(json)).toList();
        return _cachedPlayers!;
      }
      
      // Last resort: generate mock data
      _cachedPlayers = _generateMockPlayers();
      await _savePlayers(_cachedPlayers!);
      return _cachedPlayers!;
    }
  }

  Future<List<Player>> _processBootstrapPlayers(Map<String, dynamic> bootstrap) async {
    final elements = bootstrap['elements'] as List;
    final teams = bootstrap['teams'] as List;
    final positions = bootstrap['element_types'] as List;
    
    final teamMap = {for (var team in teams) team['id']: team['name']};
    final positionMap = {for (var pos in positions) pos['id']: pos['singular_name_short']};
    
    final players = <Player>[];
    
    for (final element in elements) {
      // Get advanced stats from Understat
      final understatData = await _api.getUnderstatData(element['id'].toString());
      
      // Get social sentiment
      final sentiment = await _api.getSocialSentiment(
        '${element['first_name']} ${element['second_name']}'
      );
      
      final player = Player(
        id: element['id'],
        name: '${element['first_name']} ${element['second_name']}',
        position: positionMap[element['element_type']] ?? 'Unknown',
        team: teamMap[element['team']] ?? 'Unknown',
        price: (element['now_cost'] / 10.0),
        totalPoints: element['total_points'],
        predictedPoints: _calculateAIPredictedPoints(element, understatData, sentiment),
        confidence: _calculatePredictionConfidence(element, understatData),
        form: element['form']?.toString() ?? '0.0',
        selectedBy: element['selected_by_percent'],
        isAvailable: element['status'] == 'a',
        fixtureStrength: _calculateFixtureStrength(element['team'], bootstrap),
        imageUrl: 'https://resources.premierleague.com/premierleague/photos/players/110x140/p${element['photo']?.replaceAll('.jpg', '.png') ?? ''}',
        // Advanced stats
        expectedGoals: double.tryParse(understatData['xG'] ?? '0') ?? 0.0,
        expectedAssists: double.tryParse(understatData['xA'] ?? '0') ?? 0.0,
        sentimentScore: sentiment['overall_sentiment'] ?? 0.0,
        injuryRisk: _calculateInjuryRisk(element),
        valueRating: _calculateValueRating(element),
      );
      
      players.add(player);
    }
    
    return players;
  }

  double _calculateAIPredictedPoints(
    Map<String, dynamic> element,
    Map<String, dynamic> understatData,
    Map<String, dynamic> sentiment,
  ) {
    // AI-enhanced prediction algorithm
    final basePoints = (element['ep_next'] ?? 0.0).toDouble();
    final form = double.tryParse(element['form']?.toString() ?? '0') ?? 0.0;
    final xG = double.tryParse(understatData['xG'] ?? '0') ?? 0.0;
    final xA = double.tryParse(understatData['xA'] ?? '0') ?? 0.0;
    final sentimentBoost = (sentiment['overall_sentiment'] ?? 0.0) * 2.0;
    
    // Weather impact (mock calculation)
    final weatherImpact = _calculateWeatherImpact(element['team']);
    
    // Fixture difficulty
    final fixtureRating = _calculateNextFixtureRating(element['team']);
    
    final predicted = (basePoints * 0.4) + 
                     (form * 0.3) + 
                     ((xG + xA) * 0.2) + 
                     (sentimentBoost * 0.05) + 
                     (weatherImpact * 0.03) + 
                     (fixtureRating * 0.02);
    
    return predicted.clamp(0.0, 20.0);
  }

  double _calculatePredictionConfidence(
    Map<String, dynamic> element,
    Map<String, dynamic> understatData,
  ) {
    final minutesPlayed = element['minutes'] ?? 0;
    final gamesPlayed = (minutesPlayed / 90).round();
    final dataReliability = understatData['confidence_score'] ?? 0.5;
    
    // More games played = higher confidence
    final gameConfidence = (gamesPlayed / 20.0).clamp(0.0, 1.0);
    
    return ((gameConfidence * 0.7) + (dataReliability * 0.3)).clamp(0.3, 0.95);
  }

  double _calculateWeatherImpact(int teamId) {
    // Mock weather impact calculation
    // In reality, this would use weather data from APIService
    return (teamId % 5) * 0.1 - 0.2; // -0.2 to +0.3 impact
  }

  double _calculateNextFixtureRating(int teamId) {
    // Mock fixture difficulty rating
    return (teamId % 6) * 0.5; // 0 to 2.5 rating
  }

  double _calculateFixtureStrength(int teamId, Map<String, dynamic> bootstrap) {
    // Calculate based on upcoming fixtures
    final events = bootstrap['events'] as List;
    final currentGW = events.firstWhere((e) => e['is_current'] == true);
    
    // Mock calculation for demo
    return 1.0 + (teamId % 4); // 1.0 to 4.0
  }

  double _calculateInjuryRisk(Map<String, dynamic> element) {
    final status = element['status'];
    final chanceOfPlayingThisRound = element['chance_of_playing_this_round'];
    
    if (status != 'a') return 1.0; // High risk if not available
    if (chanceOfPlayingThisRound != null && chanceOfPlayingThisRound < 75) {
      return 0.7;
    }
    
    return 0.1; // Low risk
  }

  double _calculateValueRating(Map<String, dynamic> element) {
    final points = element['total_points'] ?? 0;
    final cost = (element['now_cost'] ?? 40) / 10.0;
    
    return points / cost; // Points per million
  }

  List<Player> _generateMockPlayers() {
    // Fallback mock data generation (simplified version of original)
    final players = <Player>[];
    final teams = ['Arsenal', 'Liverpool', 'Man City', 'Chelsea', 'Tottenham'];
    final positions = ['GKP', 'DEF', 'MID', 'FWD'];
    
    for (int i = 1; i <= 100; i++) {
      players.add(Player(
        id: i,
        name: 'Player $i',
        position: positions[i % positions.length],
        team: teams[i % teams.length],
        price: 5.0 + (i % 10),
        totalPoints: 50 + (i % 100),
        predictedPoints: 3.0 + (i % 8),
        confidence: 0.5 + ((i % 5) * 0.1),
        form: '4.${i % 10}',
        selectedBy: i % 50,
        isAvailable: i % 10 != 0,
        fixtureStrength: 1.0 + (i % 4),
        imageUrl: 'https://via.placeholder.com/100x100?text=P$i',
      ));
    }
    
    return players;
  }

  bool _isDataFresh() {
    if (_lastDataRefresh == null) return false;
    return DateTime.now().difference(_lastDataRefresh!).inMinutes < 10;
  }

  void _updatePlayersWithLiveData(Map<String, dynamic> liveData) async {
    if (_cachedPlayers == null) return;
    
    final playerPoints = liveData['player_points'] as Map<String, dynamic>?;
    if (playerPoints == null) return;
    
    bool hasUpdates = false;
    
    for (int i = 0; i < _cachedPlayers!.length; i++) {
      final player = _cachedPlayers![i];
      final livePoints = playerPoints[player.id.toString()];
      
      if (livePoints != null) {
        final currentLivePoints = (livePoints['total_points'] ?? 0) as int;
        
        // Update player with live performance data
        _cachedPlayers![i] = player.copyWith(
          totalPoints: player.totalPoints + currentLivePoints,
          livePoints: currentLivePoints,
        );
        
        hasUpdates = true;
      }
    }
    
    if (hasUpdates) {
      _playersController.add(_cachedPlayers!);
    }
  }

  void _handlePlayerUpdate(Map<String, dynamic> update) async {
    if (_cachedPlayers == null) return;
    
    final playerId = update['player_id'] as int?;
    if (playerId == null) return;
    
    final playerIndex = _cachedPlayers!.indexWhere((p) => p.id == playerId);
    if (playerIndex == -1) return;
    
    final player = _cachedPlayers![playerIndex];
    
    // Update player based on real-time data
    _cachedPlayers![playerIndex] = player.copyWith(
      price: player.price + (update['price_change'] ?? 0.0),
      isAvailable: update['status'] == 'available',
      injuryRisk: update['status'] == 'injured' ? 1.0 : player.injuryRisk,
      news: update['news'],
      status: update['status'],
    );
    
    _playersController.add(_cachedPlayers!);
  }
  
  void _handleInjuryNews(Map<String, dynamic> news) async {
    final playerId = news['player_id'] as int?;
    final severity = news['severity'] as String?;
    
    if (_cachedPlayers == null || playerId == null) return;
    
    final playerIndex = _cachedPlayers!.indexWhere((p) => p.id == playerId);
    if (playerIndex == -1) return;
    
    // Update injury risk based on severity
    final player = _cachedPlayers![playerIndex];
    double newInjuryRisk = 0.1;
    
    switch (severity) {
      case 'major':
        newInjuryRisk = 1.0;
        break;
      case 'minor':
        newInjuryRisk = 0.5;
        break;
      case 'doubtful':
        newInjuryRisk = 0.7;
        break;
    }
    
    _cachedPlayers![playerIndex] = player.copyWith(
      predictedPoints: player.predictedPoints * (1.0 - newInjuryRisk * 0.5),
      isAvailable: severity != 'major',
      injuryRisk: newInjuryRisk,
      news: news['news_text'],
    );
    
    _playersController.add(_cachedPlayers!);
  }

  List<Player> _generatePlayers() {
    final players = <Player>[];
    int playerId = 1;
    
    // Generate players for each position
    for (final position in ['GKP', 'DEF', 'MID', 'FWD']) {
      final positionCount = position == 'GKP' ? 20 : (position == 'DEF' ? 60 : (position == 'MID' ? 80 : 40));
      
      for (int i = 0; i < positionCount; i++) {
        final name = '$position Player ${i + 1}';
        final team = _teams[_random.nextInt(_teams.length)];
        
        players.add(Player(
          id: playerId++,
          name: name,
          position: position,
          team: team,
          price: _generatePrice(position),
          totalPoints: _random.nextInt(150) + 10,
          predictedPoints: _generatePredictedPoints(position),
          confidence: 0.6 + _random.nextDouble() * 0.35,
          form: _generateForm(),
          selectedBy: _random.nextInt(50),
          isAvailable: _random.nextBool() || _random.nextBool(), // 75% available
          fixtureStrength: 1.0 + _random.nextDouble() * 4.0,
          imageUrl: 'https://via.placeholder.com/100x100/00A86B/FFFFFF?text=${position[0]}',
        ));
      }
    }
    
    return players;
  }
  
  double _generatePrice(String position) {
    switch (position) {
      case 'GKP':
        return 4.0 + _random.nextDouble() * 3.0; // 4.0-7.0
      case 'DEF':
        return 4.0 + _random.nextDouble() * 4.0; // 4.0-8.0
      case 'MID':
        return 4.5 + _random.nextDouble() * 9.5; // 4.5-14.0
      case 'FWD':
        return 5.0 + _random.nextDouble() * 10.0; // 5.0-15.0
      default:
        return 5.0;
    }
  }
  
  double _generatePredictedPoints(String position) {
    switch (position) {
      case 'GKP':
        return 2.0 + _random.nextDouble() * 4.0; // 2-6 points
      case 'DEF':
        return 2.0 + _random.nextDouble() * 6.0; // 2-8 points
      case 'MID':
        return 3.0 + _random.nextDouble() * 12.0; // 3-15 points
      case 'FWD':
        return 2.0 + _random.nextDouble() * 13.0; // 2-15 points
      default:
        return 5.0;
    }
  }
  
  String _generateForm() {
    final forms = ['5.0', '4.8', '4.5', '4.2', '4.0', '3.8', '3.5', '3.2', '3.0', '2.8'];
    return forms[_random.nextInt(forms.length)];
  }

  Future<FPLTeam> getUserTeam() async {
    if (_cachedTeam != null) return _cachedTeam!;
    
    final prefs = await SharedPreferences.getInstance();
    final cached = prefs.getString('user_team');
    
    if (cached != null) {
      final json = jsonDecode(cached);
      _cachedTeam = FPLTeam.fromJson(json);
      return _cachedTeam!;
    }
    
    final players = await getAllPlayers();
    _cachedTeam = _generateUserTeam(players);
    await _saveUserTeam(_cachedTeam!);
    return _cachedTeam!;
  }

  FPLTeam _generateUserTeam(List<Player> allPlayers) {
    final squad = <Player>[];
    
    // Select balanced team within budget
    final gkps = allPlayers.where((p) => p.isGoalkeeper).take(2).toList();
    final defs = allPlayers.where((p) => p.isDefender).take(5).toList();
    final mids = allPlayers.where((p) => p.isMidfielder).take(5).toList();
    final fwds = allPlayers.where((p) => p.isForward).take(3).toList();
    
    squad.addAll(gkps);
    squad.addAll(defs);
    squad.addAll(mids);
    squad.addAll(fwds);
    
    return FPLTeam(
      squad: squad,
      captainId: mids.first.id,
      viceCaptainId: fwds.first.id,
      budget: 100.0,
      freeTransfers: 1,
      totalPoints: _random.nextInt(1500) + 500,
      predictedPoints: squad.take(11).fold(0.0, (sum, p) => sum + p.predictedPoints),
      formation: '3-4-3',
    );
  }

  Future<List<Fixture>> getUpcomingFixtures() async {
    if (_cachedFixtures != null && _isDataFresh()) return _cachedFixtures!;
    
    try {
      // In a real implementation, this would fetch from API
      _cachedFixtures = _generateMockFixtures();
      return _cachedFixtures!;
    } catch (e) {
      print('Failed to fetch fixtures: $e');
      _cachedFixtures = _generateMockFixtures();
      return _cachedFixtures!;
    }
  }

  List<Fixture> _generateMockFixtures() {
    final fixtures = <Fixture>[];
    final currentGameweek = 15;
    
    for (int gw = currentGameweek; gw <= currentGameweek + 5; gw++) {
      for (int i = 0; i < 10; i++) {
        final homeTeam = _teams[i * 2 % _teams.length];
        final awayTeam = _teams[(i * 2 + 1) % _teams.length];
        
        fixtures.add(Fixture(
          id: gw * 10 + i,
          homeTeam: homeTeam,
          awayTeam: awayTeam,
          kickoffTime: DateTime.now().add(Duration(days: (gw - currentGameweek) * 7 + i)),
          gameweek: gw,
          homeStrength: 2.0 + _random.nextDouble() * 2.0,
          awayStrength: 2.0 + _random.nextDouble() * 2.0,
          finished: false,
          weatherCondition: ['clear', 'cloudy', 'light_rain'][i % 3],
          temperature: 10.0 + _random.nextDouble() * 15.0,
          windSpeed: 5.0 + _random.nextDouble() * 15.0,
          difficultyRating: (i % 5) + 1,
        ));
      }
    }
    
    return fixtures;
  }

  Future<void> _savePlayers(List<Player> players) async {
    final prefs = await SharedPreferences.getInstance();
    final json = jsonEncode(players.map((p) => p.toJson()).toList());
    await prefs.setString('players_data', json);
  }

  Future<void> _saveUserTeam(FPLTeam team) async {
    final prefs = await SharedPreferences.getInstance();
    final json = jsonEncode(team.toJson());
    await prefs.setString('user_team', json);
  }

  /// Get AI-powered transfer recommendations
  Future<List<Player>> getRecommendedTransfers() async {
    final players = await getAllPlayers();
    final team = await getUserTeam();
    
    // AI-enhanced transfer recommendations
    final recommendations = players
        .where((p) => p.isAvailable)
        .where((p) => !team.squad.any((teamPlayer) => teamPlayer.id == p.id))
        .where((p) => p.predictedPoints > 6.0)
        .where((p) => p.confidence > 0.7)
        .where((p) => p.injuryRisk < 0.5)
        .toList()
        ..sort((a, b) => b.valueRating.compareTo(a.valueRating));
    
    return recommendations.take(8).toList();
  }

  /// Get top performing players with AI insights
  Future<List<Player>> getTopPerformers() async {
    final players = await getAllPlayers();
    
    // Sort by a combination of total points and predicted points
    players.sort((a, b) {
      final aScore = a.totalPoints + (a.predictedPoints * 5);
      final bScore = b.totalPoints + (b.predictedPoints * 5);
      return bScore.compareTo(aScore);
    });
    
    return players.take(15).toList();
  }

  /// Get differential picks (low ownership, high predicted points)
  Future<List<Player>> getDifferentialPicks() async {
    final players = await getAllPlayers();
    
    final differentials = players
        .where((p) => p.isAvailable)
        .where((p) => p.selectedBy < 10.0) // Less than 10% ownership
        .where((p) => p.predictedPoints > 5.0)
        .where((p) => p.confidence > 0.6)
        .toList()
        ..sort((a, b) => b.predictedPoints.compareTo(a.predictedPoints));
    
    return differentials.take(10).toList();
  }

  /// Get captain recommendations
  Future<List<Player>> getCaptainRecommendations() async {
    final players = await getAllPlayers();
    final team = await getUserTeam();
    
    final squadIds = team.squad.map((p) => p.id).toSet();
    
    final captainOptions = players
        .where((p) => squadIds.contains(p.id))
        .where((p) => !p.isGoalkeeper)
        .where((p) => p.isAvailable)
        .toList()
        ..sort((a, b) => b.predictedPoints.compareTo(a.predictedPoints));
    
    return captainOptions.take(5).toList();
  }

  /// Get players to watch (trending up)
  Future<List<Player>> getPlayersToWatch() async {
    final players = await getAllPlayers();
    
    final trending = players
        .where((p) => p.isAvailable)
        .where((p) => p.sentimentScore > 0.3) // Positive sentiment
        .where((p) => p.predictedPoints > 4.0)
        .toList()
        ..sort((a, b) => b.sentimentScore.compareTo(a.sentimentScore));
    
    return trending.take(12).toList();
  }

  /// Force refresh all data
  Future<void> forceRefresh() async {
    await _refreshAllData();
  }

  /// Get live match data
  Stream<Map<String, dynamic>> getLiveMatchData() {
    return _liveDataController.stream;
  }

  /// Subscribe to specific player updates
  void subscribeToPlayer(int playerId) {
    _realtime.subscribeToPlayer(playerId);
  }

  /// Unsubscribe from player updates
  void unsubscribeFromPlayer(int playerId) {
    _realtime.unsubscribeFromPlayer(playerId);
  }

  /// Get real-time connectivity status
  bool get isConnectedToRealtime => _realtime.isConnected;

  /// Get last data refresh time
  DateTime? get lastRefresh => _lastDataRefresh;

  /// Dispose and cleanup
  void dispose() {
    _refreshTimer?.cancel();
    _playersController.close();
    _teamController.close();
    _fixturesController.close();
    _liveDataController.close();
    _api.dispose();
    _realtime.dispose();
    _notifications.dispose();
  }
}