class Player {
  final int id;
  final String name;
  final String position;
  final String team;
  final double price;
  final int totalPoints;
  final double predictedPoints;
  final double confidence;
  final String form;
  final int selectedBy;
  final bool isAvailable;
  final double fixtureStrength;
  final String imageUrl;
  
  // Advanced AI-enhanced fields
  final double expectedGoals;
  final double expectedAssists;
  final double sentimentScore; // Social media sentiment (-1 to 1)
  final double injuryRisk; // 0.0 (low) to 1.0 (high)
  final double valueRating; // Points per million
  final int? livePoints; // Current gameweek live points
  final DateTime? lastUpdated;
  final String? news; // Latest news/updates
  final double weatherImpact; // Weather impact on performance
  final int? nextFixtureId;
  final String? status; // 'available', 'injured', 'suspended', etc.
  
  Player({
    required this.id,
    required this.name,
    required this.position,
    required this.team,
    required this.price,
    required this.totalPoints,
    required this.predictedPoints,
    required this.confidence,
    required this.form,
    required this.selectedBy,
    required this.isAvailable,
    required this.fixtureStrength,
    required this.imageUrl,
    this.expectedGoals = 0.0,
    this.expectedAssists = 0.0,
    this.sentimentScore = 0.0,
    this.injuryRisk = 0.1,
    this.valueRating = 0.0,
    this.livePoints,
    this.lastUpdated,
    this.news,
    this.weatherImpact = 0.0,
    this.nextFixtureId,
    this.status,
  });
  
  double get calculatedValueRating => valueRating > 0 ? valueRating : predictedPoints / price;
  
  // AI confidence levels
  String get confidenceLevel {
    if (confidence >= 0.8) return 'Very High';
    if (confidence >= 0.6) return 'High';
    if (confidence >= 0.4) return 'Medium';
    return 'Low';
  }
  
  // Risk assessment
  String get riskLevel {
    if (injuryRisk >= 0.7) return 'High Risk';
    if (injuryRisk >= 0.4) return 'Medium Risk';
    return 'Low Risk';
  }
  
  // Sentiment assessment
  String get sentimentLevel {
    if (sentimentScore >= 0.3) return 'Very Positive';
    if (sentimentScore >= 0.1) return 'Positive';
    if (sentimentScore >= -0.1) return 'Neutral';
    if (sentimentScore >= -0.3) return 'Negative';
    return 'Very Negative';
  }
  
  // Expected points (xG + xA)
  double get expectedPoints => expectedGoals + expectedAssists;
  
  // Performance trend
  String get performanceTrend {
    final formValue = double.tryParse(form) ?? 0.0;
    if (formValue >= 6.0) return 'Excellent';
    if (formValue >= 4.0) return 'Good';
    if (formValue >= 2.0) return 'Average';
    return 'Poor';
  }
  
  // Ownership category
  String get ownershipCategory {
    if (selectedBy >= 50) return 'Template';
    if (selectedBy >= 20) return 'Popular';
    if (selectedBy >= 5) return 'Moderate';
    return 'Differential';
  }
  
  // Total current points including live points
  int get currentTotalPoints => totalPoints + (livePoints ?? 0);
  
  bool get isDefender => position == 'DEF';
  bool get isMidfielder => position == 'MID';
  bool get isForward => position == 'FWD';
  bool get isGoalkeeper => position == 'GKP';
  
  String get positionFull {
    switch (position) {
      case 'GKP': return 'Goalkeeper';
      case 'DEF': return 'Defender';
      case 'MID': return 'Midfielder';
      case 'FWD': return 'Forward';
      default: return position;
    }
  }
  
  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'position': position,
    'team': team,
    'price': price,
    'totalPoints': totalPoints,
    'predictedPoints': predictedPoints,
    'confidence': confidence,
    'form': form,
    'selectedBy': selectedBy,
    'isAvailable': isAvailable,
    'fixtureStrength': fixtureStrength,
    'imageUrl': imageUrl,
    'expectedGoals': expectedGoals,
    'expectedAssists': expectedAssists,
    'sentimentScore': sentimentScore,
    'injuryRisk': injuryRisk,
    'valueRating': valueRating,
    'livePoints': livePoints,
    'lastUpdated': lastUpdated?.toIso8601String(),
    'news': news,
    'weatherImpact': weatherImpact,
    'nextFixtureId': nextFixtureId,
    'status': status,
  };
  
  factory Player.fromJson(Map<String, dynamic> json) => Player(
    id: json['id'],
    name: json['name'],
    position: json['position'],
    team: json['team'],
    price: json['price'].toDouble(),
    totalPoints: json['totalPoints'],
    predictedPoints: json['predictedPoints'].toDouble(),
    confidence: json['confidence'].toDouble(),
    form: json['form'],
    selectedBy: json['selectedBy'],
    isAvailable: json['isAvailable'],
    fixtureStrength: json['fixtureStrength'].toDouble(),
    imageUrl: json['imageUrl'],
    expectedGoals: json['expectedGoals']?.toDouble() ?? 0.0,
    expectedAssists: json['expectedAssists']?.toDouble() ?? 0.0,
    sentimentScore: json['sentimentScore']?.toDouble() ?? 0.0,
    injuryRisk: json['injuryRisk']?.toDouble() ?? 0.1,
    valueRating: json['valueRating']?.toDouble() ?? 0.0,
    livePoints: json['livePoints'],
    lastUpdated: json['lastUpdated'] != null 
        ? DateTime.parse(json['lastUpdated']) 
        : null,
    news: json['news'],
    weatherImpact: json['weatherImpact']?.toDouble() ?? 0.0,
    nextFixtureId: json['nextFixtureId'],
    status: json['status'],
  );
  
  /// Create a copy of the player with updated fields
  Player copyWith({
    int? id,
    String? name,
    String? position,
    String? team,
    double? price,
    int? totalPoints,
    double? predictedPoints,
    double? confidence,
    String? form,
    int? selectedBy,
    bool? isAvailable,
    double? fixtureStrength,
    String? imageUrl,
    double? expectedGoals,
    double? expectedAssists,
    double? sentimentScore,
    double? injuryRisk,
    double? valueRating,
    int? livePoints,
    DateTime? lastUpdated,
    String? news,
    double? weatherImpact,
    int? nextFixtureId,
    String? status,
  }) {
    return Player(
      id: id ?? this.id,
      name: name ?? this.name,
      position: position ?? this.position,
      team: team ?? this.team,
      price: price ?? this.price,
      totalPoints: totalPoints ?? this.totalPoints,
      predictedPoints: predictedPoints ?? this.predictedPoints,
      confidence: confidence ?? this.confidence,
      form: form ?? this.form,
      selectedBy: selectedBy ?? this.selectedBy,
      isAvailable: isAvailable ?? this.isAvailable,
      fixtureStrength: fixtureStrength ?? this.fixtureStrength,
      imageUrl: imageUrl ?? this.imageUrl,
      expectedGoals: expectedGoals ?? this.expectedGoals,
      expectedAssists: expectedAssists ?? this.expectedAssists,
      sentimentScore: sentimentScore ?? this.sentimentScore,
      injuryRisk: injuryRisk ?? this.injuryRisk,
      valueRating: valueRating ?? this.valueRating,
      livePoints: livePoints ?? this.livePoints,
      lastUpdated: lastUpdated ?? this.lastUpdated,
      news: news ?? this.news,
      weatherImpact: weatherImpact ?? this.weatherImpact,
      nextFixtureId: nextFixtureId ?? this.nextFixtureId,
      status: status ?? this.status,
    );
  }
}