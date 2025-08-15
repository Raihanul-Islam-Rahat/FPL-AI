import 'package:lineupgenius/models/player.dart';

class FPLTeam {
  final List<Player> squad;
  final int captainId;
  final int viceCaptainId;
  final double budget;
  final int freeTransfers;
  final int totalPoints;
  final double predictedPoints;
  final String formation;
  
  // Enhanced team data
  final int? overallRank;
  final int? gameweekRank;
  final int? gameweekPoints;
  final List<String>? chipsAvailable;
  final String? activeChip;
  final DateTime? lastDeadline;
  final double? teamValue;
  final double? bankValue;
  final int? transfersMade;
  final int? hits;
  final double confidenceScore;
  final List<Map<String, dynamic>>? aiRecommendations;
  
  // AI Optimization fields
  final String? aiStrategy; // AI optimization strategy used
  final double? edgeScore; // AI-calculated edge score
  final DateTime? lastOptimized; // When squad was last optimized
  final Map<String, dynamic>? metadata; // Additional AI insights
  
  FPLTeam({
    required this.squad,
    required this.captainId,
    required this.viceCaptainId,
    required this.budget,
    required this.freeTransfers,
    required this.totalPoints,
    required this.predictedPoints,
    required this.formation,
    this.overallRank,
    this.gameweekRank,
    this.gameweekPoints,
    this.chipsAvailable,
    this.activeChip,
    this.lastDeadline,
    this.teamValue,
    this.bankValue,
    this.transfersMade,
    this.hits,
    this.confidenceScore = 0.0,
    this.aiRecommendations,
    this.aiStrategy,
    this.edgeScore,
    this.lastOptimized,
    this.metadata,
  });
  
  List<Player> get startingXI => squad.take(11).toList();
  List<Player> get bench => squad.skip(11).toList();
  
  Player? get captain => squad.firstWhere((p) => p.id == captainId);
  Player? get viceCaptain => squad.firstWhere((p) => p.id == viceCaptainId);
  
  int get goalkeepers => squad.where((p) => p.isGoalkeeper).length;
  int get defenders => squad.where((p) => p.isDefender).length;
  int get midfielders => squad.where((p) => p.isMidfielder).length;
  int get forwards => squad.where((p) => p.isForward).length;
  
  double get totalValue => teamValue ?? squad.fold(0.0, (sum, player) => sum + player.price);
  double get remainingBudget => bankValue ?? (100.0 - totalValue);
  
  // AI-enhanced team metrics
  double get teamStrength {
    final startingPoints = startingXI.fold(0.0, (sum, p) => sum + p.predictedPoints);
    return startingPoints / 11.0; // Average predicted points per player
  }
  
  double get averageOwnership {
    return startingXI.fold(0.0, (sum, p) => sum + p.selectedBy) / 11.0;
  }
  
  double get teamRisk {
    return startingXI.fold(0.0, (sum, p) => sum + p.injuryRisk) / 11.0;
  }
  
  double get teamSentiment {
    return startingXI.fold(0.0, (sum, p) => sum + p.sentimentScore) / 11.0;
  }
  
  List<Player> get injuredPlayers => squad.where((p) => !p.isAvailable).toList();
  List<Player> get riskPlayers => squad.where((p) => p.injuryRisk > 0.6).toList();
  List<Player> get differentialPicks => startingXI.where((p) => p.selectedBy < 10.0).toList();
  
  // Performance analysis
  String get teamRating {
    if (teamStrength >= 8.0) return 'Excellent';
    if (teamStrength >= 6.0) return 'Good';
    if (teamStrength >= 4.0) return 'Average';
    return 'Poor';
  }
  
  String get riskLevel {
    if (teamRisk >= 0.6) return 'High Risk';
    if (teamRisk >= 0.4) return 'Medium Risk';
    return 'Low Risk';
  }
  
  // Chips management
  bool get hasChipsAvailable => (chipsAvailable?.isNotEmpty ?? false);
  bool get chipIsActive => activeChip != null;
  
  // Team optimization suggestions
  List<String> get optimizationSuggestions {
    final suggestions = <String>[];
    
    if (injuredPlayers.isNotEmpty) {
      suggestions.add('${injuredPlayers.length} injured player(s) need attention');
    }
    
    if (teamRisk > 0.5) {
      suggestions.add('High injury risk - consider safer options');
    }
    
    if (averageOwnership > 40.0) {
      suggestions.add('Team is template heavy - consider differentials');
    }
    
    if (remainingBudget > 2.0) {
      suggestions.add('£${remainingBudget.toStringAsFixed(1)}m unused - upgrade possible');
    }
    
    if (teamSentiment < -0.2) {
      suggestions.add('Negative sentiment - monitor news closely');
    }
    
    return suggestions;
  }
  
  bool get isValidTeam => 
    squad.length == 15 &&
    goalkeepers == 2 &&
    defenders >= 3 && defenders <= 5 &&
    midfielders >= 3 && midfielders <= 5 &&
    forwards >= 1 && forwards <= 3;
    
  Map<String, dynamic> toJson() => {
    'squad': squad.map((p) => p.toJson()).toList(),
    'captainId': captainId,
    'viceCaptainId': viceCaptainId,
    'budget': budget,
    'freeTransfers': freeTransfers,
    'totalPoints': totalPoints,
    'predictedPoints': predictedPoints,
    'formation': formation,
    'overallRank': overallRank,
    'gameweekRank': gameweekRank,
    'gameweekPoints': gameweekPoints,
    'chipsAvailable': chipsAvailable,
    'activeChip': activeChip,
    'lastDeadline': lastDeadline?.toIso8601String(),
    'teamValue': teamValue,
    'bankValue': bankValue,
    'transfersMade': transfersMade,
    'hits': hits,
    'confidenceScore': confidenceScore,
    'aiRecommendations': aiRecommendations,
    'aiStrategy': aiStrategy,
    'edgeScore': edgeScore,
    'lastOptimized': lastOptimized?.toIso8601String(),
    'metadata': metadata,
  };
  
  factory FPLTeam.fromJson(Map<String, dynamic> json) => FPLTeam(
    squad: (json['squad'] as List).map((p) => Player.fromJson(p)).toList(),
    captainId: json['captainId'],
    viceCaptainId: json['viceCaptainId'],
    budget: json['budget'].toDouble(),
    freeTransfers: json['freeTransfers'],
    totalPoints: json['totalPoints'],
    predictedPoints: json['predictedPoints'].toDouble(),
    formation: json['formation'],
    overallRank: json['overallRank'],
    gameweekRank: json['gameweekRank'],
    gameweekPoints: json['gameweekPoints'],
    chipsAvailable: json['chipsAvailable']?.cast<String>(),
    activeChip: json['activeChip'],
    lastDeadline: json['lastDeadline'] != null 
        ? DateTime.parse(json['lastDeadline']) 
        : null,
    teamValue: json['teamValue']?.toDouble(),
    bankValue: json['bankValue']?.toDouble(),
    transfersMade: json['transfersMade'],
    hits: json['hits'],
    confidenceScore: json['confidenceScore']?.toDouble() ?? 0.0,
    aiRecommendations: json['aiRecommendations']?.cast<Map<String, dynamic>>(),
    aiStrategy: json['aiStrategy'],
    edgeScore: json['edgeScore']?.toDouble(),
    lastOptimized: json['lastOptimized'] != null 
        ? DateTime.parse(json['lastOptimized']) 
        : null,
    metadata: json['metadata'],
  );
  
  /// Create a copy of the team with updated fields
  FPLTeam copyWith({
    List<Player>? squad,
    int? captainId,
    int? viceCaptainId,
    double? budget,
    int? freeTransfers,
    int? totalPoints,
    double? predictedPoints,
    String? formation,
    int? overallRank,
    int? gameweekRank,
    int? gameweekPoints,
    List<String>? chipsAvailable,
    String? activeChip,
    DateTime? lastDeadline,
    double? teamValue,
    double? bankValue,
    int? transfersMade,
    int? hits,
    double? confidenceScore,
    List<Map<String, dynamic>>? aiRecommendations,
    String? aiStrategy,
    double? edgeScore,
    DateTime? lastOptimized,
    Map<String, dynamic>? metadata,
  }) {
    return FPLTeam(
      squad: squad ?? this.squad,
      captainId: captainId ?? this.captainId,
      viceCaptainId: viceCaptainId ?? this.viceCaptainId,
      budget: budget ?? this.budget,
      freeTransfers: freeTransfers ?? this.freeTransfers,
      totalPoints: totalPoints ?? this.totalPoints,
      predictedPoints: predictedPoints ?? this.predictedPoints,
      formation: formation ?? this.formation,
      overallRank: overallRank ?? this.overallRank,
      gameweekRank: gameweekRank ?? this.gameweekRank,
      gameweekPoints: gameweekPoints ?? this.gameweekPoints,
      chipsAvailable: chipsAvailable ?? this.chipsAvailable,
      activeChip: activeChip ?? this.activeChip,
      lastDeadline: lastDeadline ?? this.lastDeadline,
      teamValue: teamValue ?? this.teamValue,
      bankValue: bankValue ?? this.bankValue,
      transfersMade: transfersMade ?? this.transfersMade,
      hits: hits ?? this.hits,
      confidenceScore: confidenceScore ?? this.confidenceScore,
      aiRecommendations: aiRecommendations ?? this.aiRecommendations,
      aiStrategy: aiStrategy ?? this.aiStrategy,
      edgeScore: edgeScore ?? this.edgeScore,
      lastOptimized: lastOptimized ?? this.lastOptimized,
      metadata: metadata ?? this.metadata,
    );
  }
}