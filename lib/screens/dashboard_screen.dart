import 'package:flutter/material.dart';
import 'package:lineupgenius/services/fpl_data_service.dart';
import 'package:lineupgenius/services/ai_optimizer_service.dart';
import 'package:lineupgenius/models/team.dart';
import 'package:lineupgenius/widgets/team_overview_card.dart';
import 'package:lineupgenius/widgets/predicted_points_card.dart';
import 'package:lineupgenius/widgets/quick_actions_card.dart';
import 'package:lineupgenius/widgets/top_performers_card.dart';
import 'package:lineupgenius/widgets/ai_edge_score_card.dart';
import 'package:lineupgenius/screens/enhanced_optimizer_screen.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final FPLDataService _dataService = FPLDataService();
  final AIOptimizerService _aiOptimizer = AIOptimizerService();
  FPLTeam? _userTeam;
  bool _isLoading = true;
  double _currentEdgeScore = 85.4; // Mock AI edge score

  @override
  void initState() {
    super.initState();
    _loadDashboardData();
  }

  Future<void> _loadDashboardData() async {
    try {
      final team = await _dataService.getUserTeam();
      if (mounted) {
        setState(() {
          _userTeam = team;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadDashboardData,
              child: CustomScrollView(
                slivers: [
                  SliverAppBar(
                    expandedHeight: 120.0,
                    floating: false,
                    pinned: true,
                    backgroundColor: Theme.of(context).colorScheme.primary,
                    flexibleSpace: FlexibleSpaceBar(
                      title: Text(
                        'FPL AI Optimizer',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: Theme.of(context).colorScheme.onPrimary,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      background: Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Theme.of(context).colorScheme.primary,
                              Theme.of(context).colorScheme.primaryContainer,
                            ],
                          ),
                        ),
                        child: const Center(
                          child: Icon(
                            Icons.auto_awesome_rounded,
                            size: 48,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.all(16.0),
                    sliver: SliverList(
                      delegate: SliverChildListDelegate([
                        if (_userTeam != null) ...[
                          // AI Edge Score - Most Prominent Feature
                          AIEdgeScoreCard(
                            edgeScore: _currentEdgeScore,
                            predictedPoints: _userTeam!.predictedPoints,
                            strategy: _userTeam!.aiStrategy ?? 'balanced',
                            lastOptimized: _userTeam!.lastOptimized,
                            onOptimize: _navigateToOptimizer,
                          ),
                          const SizedBox(height: 16),
                          TeamOverviewCard(team: _userTeam!),
                          const SizedBox(height: 16),
                          PredictedPointsCard(team: _userTeam!),
                          const SizedBox(height: 16),
                          _buildAIInsightsCard(),
                          const SizedBox(height: 16),
                          const QuickActionsCard(),
                          const SizedBox(height: 16),
                          const TopPerformersCard(),
                          const SizedBox(height: 24),
                          _buildGameweekCountdown(),
                        ] else
                          const Center(
                            child: Text('Unable to load team data'),
                          ),
                      ]),
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  void _navigateToOptimizer() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const EnhancedOptimizerScreen(),
      ),
    );
  }

  Widget _buildAIInsightsCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.lightbulb,
                  color: Colors.orange,
                  size: 20,
                ),
                const SizedBox(width: 8),
                const Text(
                  'AI Insights',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _buildInsightItem(
              'Transfer Priority',
              'Consider De Bruyne → Salah for +2.3 predicted points',
              Icons.swap_horiz,
              Colors.blue,
            ),
            const SizedBox(height: 8),
            _buildInsightItem(
              'Captain Choice',
              'Haaland has 87% chance of starting vs Brighton',
              Icons.star,
              Colors.green,
            ),
            const SizedBox(height: 8),
            _buildInsightItem(
              'Differential Pick',
              'Isak (8.2% owned) has favorable fixtures',
              Icons.trending_up,
              Colors.purple,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInsightItem(String title, String description, IconData icon, Color color) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Icon(icon, size: 16, color: color),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                ),
              ),
              Text(
                description,
                style: TextStyle(
                  fontSize: 11,
                  color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildGameweekCountdown() {
    return Card(
      elevation: 0,
      color: Theme.of(context).colorScheme.primaryContainer.withValues(alpha: 0.3),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          children: [
            Icon(
              Icons.timer_rounded,
              size: 32,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(height: 8),
            Text(
              'Next Gameweek',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '2 days 14 hours',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                color: Theme.of(context).colorScheme.primary,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Deadline: Friday 14:00',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7),
              ),
            ),
          ],
        ),
      ),
    );
  }
}