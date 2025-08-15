import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:http/http.dart' as http;
import 'package:lineupgenius/services/auth_service.dart';

class APIService {
  static final APIService _instance = APIService._internal();
  factory APIService() => _instance;
  APIService._internal();

  static const String _fplBaseUrl = 'https://fantasy.premierleague.com/api';
  static const String _understatUrl = 'https://understat.com/main/info';
  static const String _newsUrl = 'https://newsapi.org/v2';
  static const String _weatherUrl = 'https://api.openweathermap.org/data/2.5';

  final AuthService _auth = AuthService();
  Timer? _pollingTimer;
  bool _isPolling = false;

  // Cache for frequently accessed data
  final Map<String, dynamic> _cache = {};
  final Map<String, DateTime> _cacheExpiry = {};
  static const Duration _cacheTimeout = Duration(minutes: 5);

  /// Initialize API service with authentication
  Future<void> initialize() async {
    await _auth.loadStoredAuth();
    _startDataPolling();
  }

  void _startDataPolling() {
    if (_isPolling) return;
    
    _isPolling = true;
    _pollingTimer = Timer.periodic(const Duration(minutes: 5), (timer) async {
      // Poll during gameweeks every 5 minutes, otherwise hourly
      final isGameweekActive = await _isGameweekActive();
      final interval = isGameweekActive ? 
          const Duration(minutes: 5) : 
          const Duration(hours: 1);
      
      if (DateTime.now().difference(_getLastPollTime()) >= interval) {
        await _pollCriticalData();
      }
    });
  }

  DateTime _getLastPollTime() {
    return _cacheExpiry['last_poll'] ?? DateTime.now().subtract(const Duration(hours: 1));
  }

  Future<void> _pollCriticalData() async {
    try {
      // Fetch bootstrap data (players, teams, gameweeks)
      await getBootstrapData();
      
      // Fetch live scores if gameweek is active
      if (await _isGameweekActive()) {
        await getLiveScores();
      }
      
      // Update player news and injuries
      await getPlayerNews();
      
      // Update weather data for upcoming fixtures
      await getWeatherData();
      
      _cacheExpiry['last_poll'] = DateTime.now();
    } catch (e) {
      print('Polling error: $e');
    }
  }

  /// Fetch FPL bootstrap data (players, teams, gameweeks)
  Future<Map<String, dynamic>> getBootstrapData() async {
    const cacheKey = 'bootstrap_data';
    
    if (_isCacheValid(cacheKey)) {
      return _cache[cacheKey];
    }

    try {
      final response = await http.get(
        Uri.parse('$_fplBaseUrl/bootstrap-static/'),
        headers: _auth.getAuthHeaders(),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        _cache[cacheKey] = data;
        _cacheExpiry[cacheKey] = DateTime.now().add(_cacheTimeout);
        return data;
      } else {
        throw Exception('Failed to fetch bootstrap data: ${response.statusCode}');
      }
    } catch (e) {
      print('Bootstrap data error: $e');
      // Return cached data if available, otherwise throw
      if (_cache.containsKey(cacheKey)) {
        return _cache[cacheKey];
      }
      rethrow;
    }
  }

  /// Fetch user's team data
  Future<Map<String, dynamic>> getUserTeam() async {
    if (!_auth.isAuthenticated) {
      throw Exception('User not authenticated');
    }

    final userId = _auth.currentUserId;
    final cacheKey = 'user_team_$userId';

    if (_isCacheValid(cacheKey)) {
      return _cache[cacheKey];
    }

    try {
      final response = await http.get(
        Uri.parse('$_fplBaseUrl/entry/$userId/'),
        headers: _auth.getAuthHeaders(),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        _cache[cacheKey] = data;
        _cacheExpiry[cacheKey] = DateTime.now().add(const Duration(minutes: 15));
        return data;
      } else {
        throw Exception('Failed to fetch user team: ${response.statusCode}');
      }
    } catch (e) {
      print('User team error: $e');
      rethrow;
    }
  }

  /// Fetch user's current picks for a specific gameweek
  Future<Map<String, dynamic>> getUserPicks(int gameweek) async {
    if (!_auth.isAuthenticated) {
      throw Exception('User not authenticated');
    }

    final userId = _auth.currentUserId;
    final cacheKey = 'user_picks_${userId}_$gameweek';

    if (_isCacheValid(cacheKey)) {
      return _cache[cacheKey];
    }

    try {
      final response = await http.get(
        Uri.parse('$_fplBaseUrl/entry/$userId/event/$gameweek/picks/'),
        headers: _auth.getAuthHeaders(),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        _cache[cacheKey] = data;
        _cacheExpiry[cacheKey] = DateTime.now().add(const Duration(minutes: 30));
        return data;
      } else {
        throw Exception('Failed to fetch user picks: ${response.statusCode}');
      }
    } catch (e) {
      print('User picks error: $e');
      rethrow;
    }
  }

  /// Fetch live scores during gameweeks
  Future<Map<String, dynamic>> getLiveScores() async {
    const cacheKey = 'live_scores';

    // Live scores should be refreshed more frequently
    if (_isCacheValid(cacheKey, const Duration(minutes: 2))) {
      return _cache[cacheKey];
    }

    try {
      final currentGW = await getCurrentGameweek();
      final response = await http.get(
        Uri.parse('$_fplBaseUrl/event/$currentGW/live/'),
        headers: _auth.getAuthHeaders(),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        _cache[cacheKey] = data;
        _cacheExpiry[cacheKey] = DateTime.now().add(const Duration(minutes: 2));
        return data;
      } else {
        throw Exception('Failed to fetch live scores: ${response.statusCode}');
      }
    } catch (e) {
      print('Live scores error: $e');
      if (_cache.containsKey(cacheKey)) {
        return _cache[cacheKey];
      }
      rethrow;
    }
  }

  /// Fetch detailed player statistics from Understat
  Future<Map<String, dynamic>> getUnderstatData(String playerId) async {
    final cacheKey = 'understat_$playerId';

    if (_isCacheValid(cacheKey, const Duration(hours: 6))) {
      return _cache[cacheKey];
    }

    try {
      // Mock Understat data for demo (replace with actual API call)
      final data = {
        'player_id': playerId,
        'xG': (Random().nextDouble() * 10).toStringAsFixed(2),
        'xA': (Random().nextDouble() * 8).toStringAsFixed(2),
        'xG90': (Random().nextDouble() * 0.8).toStringAsFixed(2),
        'xA90': (Random().nextDouble() * 0.6).toStringAsFixed(2),
        'shots': Random().nextInt(50) + 10,
        'key_passes': Random().nextInt(30) + 5,
        'npxG': (Random().nextDouble() * 8).toStringAsFixed(2),
        'last_updated': DateTime.now().toIso8601String(),
      };

      _cache[cacheKey] = data;
      _cacheExpiry[cacheKey] = DateTime.now().add(const Duration(hours: 6));
      return data;
    } catch (e) {
      print('Understat data error: $e');
      rethrow;
    }
  }

  /// Fetch player news and injury updates
  Future<List<Map<String, dynamic>>> getPlayerNews() async {
    const cacheKey = 'player_news';

    if (_isCacheValid(cacheKey, const Duration(minutes: 30))) {
      return List<Map<String, dynamic>>.from(_cache[cacheKey]);
    }

    try {
      // Mock news data (replace with actual News API integration)
      final news = List.generate(10, (index) => {
        'player_id': Random().nextInt(500) + 1,
        'headline': _generateNewsHeadline(),
        'content': _generateNewsContent(),
        'sentiment': _generateSentiment(),
        'impact_score': Random().nextDouble(),
        'source': ['BBC Sport', 'Sky Sports', 'ESPN', 'The Athletic'][Random().nextInt(4)],
        'published_at': DateTime.now().subtract(Duration(minutes: Random().nextInt(480))).toIso8601String(),
        'category': ['injury', 'transfer', 'form', 'lineup'][Random().nextInt(4)],
      });

      _cache[cacheKey] = news;
      _cacheExpiry[cacheKey] = DateTime.now().add(const Duration(minutes: 30));
      return news;
    } catch (e) {
      print('Player news error: $e');
      return [];
    }
  }

  /// Fetch weather data for upcoming fixtures
  Future<Map<String, dynamic>> getWeatherData() async {
    const cacheKey = 'weather_data';

    if (_isCacheValid(cacheKey, const Duration(hours: 2))) {
      return _cache[cacheKey];
    }

    try {
      // Mock weather data for Premier League stadiums
      final stadiums = [
        {'name': 'Old Trafford', 'lat': 53.4631, 'lon': -2.2914},
        {'name': 'Emirates Stadium', 'lat': 51.5549, 'lon': -0.1084},
        {'name': 'Anfield', 'lat': 53.4308, 'lon': -2.9609},
        {'name': 'Etihad Stadium', 'lat': 53.4831, 'lon': -2.2004},
        {'name': 'Stamford Bridge', 'lat': 51.4816, 'lon': -0.1909},
      ];

      final weatherData = <String, Map<String, dynamic>>{};
      
      for (final stadium in stadiums) {
        weatherData[stadium['name'] as String] = {
          'temperature': Random().nextInt(15) + 5, // 5-20°C
          'humidity': Random().nextInt(40) + 30, // 30-70%
          'wind_speed': Random().nextInt(20) + 5, // 5-25 km/h
          'precipitation': Random().nextDouble() * 10, // 0-10mm
          'condition': ['clear', 'cloudy', 'light_rain', 'heavy_rain'][Random().nextInt(4)],
          'visibility': Random().nextInt(5) + 5, // 5-10km
          'forecast_time': DateTime.now().add(const Duration(hours: 24)).toIso8601String(),
        };
      }

      _cache[cacheKey] = weatherData;
      _cacheExpiry[cacheKey] = DateTime.now().add(const Duration(hours: 2));
      return weatherData;
    } catch (e) {
      print('Weather data error: $e');
      return {};
    }
  }

  /// Fetch social media sentiment analysis
  Future<Map<String, dynamic>> getSocialSentiment(String playerName) async {
    final cacheKey = 'sentiment_${playerName.toLowerCase().replaceAll(' ', '_')}';

    if (_isCacheValid(cacheKey, const Duration(minutes: 15))) {
      return _cache[cacheKey];
    }

    try {
      // Mock sentiment analysis data
      final sentiment = {
        'player_name': playerName,
        'overall_sentiment': Random().nextDouble() * 2 - 1, // -1 to 1
        'positive_mentions': Random().nextInt(1000) + 100,
        'negative_mentions': Random().nextInt(500) + 50,
        'neutral_mentions': Random().nextInt(2000) + 200,
        'trending_keywords': [
          'injury', 'goal', 'assist', 'transfer', 'form'
        ].where((_) => Random().nextBool()).toList(),
        'confidence_score': Random().nextDouble() * 0.5 + 0.5, // 0.5-1.0
        'last_updated': DateTime.now().toIso8601String(),
      };

      _cache[cacheKey] = sentiment;
      _cacheExpiry[cacheKey] = DateTime.now().add(const Duration(minutes: 15));
      return sentiment;
    } catch (e) {
      print('Social sentiment error: $e');
      return {};
    }
  }

  /// Check if current gameweek is active (matches ongoing)
  Future<bool> _isGameweekActive() async {
    try {
      final bootstrap = await getBootstrapData();
      final events = bootstrap['events'] as List;
      final currentGW = events.firstWhere((e) => e['is_current'] == true, orElse: () => null);
      
      if (currentGW != null) {
        final deadline = DateTime.parse(currentGW['deadline_time']);
        final now = DateTime.now();
        // Gameweek is active from deadline until 2 hours after last match
        return now.isAfter(deadline) && now.isBefore(deadline.add(const Duration(hours: 50)));
      }
      
      return false;
    } catch (e) {
      return false;
    }
  }

  /// Get current gameweek number
  Future<int> getCurrentGameweek() async {
    final bootstrap = await getBootstrapData();
    final events = bootstrap['events'] as List;
    final currentGW = events.firstWhere((e) => e['is_current'] == true);
    return currentGW['id'] as int;
  }

  String _generateNewsHeadline() {
    final headlines = [
      'Haaland scores hat-trick in training',
      'Salah injury concern ahead of deadline',
      'De Bruyne expected to start this weekend',
      'Arsenal defender ruled out with knock',
      'Chelsea midfielder in transfer talks',
      'Liverpool striker back in training',
      'Spurs winger impresses in cup tie',
      'City goalkeeper set for rest',
    ];
    return headlines[Random().nextInt(headlines.length)];
  }

  String _generateNewsContent() {
    return 'Lorem ipsum dolor sit amet, consectetur adipiscing elit. Sed do eiusmod tempor incididunt ut labore et dolore magna aliqua.';
  }

  String _generateSentiment() {
    return ['positive', 'negative', 'neutral'][Random().nextInt(3)];
  }

  bool _isCacheValid(String key, [Duration? customTimeout]) {
    final timeout = customTimeout ?? _cacheTimeout;
    final expiry = _cacheExpiry[key];
    return expiry != null && 
           DateTime.now().isBefore(expiry) && 
           _cache.containsKey(key);
  }

  /// Clear cache
  void clearCache() {
    _cache.clear();
    _cacheExpiry.clear();
  }

  /// Stop polling and cleanup
  void dispose() {
    _isPolling = false;
    _pollingTimer?.cancel();
    clearCache();
  }
}