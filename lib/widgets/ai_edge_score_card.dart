import 'package:flutter/material.dart';
import 'dart:math' as math;

class AIEdgeScoreCard extends StatefulWidget {
  final double edgeScore;
  final double predictedPoints;
  final String strategy;
  final DateTime? lastOptimized;
  final VoidCallback? onOptimize;

  const AIEdgeScoreCard({
    super.key,
    required this.edgeScore,
    required this.predictedPoints,
    this.strategy = 'balanced',
    this.lastOptimized,
    this.onOptimize,
  });

  @override
  State<AIEdgeScoreCard> createState() => _AIEdgeScoreCardState();
}

class _AIEdgeScoreCardState extends State<AIEdgeScoreCard>
    with TickerProviderStateMixin {
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;
  
  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      duration: const Duration(seconds: 2),
      vsync: this,
    );
    _pulseAnimation = Tween<double>(
      begin: 0.95,
      end: 1.05,
    ).animate(CurvedAnimation(
      parent: _pulseController,
      curve: Curves.easeInOut,
    ));
    
    _pulseController.repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final edgeColor = _getEdgeScoreColor(widget.edgeScore);
    
    return Card(
      elevation: 8,
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              edgeColor.withOpacity(0.1),
              colorScheme.surface,
            ],
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: edgeColor.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    Icons.auto_awesome,
                    color: edgeColor,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'AI Edge Score',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        _getEdgeScoreDescription(widget.edgeScore),
                        style: TextStyle(
                          color: colorScheme.onSurface.withOpacity(0.7),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                if (widget.onOptimize != null)
                  IconButton(
                    onPressed: widget.onOptimize,
                    icon: const Icon(Icons.refresh),
                    tooltip: 'Optimize Squad',
                  ),
              ],
            ),
            const SizedBox(height: 20),
            
            // Main Edge Score Display
            Center(
              child: AnimatedBuilder(
                animation: _pulseAnimation,
                builder: (context, child) {
                  return Transform.scale(
                    scale: widget.edgeScore >= 90 ? _pulseAnimation.value : 1.0,
                    child: Container(
                      width: 120,
                      height: 120,
                      child: CustomPaint(
                        painter: CircularScorePainter(
                          score: widget.edgeScore,
                          color: edgeColor,
                        ),
                        child: Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                widget.edgeScore.toStringAsFixed(1),
                                style: TextStyle(
                                  fontSize: 28,
                                  fontWeight: FontWeight.bold,
                                  color: edgeColor,
                                ),
                              ),
                              const Text(
                                'EDGE',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                  letterSpacing: 1.2,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            
            const SizedBox(height: 20),
            
            // Stats Row
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _buildStatItem(
                  'Predicted',
                  '${widget.predictedPoints.toStringAsFixed(1)} pts',
                  Icons.trending_up,
                ),
                _buildStatItem(
                  'Strategy',
                  widget.strategy.toUpperCase(),
                  Icons.psychology,
                ),
                _buildStatItem(
                  'Updated',
                  _formatLastOptimized(),
                  Icons.schedule,
                ),
              ],
            ),
            
            const SizedBox(height: 16),
            
            // Edge Score Breakdown
            _buildEdgeBreakdown(),
            
            if (widget.onOptimize != null) ...[
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: widget.onOptimize,
                  icon: const Icon(Icons.auto_fix_high),
                  label: const Text('Optimize with AI'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: edgeColor,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildStatItem(String label, String value, IconData icon) {
    return Column(
      children: [
        Icon(
          icon,
          size: 20,
          color: Theme.of(context).colorScheme.primary,
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 12,
          ),
        ),
        Text(
          label,
          style: TextStyle(
            fontSize: 10,
            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
          ),
        ),
      ],
    );
  }

  Widget _buildEdgeBreakdown() {
    final factors = [
      {'label': 'Form', 'score': 85.0, 'color': Colors.green},
      {'label': 'Fixtures', 'score': 78.0, 'color': Colors.orange},
      {'label': 'Value', 'score': 92.0, 'color': Colors.blue},
      {'label': 'Risk', 'score': 70.0, 'color': Colors.red},
    ];
    
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Edge Factors',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        ...factors.map((factor) => Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Row(
            children: [
              Expanded(
                flex: 2,
                child: Text(
                  factor['label'] as String,
                  style: const TextStyle(fontSize: 12),
                ),
              ),
              Expanded(
                flex: 3,
                child: LinearProgressIndicator(
                  value: (factor['score'] as double) / 100,
                  backgroundColor: Colors.grey.shade300,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    factor['color'] as Color,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${(factor['score'] as double).round()}',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        )),
      ],
    );
  }

  Color _getEdgeScoreColor(double score) {
    if (score >= 90) return Colors.green;
    if (score >= 80) return Colors.lightGreen;
    if (score >= 70) return Colors.orange;
    if (score >= 60) return Colors.deepOrange;
    return Colors.red;
  }

  String _getEdgeScoreDescription(double score) {
    if (score >= 90) return 'Exceptional advantage over averages';
    if (score >= 80) return 'Strong competitive edge';
    if (score >= 70) return 'Above average performance';
    if (score >= 60) return 'Moderate advantage';
    return 'Room for optimization';
  }

  String _formatLastOptimized() {
    if (widget.lastOptimized == null) return 'Never';
    
    final now = DateTime.now();
    final diff = now.difference(widget.lastOptimized!);
    
    if (diff.inDays > 0) return '${diff.inDays}d ago';
    if (diff.inHours > 0) return '${diff.inHours}h ago';
    if (diff.inMinutes > 0) return '${diff.inMinutes}m ago';
    return 'Just now';
  }
}

class CircularScorePainter extends CustomPainter {
  final double score;
  final Color color;

  CircularScorePainter({
    required this.score,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2 - 8;
    
    // Background circle
    final backgroundPaint = Paint()
      ..color = Colors.grey.shade300
      ..strokeWidth = 8
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    
    canvas.drawCircle(center, radius, backgroundPaint);
    
    // Progress arc
    final progressPaint = Paint()
      ..color = color
      ..strokeWidth = 8
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    
    final sweepAngle = (score / 100) * 2 * math.pi;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2, // Start from top
      sweepAngle,
      false,
      progressPaint,
    );
    
    // Glow effect for high scores
    if (score >= 90) {
      final glowPaint = Paint()
        ..color = color.withOpacity(0.3)
        ..strokeWidth = 12
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round;
      
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -math.pi / 2,
        sweepAngle,
        false,
        glowPaint,
      );
    }
  }

  @override
  bool shouldRepaint(CustomPainter oldDelegate) => true;
}