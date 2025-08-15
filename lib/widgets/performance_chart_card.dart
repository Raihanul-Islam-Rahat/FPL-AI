import 'package:flutter/material.dart';

class PerformanceChartCard extends StatelessWidget {
  const PerformanceChartCard({super.key});

  @override
  Widget build(BuildContext context) {
    // Sample data for the last 10 gameweeks
    final List<int> weeklyPoints = [65, 43, 72, 89, 56, 91, 38, 67, 82, 74];
    final List<int> averagePoints = [58, 59, 57, 63, 61, 65, 52, 59, 68, 62];
    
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
                    color: Theme.of(context).colorScheme.secondaryContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.show_chart_rounded,
                    color: Theme.of(context).colorScheme.onSecondaryContainer,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Weekly Performance',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        'Last 10 gameweeks',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            _buildChartLegend(context),
            const SizedBox(height: 16),
            SizedBox(
              height: 200,
              child: _buildSimpleChart(context, weeklyPoints, averagePoints),
            ),
            const SizedBox(height: 16),
            _buildChartStats(context, weeklyPoints),
          ],
        ),
      ),
    );
  }

  Widget _buildChartLegend(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _buildLegendItem(
          context, 
          'Your Points', 
          Theme.of(context).colorScheme.primary
        ),
        const SizedBox(width: 24),
        _buildLegendItem(
          context, 
          'Average', 
          Theme.of(context).colorScheme.tertiary
        ),
      ],
    );
  }

  Widget _buildLegendItem(BuildContext context, String label, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 12,
          height: 3,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          label,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7),
          ),
        ),
      ],
    );
  }

  Widget _buildSimpleChart(BuildContext context, List<int> userPoints, List<int> averagePoints) {
    final maxPoints = [...userPoints, ...averagePoints].reduce((a, b) => a > b ? a : b);
    final minPoints = [...userPoints, ...averagePoints].reduce((a, b) => a < b ? a : b);
    final range = maxPoints - minPoints;
    
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primaryContainer.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(12),
      ),
      child: CustomPaint(
        size: const Size(double.infinity, 176),
        painter: _ChartPainter(
          userPoints: userPoints,
          averagePoints: averagePoints,
          minValue: minPoints,
          maxValue: maxPoints,
          userColor: Theme.of(context).colorScheme.primary,
          averageColor: Theme.of(context).colorScheme.tertiary,
          gridColor: Theme.of(context).colorScheme.outline.withValues(alpha: 0.2),
          textColor: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
        ),
      ),
    );
  }

  Widget _buildChartStats(BuildContext context, List<int> weeklyPoints) {
    final average = weeklyPoints.reduce((a, b) => a + b) / weeklyPoints.length;
    final highest = weeklyPoints.reduce((a, b) => a > b ? a : b);
    final lowest = weeklyPoints.reduce((a, b) => a < b ? a : b);
    
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primaryContainer.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _buildStatColumn(context, 'Average', '${average.toStringAsFixed(1)}'),
          _buildStatColumn(context, 'Highest', '$highest'),
          _buildStatColumn(context, 'Lowest', '$lowest'),
          _buildStatColumn(context, 'Trend', _getTrend(weeklyPoints)),
        ],
      ),
    );
  }

  Widget _buildStatColumn(BuildContext context, String label, String value) {
    return Column(
      children: [
        Text(
          value,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.bold,
            color: Theme.of(context).colorScheme.primary,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7),
          ),
        ),
      ],
    );
  }

  String _getTrend(List<int> points) {
    if (points.length < 2) return '→';
    final recent = points.sublist(points.length - 3);
    final earlier = points.sublist(0, 3);
    final recentAvg = recent.reduce((a, b) => a + b) / recent.length;
    final earlierAvg = earlier.reduce((a, b) => a + b) / earlier.length;
    
    if (recentAvg > earlierAvg + 5) return '↗';
    if (recentAvg < earlierAvg - 5) return '↘';
    return '→';
  }
}

class _ChartPainter extends CustomPainter {
  final List<int> userPoints;
  final List<int> averagePoints;
  final int minValue;
  final int maxValue;
  final Color userColor;
  final Color averageColor;
  final Color gridColor;
  final Color textColor;

  _ChartPainter({
    required this.userPoints,
    required this.averagePoints,
    required this.minValue,
    required this.maxValue,
    required this.userColor,
    required this.averageColor,
    required this.gridColor,
    required this.textColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke;
    
    // Draw grid lines
    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    
    // Horizontal grid lines
    for (int i = 0; i <= 4; i++) {
      final y = size.height - (i * size.height / 4);
      canvas.drawLine(
        Offset(0, y),
        Offset(size.width, y),
        gridPaint,
      );
    }
    
    // Vertical grid lines
    for (int i = 0; i < userPoints.length; i++) {
      final x = i * (size.width / (userPoints.length - 1));
      canvas.drawLine(
        Offset(x, 0),
        Offset(x, size.height),
        gridPaint,
      );
    }
    
    // Draw user points line
    paint.color = userColor;
    final userPath = Path();
    for (int i = 0; i < userPoints.length; i++) {
      final x = i * (size.width / (userPoints.length - 1));
      final y = size.height - 
          ((userPoints[i] - minValue) / (maxValue - minValue)) * size.height;
      
      if (i == 0) {
        userPath.moveTo(x, y);
      } else {
        userPath.lineTo(x, y);
      }
      
      // Draw point circles
      canvas.drawCircle(Offset(x, y), 4, Paint()..color = userColor);
    }
    canvas.drawPath(userPath, paint);
    
    // Draw average points line
    paint.color = averageColor;
    final avgPath = Path();
    for (int i = 0; i < averagePoints.length; i++) {
      final x = i * (size.width / (averagePoints.length - 1));
      final y = size.height - 
          ((averagePoints[i] - minValue) / (maxValue - minValue)) * size.height;
      
      if (i == 0) {
        avgPath.moveTo(x, y);
      } else {
        avgPath.lineTo(x, y);
      }
      
      // Draw point circles
      canvas.drawCircle(Offset(x, y), 3, Paint()..color = averageColor);
    }
    
    // Draw dashed line for average
    final dashPaint = Paint()
      ..color = averageColor
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    
    _drawDashedPath(canvas, avgPath, dashPaint);
  }

  void _drawDashedPath(Canvas canvas, Path path, Paint paint) {
    final pathMetrics = path.computeMetrics();
    for (final pathMetric in pathMetrics) {
      double distance = 0.0;
      while (distance < pathMetric.length) {
        final segment = pathMetric.extractPath(distance, distance + 5);
        canvas.drawPath(segment, paint);
        distance += 10;
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}