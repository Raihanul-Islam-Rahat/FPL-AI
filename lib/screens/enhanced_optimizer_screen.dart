import 'package:flutter/material.dart';
import 'package:lineupgenius/services/fpl_data_service.dart';
import 'package:lineupgenius/services/ai_optimizer_service.dart';
import 'package:lineupgenius/services/squad_sharing_service.dart';
import 'package:lineupgenius/models/team.dart';
import 'package:lineupgenius/models/player.dart';
import 'package:lineupgenius/screens/manual_squad_builder_screen.dart';

class EnhancedOptimizerScreen extends StatefulWidget {
  const EnhancedOptimizerScreen({super.key});

  @override
  State<EnhancedOptimizerScreen> createState() => _EnhancedOptimizerScreenState();
}

class _EnhancedOptimizerScreenState extends State<EnhancedOptimizerScreen> with TickerProviderStateMixin {
  final FPLDataService _dataService = FPLDataService();
  final AIOptimizerService _aiOptimizer = AIOptimizerService();
  final SquadSharingService _sharingService = SquadSharingService();
  
  FPLTeam? _currentTeam;
  FPLTeam? _optimizedTeam;
  List<Map<String, dynamic>> _transferRecommendations = [];
  bool _isLoading = true;
  bool _isOptimizing = false;
  
  String _selectedStrategy = 'balanced';
  double _currentBudget = 100.0;
  int _freeTransfers = 1;
  
  late TabController _tabController;
  final GlobalKey _squadWidgetKey = GlobalKey();

  final List<Map<String, String>> _strategies = [
    {'key': 'balanced', 'name': 'Balanced', 'description': 'Even mix of risk and reward'},
    {'key': 'aggressive', 'name': 'Aggressive', 'description': 'High reward, high risk picks'},
    {'key': 'conservative', 'name': 'Conservative', 'description': 'Safe picks with steady returns'},
    {'key': 'differential', 'name': 'Differential', 'description': 'Low ownership contrarian picks'},
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _loadTeam();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadTeam() async {
    try {
      final team = await _dataService.getUserTeam();
      if (mounted) {
        setState(() {
          _currentTeam = team;
          _currentBudget = team.remainingBudget;
          _isLoading = false;
        });
        await _loadTransferRecommendations();
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _loadTransferRecommendations() async {
    if (_currentTeam == null) return;
    
    try {
      final recommendations = await _aiOptimizer.getAITransferRecommendations(
        currentTeam: _currentTeam!,
        freeTransfers: _freeTransfers,
        budget: _currentBudget,
      );
      
      if (mounted) {
        setState(() {
          _transferRecommendations = recommendations;
        });
      }
    } catch (e) {
      print('Error loading transfer recommendations: $e');
    }
  }

  Future<void> _optimizeSquad() async {
    if (_currentTeam == null) return;
    
    setState(() => _isOptimizing = true);
    
    try {
      final optimized = await _aiOptimizer.optimizeSquad(
        budget: _currentBudget,
        freeTransfers: _freeTransfers,
        currentSquad: _currentTeam!.squad,
        strategy: _selectedStrategy,
      );
      
      if (mounted) {
        setState(() {
          _optimizedTeam = optimized;
          _isOptimizing = false;
        });
        
        _showOptimizationResults();
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isOptimizing = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Optimization failed: $e')),
        );
      }
    }
  }

  void _showOptimizationResults() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => OptimizationResultsSheet(
        optimizedTeam: _optimizedTeam!,
        currentTeam: _currentTeam!,
        onAccept: _acceptOptimization,
        onShare: _shareOptimizedSquad,
        widgetKey: _squadWidgetKey,
      ),
    );
  }

  void _acceptOptimization() {
    setState(() {
      _currentTeam = _optimizedTeam;
      _optimizedTeam = null;
    });
    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Squad optimized successfully!')),
    );
  }

  Future<void> _shareOptimizedSquad() async {
    if (_optimizedTeam == null) return;
    
    await _sharingService.shareSquad(
      squad: _optimizedTeam!,
      gameweek: 15, // Current gameweek
      userId: 'user123',
      managerName: 'AI Optimizer User',
      widgetKey: _squadWidgetKey,
      format: ShareFormat.url,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        title: const Text('AI Squad Optimizer'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          IconButton(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => const ManualSquadBuilderScreen()),
            ),
            icon: const Icon(Icons.build_rounded),
            tooltip: 'Manual Squad Builder',
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(icon: Icon(Icons.auto_fix_high), text: 'Optimize'),
            Tab(icon: Icon(Icons.swap_horiz), text: 'Transfers'),
            Tab(icon: Icon(Icons.share), text: 'Share'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildOptimizeTab(),
          _buildTransfersTab(),
          _buildShareTab(),
        ],
      ),
    );
  }

  Widget _buildOptimizeTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildStrategySelector(),
          const SizedBox(height: 20),
          _buildBudgetSettings(),
          const SizedBox(height: 20),
          _buildCurrentSquadOverview(),
          const SizedBox(height: 20),
          _buildOptimizeButton(),
          if (_optimizedTeam != null) ...[
            const SizedBox(height: 20),
            _buildOptimizedSquadPreview(),
          ],
        ],
      ),
    );
  }

  Widget _buildStrategySelector() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'AI Optimization Strategy',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            ...strategies.map((strategy) => RadioListTile<String>(
              title: Text(strategy['name']!),
              subtitle: Text(strategy['description']!),
              value: strategy['key']!,
              groupValue: _selectedStrategy,
              onChanged: (value) {
                setState(() => _selectedStrategy = value!);
              },
            )),
          ],
        ),
      ),
    );
  }

  List<Map<String, String>> get strategies => _strategies;

  Widget _buildBudgetSettings() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Budget Configuration',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Budget: £${_currentBudget.toStringAsFixed(1)}M'),
                      Slider(
                        value: _currentBudget,
                        min: 80.0,
                        max: 100.0,
                        divisions: 40,
                        onChanged: (value) {
                          setState(() => _currentBudget = value);
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 20),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Free Transfers: $_freeTransfers'),
                      Slider(
                        value: _freeTransfers.toDouble(),
                        min: 1.0,
                        max: 5.0,
                        divisions: 4,
                        onChanged: (value) {
                          setState(() => _freeTransfers = value.round());
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCurrentSquadOverview() {
    if (_currentTeam == null) return const SizedBox.shrink();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Current Squad Analysis',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _buildStatItem(
                    'Predicted Points',
                    _currentTeam!.predictedPoints.toStringAsFixed(1),
                    Icons.trending_up,
                  ),
                ),
                Expanded(
                  child: _buildStatItem(
                    'Team Value',
                    '£${_currentTeam!.totalValue.toStringAsFixed(1)}M',
                    Icons.account_balance_wallet,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _buildStatItem(
                    'Risk Level',
                    _currentTeam!.riskLevel,
                    Icons.warning,
                  ),
                ),
                Expanded(
                  child: _buildStatItem(
                    'Avg Ownership',
                    '${_currentTeam!.averageOwnership.toStringAsFixed(1)}%',
                    Icons.people,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatItem(String label, String value, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        children: [
          Icon(icon, size: 24, color: Theme.of(context).colorScheme.primary),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOptimizeButton() {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton.icon(
        onPressed: _isOptimizing ? null : _optimizeSquad,
        icon: _isOptimizing 
            ? const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.auto_fix_high),
        label: Text(_isOptimizing ? 'Optimizing...' : 'Optimize Squad with AI'),
        style: ElevatedButton.styleFrom(
          padding: const EdgeInsets.all(16),
          backgroundColor: Theme.of(context).colorScheme.primary,
          foregroundColor: Colors.white,
        ),
      ),
    );
  }

  Widget _buildOptimizedSquadPreview() {
    if (_optimizedTeam == null) return const SizedBox.shrink();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.auto_awesome),
                const SizedBox(width: 8),
                const Text(
                  'AI Optimized Squad',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const Spacer(),
                TextButton(
                  onPressed: _showOptimizationResults,
                  child: const Text('View Details'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'Predicted Points: ${_optimizedTeam!.predictedPoints.toStringAsFixed(1)} '
              '(+${(_optimizedTeam!.predictedPoints - _currentTeam!.predictedPoints).toStringAsFixed(1)})',
              style: const TextStyle(fontWeight: FontWeight.w500),
            ),
            if (_optimizedTeam!.edgeScore != null)
              Text(
                'AI Edge Score: ${_optimizedTeam!.edgeScore!.toStringAsFixed(1)}',
                style: const TextStyle(fontWeight: FontWeight.w500),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildTransfersTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'AI Transfer Recommendations',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          if (_transferRecommendations.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Center(
                  child: Text('No transfer recommendations at this time'),
                ),
              ),
            )
          else
            ..._transferRecommendations.map((rec) => _buildTransferCard(rec)),
        ],
      ),
    );
  }

  Widget _buildTransferCard(Map<String, dynamic> recommendation) {
    final Player outPlayer = recommendation['out'];
    final Player inPlayer = recommendation['in'];
    final double improvement = recommendation['improvement'];
    final double cost = recommendation['cost'];
    final String reason = recommendation['reason'];

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: Colors.red.shade100,
                  child: const Icon(Icons.arrow_upward, color: Colors.red),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${outPlayer.name} → ${inPlayer.name}',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      Text(
                        reason,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
                        ),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '+${improvement.toStringAsFixed(1)} pts',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.green,
                      ),
                    ),
                    Text(
                      cost >= 0 ? '+£${cost.toStringAsFixed(1)}M' : '-£${(-cost).toStringAsFixed(1)}M',
                      style: TextStyle(
                        color: cost >= 0 ? Colors.red : Colors.green,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildShareTab() {
    if (_currentTeam == null) return const SizedBox.shrink();

    return RepaintBoundary(
      key: _squadWidgetKey,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Share Your Squad',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            _buildShareableSquadCard(),
            const SizedBox(height: 20),
            _buildShareOptions(),
          ],
        ),
      ),
    );
  }

  Widget _buildShareableSquadCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.person),
                const SizedBox(width: 8),
                const Text(
                  'My FPL Squad - GW15',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text('Formation: ${_currentTeam!.formation}'),
            Text('Predicted Points: ${_currentTeam!.predictedPoints.toStringAsFixed(1)}'),
            Text('Total Value: £${_currentTeam!.totalValue.toStringAsFixed(1)}M'),
            const SizedBox(height: 12),
            const Text(
              'Starting XI:',
              style: TextStyle(fontWeight: FontWeight.w500),
            ),
            ..._currentTeam!.startingXI.map((player) => Padding(
              padding: const EdgeInsets.only(left: 16, top: 4),
              child: Text('${player.name} (${player.position})'),
            )),
          ],
        ),
      ),
    );
  }

  Widget _buildShareOptions() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ElevatedButton.icon(
          onPressed: () => _shareSquad(ShareFormat.url),
          icon: const Icon(Icons.link),
          label: const Text('Share Link'),
        ),
        const SizedBox(height: 8),
        ElevatedButton.icon(
          onPressed: () => _shareSquad(ShareFormat.image),
          icon: const Icon(Icons.image),
          label: const Text('Share as Image'),
        ),
        const SizedBox(height: 8),
        ElevatedButton.icon(
          onPressed: () => _shareSquad(ShareFormat.text),
          icon: const Icon(Icons.text_fields),
          label: const Text('Share as Text'),
        ),
        const SizedBox(height: 8),
        ElevatedButton.icon(
          onPressed: () => _shareSquad(ShareFormat.widget),
          icon: const Icon(Icons.code),
          label: const Text('Get Embed Code'),
        ),
      ],
    );
  }

  Future<void> _shareSquad(ShareFormat format) async {
    await _sharingService.shareSquad(
      squad: _currentTeam!,
      gameweek: 15,
      userId: 'user123',
      managerName: 'FPL Manager',
      widgetKey: _squadWidgetKey,
      format: format,
    );
  }
}

class OptimizationResultsSheet extends StatelessWidget {
  final FPLTeam optimizedTeam;
  final FPLTeam currentTeam;
  final VoidCallback onAccept;
  final VoidCallback onShare;
  final GlobalKey widgetKey;

  const OptimizationResultsSheet({
    super.key,
    required this.optimizedTeam,
    required this.currentTeam,
    required this.onAccept,
    required this.onShare,
    required this.widgetKey,
  });

  @override
  Widget build(BuildContext context) {
    final improvement = optimizedTeam.predictedPoints - currentTeam.predictedPoints;
    
    return Container(
      height: MediaQuery.of(context).size.height * 0.8,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primary,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
            ),
            child: Row(
              children: [
                const Icon(Icons.auto_awesome, color: Colors.white),
                const SizedBox(width: 12),
                const Text(
                  'AI Optimization Results',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                const Spacer(),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close, color: Colors.white),
                ),
              ],
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceAround,
                            children: [
                              Column(
                                children: [
                                  const Text('Predicted Points'),
                                  const SizedBox(height: 4),
                                  Text(
                                    optimizedTeam.predictedPoints.toStringAsFixed(1),
                                    style: const TextStyle(
                                      fontSize: 24,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                              Column(
                                children: [
                                  const Text('Improvement'),
                                  const SizedBox(height: 4),
                                  Text(
                                    improvement >= 0 
                                        ? '+${improvement.toStringAsFixed(1)}'
                                        : improvement.toStringAsFixed(1),
                                    style: TextStyle(
                                      fontSize: 24,
                                      fontWeight: FontWeight.bold,
                                      color: improvement >= 0 ? Colors.green : Colors.red,
                                    ),
                                  ),
                                ],
                              ),
                              if (optimizedTeam.edgeScore != null)
                                Column(
                                  children: [
                                    const Text('Edge Score'),
                                    const SizedBox(height: 4),
                                    Text(
                                      optimizedTeam.edgeScore!.toStringAsFixed(1),
                                      style: const TextStyle(
                                        fontSize: 24,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Optimized Squad',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  ...optimizedTeam.squad.map((player) => ListTile(
                    leading: CircleAvatar(
                      child: Text(player.position),
                    ),
                    title: Text(player.name),
                    subtitle: Text(player.team),
                    trailing: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          '${player.predictedPoints.toStringAsFixed(1)} pts',
                          style: const TextStyle(fontWeight: FontWeight.w500),
                        ),
                        Text('£${player.price.toStringAsFixed(1)}M'),
                      ],
                    ),
                  )),
                ],
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: onShare,
                    icon: const Icon(Icons.share),
                    label: const Text('Share'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: onAccept,
                    icon: const Icon(Icons.check),
                    label: const Text('Accept'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}