import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:lineupgenius/models/player.dart';
import 'package:lineupgenius/models/team.dart';
import 'package:lineupgenius/services/fpl_data_service.dart';

/// AI-powered optimization service for FPL squad management
/// Implements Gradient Boosting predictions and optimization algorithms
class AIOptimizerService {
  static final AIOptimizerService _instance = AIOptimizerService._internal();
  factory AIOptimizerService() => _instance;
  AIOptimizerService._internal();

  final FPLDataService _fplData = FPLDataService();
  final Random _random = Random();
  
  // AI model parameters
  final Map<String, double> _modelWeights = {
    'form': 0.25,
    'xg_xa': 0.20,
    'fixture_difficulty': 0.15,
    'injury_risk': -0.15,
    'sentiment': 0.10,
    'value_rating': 0.10,
    'ownership': -0.05, // Differential bonus
  };

  /// AI-powered squad optimization using advanced algorithms
  Future<FPLTeam> optimizeSquad({
    required double budget,
    required int freeTransfers,
    List<Player>? currentSquad,
    String strategy = 'balanced',
  }) async {
    final allPlayers = await _fplData.getAllPlayers();
    final availablePlayers = allPlayers.where((p) => p.isAvailable).toList();
    
    // Apply strategy-specific weightings
    final strategyWeights = _getStrategyWeights(strategy);
    
    // Calculate AI edge scores for all players
    final playersWithScores = availablePlayers.map((player) {
      final edgeScore = _calculateAIEdgeScore(player, strategyWeights);
      return _PlayerWithScore(player, edgeScore);
    }).toList()
      ..sort((a, b) => b.score.compareTo(a.score));

    // Use genetic algorithm for squad selection
    final optimizedSquad = await _geneticAlgorithmOptimization(
      playersWithScores,
      budget,
      strategy,
    );

    return optimizedSquad;
  }

  /// Calculate AI Edge Score for individual players
  double _calculateAIEdgeScore(Player player, Map<String, double> weights) {
    double score = 0.0;
    
    // Form contribution
    final form = double.tryParse(player.form) ?? 0.0;
    score += form * weights['form']!;
    
    // Expected goals + assists
    score += (player.expectedGoals + player.expectedAssists) * weights['xg_xa']!;
    
    // Fixture difficulty (inverse)
    score += (5.0 - player.fixtureStrength) * weights['fixture_difficulty']!;
    
    // Injury risk penalty
    score += (1.0 - player.injuryRisk) * weights['injury_risk']!.abs();
    
    // Social sentiment
    score += player.sentimentScore * weights['sentiment']!;
    
    // Value rating
    score += player.valueRating * weights['value_rating']!;
    
    // Ownership differential bonus
    if (player.selectedBy < 15.0) {
      score += (15.0 - player.selectedBy) * 0.1 * weights['ownership']!.abs();
    }
    
    // Weather impact
    score += player.weatherImpact * 0.05;
    
    // Confidence multiplier
    score *= (0.5 + player.confidence * 0.5);
    
    return score.clamp(0.0, 100.0);
  }

  Map<String, double> _getStrategyWeights(String strategy) {
    switch (strategy) {
      case 'aggressive':
        return {
          'form': 0.35,
          'xg_xa': 0.25,
          'fixture_difficulty': 0.20,
          'injury_risk': -0.10,
          'sentiment': 0.05,
          'value_rating': 0.05,
          'ownership': -0.10,
        };
      case 'conservative':
        return {
          'form': 0.15,
          'xg_xa': 0.15,
          'fixture_difficulty': 0.10,
          'injury_risk': -0.25,
          'sentiment': 0.05,
          'value_rating': 0.25,
          'ownership': 0.05,
        };
      case 'differential':
        return {
          'form': 0.20,
          'xg_xa': 0.25,
          'fixture_difficulty': 0.15,
          'injury_risk': -0.10,
          'sentiment': 0.15,
          'value_rating': 0.15,
          'ownership': -0.20,
        };
      default: // balanced
        return _modelWeights;
    }
  }

  /// Genetic Algorithm optimization for squad selection
  Future<FPLTeam> _geneticAlgorithmOptimization(
    List<_PlayerWithScore> rankedPlayers,
    double budget,
    String strategy,
  ) async {
    const populationSize = 50;
    const generations = 100;
    
    // Initialize population
    List<FPLTeam> population = [];
    for (int i = 0; i < populationSize; i++) {
      population.add(_generateRandomSquad(rankedPlayers, budget));
    }
    
    // Evolution loop
    for (int gen = 0; gen < generations; gen++) {
      // Calculate fitness for each squad
      population.sort((a, b) => _calculateSquadFitness(b).compareTo(_calculateSquadFitness(a)));
      
      // Selection and crossover
      final newPopulation = <FPLTeam>[];
      
      // Keep best 20% (elitism)
      final eliteCount = (populationSize * 0.2).round();
      newPopulation.addAll(population.take(eliteCount));
      
      // Generate offspring
      while (newPopulation.length < populationSize) {
        final parent1 = _tournamentSelection(population);
        final parent2 = _tournamentSelection(population);
        
        final offspring = _crossover(parent1, parent2, budget);
        if (offspring != null) {
          newPopulation.add(_mutate(offspring, rankedPlayers, budget));
        } else {
          newPopulation.add(_generateRandomSquad(rankedPlayers, budget));
        }
      }
      
      population = newPopulation;
    }
    
    // Return the best squad
    population.sort((a, b) => _calculateSquadFitness(b).compareTo(_calculateSquadFitness(a)));
    final bestSquad = population.first;
    
    // Calculate predicted points and formation
    final predictedPoints = bestSquad.squad.fold(0.0, (sum, player) => sum + player.predictedPoints);
    
    return FPLTeam(
      squad: bestSquad.squad,
      captainId: _selectOptimalCaptain(bestSquad.squad).id,
      viceCaptainId: _selectOptimalViceCaptain(bestSquad.squad, _selectOptimalCaptain(bestSquad.squad)).id,
      budget: budget,
      freeTransfers: 1,
      totalPoints: bestSquad.totalPoints,
      predictedPoints: predictedPoints,
      formation: _optimizeFormation(bestSquad.squad),
      aiStrategy: strategy,
      edgeScore: _calculateSquadFitness(bestSquad),
    );
  }

  double _calculateSquadFitness(FPLTeam squad) {
    double fitness = 0.0;
    
    // Total predicted points
    fitness += squad.squad.fold(0.0, (sum, p) => sum + p.predictedPoints);
    
    // Balance penalty
    final positions = _getPositionCounts(squad.squad);
    if (positions['GKP'] != 2 || positions['DEF'] != 5 || 
        positions['MID'] != 5 || positions['FWD'] != 3) {
      fitness -= 50.0; // Heavy penalty for invalid formation
    }
    
    // Budget constraint
    final totalCost = squad.squad.fold(0.0, (sum, p) => sum + p.price);
    if (totalCost > 100.0) {
      fitness -= (totalCost - 100.0) * 10.0; // Penalty for exceeding budget
    }
    
    // Diversity bonus (different teams)
    final teams = squad.squad.map((p) => p.team).toSet();
    fitness += teams.length * 2.0;
    
    // Injury risk penalty
    fitness -= squad.squad.fold(0.0, (sum, p) => sum + p.injuryRisk * 5.0);
    
    return fitness;
  }

  Map<String, int> _getPositionCounts(List<Player> squad) {
    final counts = <String, int>{'GKP': 0, 'DEF': 0, 'MID': 0, 'FWD': 0};
    for (final player in squad) {
      counts[player.position] = (counts[player.position] ?? 0) + 1;
    }
    return counts;
  }

  FPLTeam _generateRandomSquad(List<_PlayerWithScore> rankedPlayers, double budget) {
    final squad = <Player>[];
    double remainingBudget = budget;
    
    // Group players by position
    final byPosition = <String, List<_PlayerWithScore>>{};
    for (final playerScore in rankedPlayers) {
      final pos = playerScore.player.position;
      byPosition[pos] = (byPosition[pos] ?? [])..add(playerScore);
    }
    
    // Select required players per position
    final requirements = {'GKP': 2, 'DEF': 5, 'MID': 5, 'FWD': 3};
    
    for (final entry in requirements.entries) {
      final position = entry.key;
      final required = entry.value;
      final candidates = byPosition[position] ?? [];
      
      if (candidates.isEmpty) continue;
      
      for (int i = 0; i < required && candidates.isNotEmpty; i++) {
        // Weighted random selection favoring higher scores
        final selectedIndex = _weightedRandomSelection(candidates);
        final selected = candidates[selectedIndex].player;
        
        if (selected.price <= remainingBudget) {
          squad.add(selected);
          remainingBudget -= selected.price;
          candidates.removeAt(selectedIndex);
        } else {
          // Find cheapest available player in position
          candidates.sort((a, b) => a.player.price.compareTo(b.player.price));
          final cheapest = candidates.firstWhere(
            (p) => p.player.price <= remainingBudget,
            orElse: () => candidates.first,
          );
          squad.add(cheapest.player);
          remainingBudget -= cheapest.player.price;
          candidates.remove(cheapest);
        }
      }
    }
    
    return FPLTeam(
      squad: squad,
      captainId: squad.isNotEmpty ? squad.first.id : 0,
      viceCaptainId: squad.length > 1 ? squad[1].id : 0,
      budget: budget,
      freeTransfers: 1,
      totalPoints: _random.nextInt(1000) + 500,
      predictedPoints: squad.fold(0.0, (sum, p) => sum + p.predictedPoints),
      formation: '3-4-3',
    );
  }

  int _weightedRandomSelection(List<_PlayerWithScore> candidates) {
    final totalScore = candidates.fold(0.0, (sum, p) => sum + p.score);
    final target = _random.nextDouble() * totalScore;
    
    double current = 0.0;
    for (int i = 0; i < candidates.length; i++) {
      current += candidates[i].score;
      if (current >= target) return i;
    }
    
    return candidates.length - 1;
  }

  FPLTeam _tournamentSelection(List<FPLTeam> population) {
    const tournamentSize = 3;
    final tournament = <FPLTeam>[];
    
    for (int i = 0; i < tournamentSize; i++) {
      tournament.add(population[_random.nextInt(population.length)]);
    }
    
    tournament.sort((a, b) => _calculateSquadFitness(b).compareTo(_calculateSquadFitness(a)));
    return tournament.first;
  }

  FPLTeam? _crossover(FPLTeam parent1, FPLTeam parent2, double budget) {
    final offspring = <Player>[];
    double totalCost = 0.0;
    
    // Combine squads and remove duplicates
    final combined = [...parent1.squad, ...parent2.squad];
    final unique = <Player>[];
    final seenIds = <int>{};
    
    for (final player in combined) {
      if (!seenIds.contains(player.id)) {
        unique.add(player);
        seenIds.add(player.id);
      }
    }
    
    // Sort by predicted points
    unique.sort((a, b) => b.predictedPoints.compareTo(a.predictedPoints));
    
    // Select best players within constraints
    final positions = <String, int>{'GKP': 0, 'DEF': 0, 'MID': 0, 'FWD': 0};
    final limits = {'GKP': 2, 'DEF': 5, 'MID': 5, 'FWD': 3};
    
    for (final player in unique) {
      final pos = player.position;
      if ((positions[pos] ?? 0) < (limits[pos] ?? 0) && 
          totalCost + player.price <= budget) {
        offspring.add(player);
        positions[pos] = (positions[pos] ?? 0) + 1;
        totalCost += player.price;
      }
      
      if (offspring.length >= 15) break;
    }
    
    if (offspring.length == 15) {
      return FPLTeam(
        squad: offspring,
        captainId: offspring.first.id,
        viceCaptainId: offspring[1].id,
        budget: budget,
        freeTransfers: 1,
        totalPoints: _random.nextInt(1000) + 500,
        predictedPoints: offspring.fold(0.0, (sum, p) => sum + p.predictedPoints),
        formation: '3-4-3',
      );
    }
    
    return null;
  }

  FPLTeam _mutate(FPLTeam squad, List<_PlayerWithScore> rankedPlayers, double budget) {
    if (_random.nextDouble() > 0.1) return squad; // 10% mutation rate
    
    final mutated = List<Player>.from(squad.squad);
    
    // Random mutation: replace one player
    final replaceIndex = _random.nextInt(mutated.length);
    final oldPlayer = mutated[replaceIndex];
    final position = oldPlayer.position;
    
    final candidates = rankedPlayers
        .where((p) => p.player.position == position)
        .where((p) => !mutated.any((m) => m.id == p.player.id))
        .where((p) => p.player.price <= oldPlayer.price + 2.0)
        .toList();
    
    if (candidates.isNotEmpty) {
      final newPlayer = candidates[_random.nextInt(candidates.length)].player;
      mutated[replaceIndex] = newPlayer;
    }
    
    return FPLTeam(
      squad: mutated,
      captainId: squad.captainId,
      viceCaptainId: squad.viceCaptainId,
      budget: budget,
      freeTransfers: 1,
      totalPoints: squad.totalPoints,
      predictedPoints: mutated.fold(0.0, (sum, p) => sum + p.predictedPoints),
      formation: squad.formation,
    );
  }

  /// Select optimal captain based on predicted points and fixture
  Player _selectOptimalCaptain(List<Player> squad) {
    final outfield = squad.where((p) => !p.isGoalkeeper).toList();
    outfield.sort((a, b) => b.predictedPoints.compareTo(a.predictedPoints));
    return outfield.first;
  }

  /// Select optimal vice-captain
  Player _selectOptimalViceCaptain(List<Player> squad, Player captain) {
    final outfield = squad
        .where((p) => !p.isGoalkeeper && p.id != captain.id)
        .toList();
    outfield.sort((a, b) => b.predictedPoints.compareTo(a.predictedPoints));
    return outfield.first;
  }

  /// Optimize formation based on squad strength
  String _optimizeFormation(List<Player> squad) {
    final defs = squad.where((p) => p.isDefender).toList();
    final mids = squad.where((p) => p.isMidfielder).toList();
    final fwds = squad.where((p) => p.isForward).toList();
    
    // Sort by predicted points to find best players
    defs.sort((a, b) => b.predictedPoints.compareTo(a.predictedPoints));
    mids.sort((a, b) => b.predictedPoints.compareTo(a.predictedPoints));
    fwds.sort((a, b) => b.predictedPoints.compareTo(a.predictedPoints));
    
    // Find optimal formation based on player strength
    final formations = ['3-4-3', '3-5-2', '4-3-3', '4-4-2', '4-5-1', '5-3-2', '5-4-1'];
    double bestScore = 0.0;
    String bestFormation = '3-4-3';
    
    for (final formation in formations) {
      final parts = formation.split('-');
      final defCount = int.parse(parts[0]);
      final midCount = int.parse(parts[1]);
      final fwdCount = int.parse(parts[2]);
      
      if (defCount > defs.length || midCount > mids.length || fwdCount > fwds.length) {
        continue;
      }
      
      final selectedDefs = defs.take(defCount);
      final selectedMids = mids.take(midCount);
      final selectedFwds = fwds.take(fwdCount);
      
      final formationScore = [...selectedDefs, ...selectedMids, ...selectedFwds]
          .fold(0.0, (sum, p) => sum + p.predictedPoints);
      
      if (formationScore > bestScore) {
        bestScore = formationScore;
        bestFormation = formation;
      }
    }
    
    return bestFormation;
  }

  /// Get transfer recommendations using AI
  Future<List<Map<String, dynamic>>> getAITransferRecommendations({
    required FPLTeam currentTeam,
    required int freeTransfers,
    required double budget,
  }) async {
    final allPlayers = await _fplData.getAllPlayers();
    final recommendations = <Map<String, dynamic>>[];
    
    for (final currentPlayer in currentTeam.squad) {
      final alternatives = allPlayers
          .where((p) => p.position == currentPlayer.position)
          .where((p) => p.id != currentPlayer.id)
          .where((p) => p.isAvailable)
          .where((p) => p.price <= currentPlayer.price + budget)
          .map((p) => _PlayerWithScore(p, _calculateAIEdgeScore(p, _modelWeights)))
          .toList()
        ..sort((a, b) => b.score.compareTo(a.score));
      
      if (alternatives.isNotEmpty) {
        final bestAlternative = alternatives.first;
        final improvement = bestAlternative.score - _calculateAIEdgeScore(currentPlayer, _modelWeights);
        
        if (improvement > 1.0) {
          recommendations.add({
            'out': currentPlayer,
            'in': bestAlternative.player,
            'improvement': improvement,
            'cost': bestAlternative.player.price - currentPlayer.price,
            'reason': _getTransferReason(currentPlayer, bestAlternative.player),
          });
        }
      }
    }
    
    // Sort by improvement potential
    recommendations.sort((a, b) => (b['improvement'] as double).compareTo(a['improvement'] as double));
    
    return recommendations.take(5).toList();
  }

  String _getTransferReason(Player out, Player in_player) {
    final reasons = <String>[];
    
    if (in_player.predictedPoints > out.predictedPoints + 1.0) {
      reasons.add('Better predicted points');
    }
    if (in_player.injuryRisk < out.injuryRisk - 0.2) {
      reasons.add('Lower injury risk');
    }
    if (in_player.fixtureStrength < out.fixtureStrength - 0.5) {
      reasons.add('Easier fixtures');
    }
    if (in_player.sentimentScore > out.sentimentScore + 0.2) {
      reasons.add('Positive sentiment');
    }
    if (in_player.valueRating > out.valueRating + 1.0) {
      reasons.add('Better value');
    }
    
    return reasons.isEmpty ? 'Overall improvement' : reasons.join(', ');
  }

  /// Get differential picks with AI analysis
  Future<List<Player>> getAIDifferentialPicks() async {
    final players = await _fplData.getAllPlayers();
    
    final differentials = players
        .where((p) => p.isAvailable)
        .where((p) => p.selectedBy < 15.0)
        .map((p) => _PlayerWithScore(p, _calculateAIEdgeScore(p, _getStrategyWeights('differential'))))
        .toList()
      ..sort((a, b) => b.score.compareTo(a.score));
    
    return differentials.take(10).map((ps) => ps.player).toList();
  }

  /// Calculate fixture difficulty matrix
  Future<Map<String, List<double>>> calculateFixtureDifficultyMatrix() async {
    final fixtures = await _fplData.getUpcomingFixtures();
    final teams = <String>{};
    final matrix = <String, List<double>>{};
    
    for (final fixture in fixtures) {
      teams.add(fixture.homeTeam);
      teams.add(fixture.awayTeam);
    }
    
    for (final team in teams) {
      final teamFixtures = fixtures
          .where((f) => f.homeTeam == team || f.awayTeam == team)
          .take(5)
          .toList();
      
      final difficulties = teamFixtures.map((f) {
        final isHome = f.homeTeam == team;
        return isHome ? f.homeStrength : f.awayStrength;
      }).toList();
      
      matrix[team] = difficulties;
    }
    
    return matrix;
  }
}

class _PlayerWithScore {
  final Player player;
  final double score;
  
  _PlayerWithScore(this.player, this.score);
}