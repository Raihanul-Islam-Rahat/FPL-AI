import 'package:flutter/material.dart';
import 'package:lineupgenius/models/fixture.dart';

class FixtureDifficultyCard extends StatelessWidget {
  final List<Fixture> fixtures;

  const FixtureDifficultyCard({super.key, required this.fixtures});

  @override
  Widget build(BuildContext context) {
    final groupedFixtures = _groupFixturesByTeam();
    
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.2),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.bar_chart_rounded,
                    color: Theme.of(context).colorScheme.onPrimaryContainer,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  'Fixture Difficulty Matrix',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _buildDifficultyLegend(context),
            const SizedBox(height: 16),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: _buildFixtureMatrix(context, groupedFixtures),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDifficultyLegend(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        _buildLegendItem(context, '1', 'Very Easy', Colors.green),
        _buildLegendItem(context, '2', 'Easy', Colors.lightGreen),
        _buildLegendItem(context, '3', 'Medium', Colors.orange),
        _buildLegendItem(context, '4', 'Hard', Colors.deepOrange),
        _buildLegendItem(context, '5', 'Very Hard', Colors.red),
      ],
    );
  }

  Widget _buildLegendItem(BuildContext context, String rating, String label, Color color) {
    return Column(
      children: [
        Container(
          width: 24,
          height: 24,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(4),
          ),
          child: Center(
            child: Text(
              rating,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7),
          ),
        ),
      ],
    );
  }

  Widget _buildFixtureMatrix(BuildContext context, Map<String, List<Fixture>> groupedFixtures) {
    final teams = groupedFixtures.keys.take(10).toList(); // Show top 10 teams
    final gameweeks = fixtures.map((f) => f.gameweek).toSet().toList()..sort();
    
    return Container(
      decoration: BoxDecoration(
        border: Border.all(
          color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.3),
        ),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header row with gameweeks
          Container(
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primaryContainer.withValues(alpha: 0.1),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(8),
                topRight: Radius.circular(8),
              ),
            ),
            child: Row(
              children: [
                SizedBox(
                  width: 80,
                  height: 40,
                  child: Center(
                    child: Text(
                      'Team',
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
                ...gameweeks.take(6).map((gw) => SizedBox(
                  width: 40,
                  height: 40,
                  child: Center(
                    child: Text(
                      'GW$gw',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                )),
              ],
            ),
          ),
          // Team rows
          ...teams.map((team) => Container(
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(
                  color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.2),
                ),
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 80,
                  height: 40,
                  decoration: BoxDecoration(
                    border: Border(
                      right: BorderSide(
                        color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.2),
                      ),
                    ),
                  ),
                  child: Center(
                    child: Text(
                      team.length > 8 ? '${team.substring(0, 8)}...' : team,
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                ...gameweeks.take(6).map((gw) {
                  final teamFixture = groupedFixtures[team]?.firstWhere(
                    (f) => f.gameweek == gw,
                    orElse: () => Fixture(
                      id: 0,
                      homeTeam: team,
                      awayTeam: 'TBD',
                      kickoffTime: DateTime.now(),
                      gameweek: gw,
                      homeStrength: 3.0,
                      awayStrength: 3.0,
                      finished: false,
                    ),
                  );
                  return Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: teamFixture != null 
                          ? _getDifficultyColor(teamFixture.difficultyRating).withValues(alpha: 0.8)
                          : Theme.of(context).colorScheme.surface,
                      border: Border(
                        right: BorderSide(
                          color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.2),
                        ),
                      ),
                    ),
                    child: Center(
                      child: Text(
                        teamFixture?.difficultyRating.toString() ?? '-',
                        style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          color: teamFixture != null ? Colors.white : null,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  );
                }),
              ],
            ),
          )),
        ],
      ),
    );
  }

  Map<String, List<Fixture>> _groupFixturesByTeam() {
    final Map<String, List<Fixture>> grouped = {};
    
    for (final fixture in fixtures) {
      if (!grouped.containsKey(fixture.homeTeam)) {
        grouped[fixture.homeTeam] = [];
      }
      if (!grouped.containsKey(fixture.awayTeam)) {
        grouped[fixture.awayTeam] = [];
      }
      grouped[fixture.homeTeam]!.add(fixture);
      grouped[fixture.awayTeam]!.add(fixture);
    }
    
    return grouped;
  }

  Color _getDifficultyColor(int difficulty) {
    switch (difficulty) {
      case 1: return Colors.green;
      case 2: return Colors.lightGreen;
      case 3: return Colors.orange;
      case 4: return Colors.deepOrange;
      case 5: return Colors.red;
      default: return Colors.grey;
    }
  }
}