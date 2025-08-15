class Fixture {
  final int id;
  final String homeTeam;
  final String awayTeam;
  final DateTime kickoffTime;
  final int gameweek;
  final double homeStrength;
  final double awayStrength;
  final int? homeScore;
  final int? awayScore;
  final bool finished;
  
  // Enhanced fixture data
  final String? weatherCondition;
  final double? temperature;
  final double? windSpeed;
  final double? precipitation;
  final int difficultyRating;
  final String? venue;
  final bool? isDoubleGameweek;
  final bool? isBlankGameweek;
  final DateTime? lastUpdated;
  final Map<String, dynamic>? liveStats;
  final List<String>? keyPlayers;
  final double? expectedGoals;
  final String? broadcastInfo;
  
  Fixture({
    required this.id,
    required this.homeTeam,
    required this.awayTeam,
    required this.kickoffTime,
    required this.gameweek,
    required this.homeStrength,
    required this.awayStrength,
    this.homeScore,
    this.awayScore,
    required this.finished,
    this.weatherCondition,
    this.temperature,
    this.windSpeed,
    this.precipitation,
    this.difficultyRating = 3,
    this.venue,
    this.isDoubleGameweek,
    this.isBlankGameweek,
    this.lastUpdated,
    this.liveStats,
    this.keyPlayers,
    this.expectedGoals,
    this.broadcastInfo,
  });
  
  double get homeAdvantage => homeStrength * 1.1; // 10% home advantage
  
  int get calculatedDifficultyRating {
    if (difficultyRating > 0) return difficultyRating;
    
    final avgStrength = (homeStrength + awayStrength) / 2;
    if (avgStrength >= 4.5) return 5; // Very Hard
    if (avgStrength >= 3.5) return 4; // Hard
    if (avgStrength >= 2.5) return 3; // Medium
    if (avgStrength >= 1.5) return 2; // Easy
    return 1; // Very Easy
  }
  
  // Weather impact on fixture
  double get weatherImpact {
    if (weatherCondition == null) return 0.0;
    
    double impact = 0.0;
    
    switch (weatherCondition) {
      case 'heavy_rain':
        impact = -0.3; // Negative impact on attacking play
        break;
      case 'light_rain':
        impact = -0.1;
        break;
      case 'snow':
        impact = -0.4;
        break;
      case 'clear':
        impact = 0.1; // Slight positive impact
        break;
      default:
        impact = 0.0;
    }
    
    // Wind speed impact
    if (windSpeed != null && windSpeed! > 15) {
      impact -= 0.1;
    }
    
    return impact;
  }
  
  // Temperature impact (extreme temperatures affect performance)
  double get temperatureImpact {
    if (temperature == null) return 0.0;
    
    if (temperature! < 0) return -0.2; // Very cold
    if (temperature! > 30) return -0.1; // Very hot
    if (temperature! >= 15 && temperature! <= 25) return 0.1; // Optimal
    
    return 0.0;
  }
  
  // Overall environmental impact on players
  double get environmentalImpact => weatherImpact + temperatureImpact;
  
  String get difficultyLabel {
    switch (calculatedDifficultyRating) {
      case 5: return 'Very Hard';
      case 4: return 'Hard';
      case 3: return 'Medium';
      case 2: return 'Easy';
      case 1: return 'Very Easy';
      default: return 'Unknown';
    }
  }
  
  String get weatherLabel {
    switch (weatherCondition) {
      case 'clear': return '☀️ Clear';
      case 'cloudy': return '☁️ Cloudy';
      case 'light_rain': return '🌦️ Light Rain';
      case 'heavy_rain': return '🌧️ Heavy Rain';
      case 'snow': return '❄️ Snow';
      case 'fog': return '🌫️ Foggy';
      default: return '🌤️ Unknown';
    }
  }
  
  String get temperatureLabel {
    if (temperature == null) return 'N/A';
    return '${temperature!.toStringAsFixed(0)}°C';
  }
  
  // Fixture timing analysis
  String get kickoffLabel {
    final hour = kickoffTime.hour;
    if (hour < 12) return 'Early Kickoff';
    if (hour < 15) return 'Afternoon Kickoff';
    if (hour < 18) return 'Late Afternoon';
    return 'Evening Kickoff';
  }
  
  // Time until kickoff
  Duration get timeUntilKickoff {
    return kickoffTime.difference(DateTime.now());
  }
  
  String get timeUntilKickoffLabel {
    final duration = timeUntilKickoff;
    
    if (duration.isNegative) {
      if (finished) return 'Finished';
      return 'Live';
    }
    
    if (duration.inDays > 0) {
      return '${duration.inDays}d ${duration.inHours % 24}h';
    }
    
    if (duration.inHours > 0) {
      return '${duration.inHours}h ${duration.inMinutes % 60}m';
    }
    
    return '${duration.inMinutes}m';
  }
  
  // AI recommendations for this fixture
  List<String> get aiInsights {
    final insights = <String>[];
    
    if (weatherImpact < -0.2) {
      insights.add('Weather may reduce attacking returns');
    }
    
    if (calculatedDifficultyRating >= 4) {
      insights.add('High difficulty - consider defensive players');
    }
    
    if (calculatedDifficultyRating <= 2) {
      insights.add('Great fixture for attacking players');
    }
    
    if (isDoubleGameweek == true) {
      insights.add('Double gameweek - excellent captain option');
    }
    
    if (isBlankGameweek == true) {
      insights.add('Blank gameweek - avoid these players');
    }
    
    return insights;
  }
  
  bool get isLive => !finished && DateTime.now().isAfter(kickoffTime);
  bool get isUpcoming => DateTime.now().isBefore(kickoffTime);
  
  Map<String, dynamic> toJson() => {
    'id': id,
    'homeTeam': homeTeam,
    'awayTeam': awayTeam,
    'kickoffTime': kickoffTime.toIso8601String(),
    'gameweek': gameweek,
    'homeStrength': homeStrength,
    'awayStrength': awayStrength,
    'homeScore': homeScore,
    'awayScore': awayScore,
    'finished': finished,
    'weatherCondition': weatherCondition,
    'temperature': temperature,
    'windSpeed': windSpeed,
    'precipitation': precipitation,
    'difficultyRating': difficultyRating,
    'venue': venue,
    'isDoubleGameweek': isDoubleGameweek,
    'isBlankGameweek': isBlankGameweek,
    'lastUpdated': lastUpdated?.toIso8601String(),
    'liveStats': liveStats,
    'keyPlayers': keyPlayers,
    'expectedGoals': expectedGoals,
    'broadcastInfo': broadcastInfo,
  };
  
  factory Fixture.fromJson(Map<String, dynamic> json) => Fixture(
    id: json['id'],
    homeTeam: json['homeTeam'],
    awayTeam: json['awayTeam'],
    kickoffTime: DateTime.parse(json['kickoffTime']),
    gameweek: json['gameweek'],
    homeStrength: json['homeStrength'].toDouble(),
    awayStrength: json['awayStrength'].toDouble(),
    homeScore: json['homeScore'],
    awayScore: json['awayScore'],
    finished: json['finished'],
    weatherCondition: json['weatherCondition'],
    temperature: json['temperature']?.toDouble(),
    windSpeed: json['windSpeed']?.toDouble(),
    precipitation: json['precipitation']?.toDouble(),
    difficultyRating: json['difficultyRating'] ?? 3,
    venue: json['venue'],
    isDoubleGameweek: json['isDoubleGameweek'],
    isBlankGameweek: json['isBlankGameweek'],
    lastUpdated: json['lastUpdated'] != null 
        ? DateTime.parse(json['lastUpdated']) 
        : null,
    liveStats: json['liveStats'],
    keyPlayers: json['keyPlayers']?.cast<String>(),
    expectedGoals: json['expectedGoals']?.toDouble(),
    broadcastInfo: json['broadcastInfo'],
  );
  
  /// Create a copy of the fixture with updated fields
  Fixture copyWith({
    int? id,
    String? homeTeam,
    String? awayTeam,
    DateTime? kickoffTime,
    int? gameweek,
    double? homeStrength,
    double? awayStrength,
    int? homeScore,
    int? awayScore,
    bool? finished,
    String? weatherCondition,
    double? temperature,
    double? windSpeed,
    double? precipitation,
    int? difficultyRating,
    String? venue,
    bool? isDoubleGameweek,
    bool? isBlankGameweek,
    DateTime? lastUpdated,
    Map<String, dynamic>? liveStats,
    List<String>? keyPlayers,
    double? expectedGoals,
    String? broadcastInfo,
  }) {
    return Fixture(
      id: id ?? this.id,
      homeTeam: homeTeam ?? this.homeTeam,
      awayTeam: awayTeam ?? this.awayTeam,
      kickoffTime: kickoffTime ?? this.kickoffTime,
      gameweek: gameweek ?? this.gameweek,
      homeStrength: homeStrength ?? this.homeStrength,
      awayStrength: awayStrength ?? this.awayStrength,
      homeScore: homeScore ?? this.homeScore,
      awayScore: awayScore ?? this.awayScore,
      finished: finished ?? this.finished,
      weatherCondition: weatherCondition ?? this.weatherCondition,
      temperature: temperature ?? this.temperature,
      windSpeed: windSpeed ?? this.windSpeed,
      precipitation: precipitation ?? this.precipitation,
      difficultyRating: difficultyRating ?? this.difficultyRating,
      venue: venue ?? this.venue,
      isDoubleGameweek: isDoubleGameweek ?? this.isDoubleGameweek,
      isBlankGameweek: isBlankGameweek ?? this.isBlankGameweek,
      lastUpdated: lastUpdated ?? this.lastUpdated,
      liveStats: liveStats ?? this.liveStats,
      keyPlayers: keyPlayers ?? this.keyPlayers,
      expectedGoals: expectedGoals ?? this.expectedGoals,
      broadcastInfo: broadcastInfo ?? this.broadcastInfo,
    );
  }
}