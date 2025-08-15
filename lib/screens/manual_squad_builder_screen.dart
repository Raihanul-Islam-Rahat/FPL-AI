import 'package:flutter/material.dart';
import 'package:lineupgenius/services/fpl_data_service.dart';
import 'package:lineupgenius/services/ai_optimizer_service.dart';
import 'package:lineupgenius/models/team.dart';
import 'package:lineupgenius/models/player.dart';

class ManualSquadBuilderScreen extends StatefulWidget {
  const ManualSquadBuilderScreen({super.key});

  @override
  State<ManualSquadBuilderScreen> createState() => _ManualSquadBuilderScreenState();
}

class _ManualSquadBuilderScreenState extends State<ManualSquadBuilderScreen> with TickerProviderStateMixin {
  final FPLDataService _dataService = FPLDataService();
  final AIOptimizerService _aiService = AIOptimizerService();
  
  List<Player> _allPlayers = [];
  List<Player> _squadPlayers = [];
  List<Player> _filteredPlayers = [];
  List<Player> _startingXI = [];
  
  bool _isLoading = true;
  double _remainingBudget = 100.0;
  String _selectedFormation = '3-4-3';
  String _searchQuery = '';
  String _positionFilter = 'All';
  String _teamFilter = 'All';
  String _sortBy = 'predictedPoints';
  bool _sortAscending = false;
  
  late TabController _tabController;
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  
  final List<String> _formations = ['3-4-3', '3-5-2', '4-3-3', '4-4-2', '4-5-1', '5-3-2', '5-4-1'];
  final List<String> _positions = ['All', 'GKP', 'DEF', 'MID', 'FWD'];
  final List<String> _sortOptions = ['predictedPoints', 'price', 'selectedBy', 'form'];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(_animationController);
    _loadData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _animationController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    try {
      final players = await _dataService.getAllPlayers();
      final currentTeam = await _dataService.getUserTeam();
      
      setState(() {
        _allPlayers = players;
        _squadPlayers = currentTeam.squad.toList();
        _startingXI = currentTeam.startingXI.toList();
        _remainingBudget = currentTeam.remainingBudget;
        _selectedFormation = currentTeam.formation;
        _filteredPlayers = _allPlayers;
        _isLoading = false;
      });
      
      _animationController.forward();
      _applyFilters();
    } catch (e) {
      setState(() => _isLoading = false);
      _showErrorSnackBar('Failed to load data: $e');
    }
  }

  void _applyFilters() {
    List<Player> filtered = _allPlayers.where((player) {
      final matchesSearch = _searchQuery.isEmpty || 
          player.name.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          player.team.toLowerCase().contains(_searchQuery.toLowerCase());
      
      final matchesPosition = _positionFilter == 'All' || player.position == _positionFilter;
      final matchesTeam = _teamFilter == 'All' || player.team == _teamFilter;
      final notInSquad = !_squadPlayers.any((p) => p.id == player.id);
      
      return matchesSearch && matchesPosition && matchesTeam && notInSquad;
    }).toList();

    // Apply sorting
    filtered.sort((a, b) {
      switch (_sortBy) {
        case 'predictedPoints':
          return _sortAscending 
              ? a.predictedPoints.compareTo(b.predictedPoints)
              : b.predictedPoints.compareTo(a.predictedPoints);
        case 'price':
          return _sortAscending 
              ? a.price.compareTo(b.price)
              : b.price.compareTo(a.price);
        case 'selectedBy':
          return _sortAscending 
              ? a.selectedBy.compareTo(b.selectedBy)
              : b.selectedBy.compareTo(a.selectedBy);
        case 'form':
          return _sortAscending 
              ? a.form.compareTo(b.form)
              : b.form.compareTo(a.form);
        default:
          return 0;
      }
    });

    setState(() {
      _filteredPlayers = filtered;
    });
  }

  void _addPlayer(Player player) {
    if (_squadPlayers.length >= 15) {
      _showErrorSnackBar('Squad is full (15 players maximum)');
      return;
    }

    final positionCount = _getPositionCount(player.position);
    final maxForPosition = _getMaxForPosition(player.position);
    
    if (positionCount >= maxForPosition) {
      _showErrorSnackBar('Maximum ${player.position} players reached');
      return;
    }

    final squadCost = _squadPlayers.fold(0.0, (sum, p) => sum + p.price);
    if (squadCost + player.price > 100.0) {
      _showErrorSnackBar('Not enough budget (£${(100.0 - squadCost).toStringAsFixed(1)}M remaining)');
      return;
    }

    setState(() {
      _squadPlayers.add(player);
      _remainingBudget = 100.0 - squadCost - player.price;
      _applyFilters();
      _updateStartingXI();
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('${player.name} added to squad'),
        backgroundColor: Colors.green,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _removePlayer(Player player) {
    setState(() {
      _squadPlayers.removeWhere((p) => p.id == player.id);
      _startingXI.removeWhere((p) => p.id == player.id);
      _remainingBudget = 100.0 - _squadPlayers.fold(0.0, (sum, p) => sum + p.price);
      _applyFilters();
      _updateStartingXI();
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('${player.name} removed from squad'),
        backgroundColor: Colors.orange,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _updateStartingXI() {
    // Auto-select best starting XI based on predicted points
    final gkp = _squadPlayers.where((p) => p.position == 'GKP').toList()
      ..sort((a, b) => b.predictedPoints.compareTo(a.predictedPoints));
    
    final def = _squadPlayers.where((p) => p.position == 'DEF').toList()
      ..sort((a, b) => b.predictedPoints.compareTo(a.predictedPoints));
    
    final mid = _squadPlayers.where((p) => p.position == 'MID').toList()
      ..sort((a, b) => b.predictedPoints.compareTo(a.predictedPoints));
    
    final fwd = _squadPlayers.where((p) => p.position == 'FWD').toList()
      ..sort((a, b) => b.predictedPoints.compareTo(a.predictedPoints));

    // Formation logic
    final formationParts = _selectedFormation.split('-').map(int.parse).toList();
    final defCount = formationParts[0];
    final midCount = formationParts[1];
    final fwdCount = formationParts[2];

    List<Player> newXI = [];
    
    // Add best GKP
    if (gkp.isNotEmpty) newXI.add(gkp.first);
    
    // Add defenders based on formation
    newXI.addAll(def.take(defCount));
    
    // Add midfielders based on formation
    newXI.addAll(mid.take(midCount));
    
    // Add forwards based on formation
    newXI.addAll(fwd.take(fwdCount));

    setState(() {
      _startingXI = newXI;
    });
  }

  void _togglePlayerInXI(Player player) {
    if (_startingXI.any((p) => p.id == player.id)) {
      setState(() {
        _startingXI.removeWhere((p) => p.id == player.id);
      });
    } else if (_startingXI.length < 11) {
      setState(() {
        _startingXI.add(player);
      });
    }
  }

  int _getPositionCount(String position) {
    return _squadPlayers.where((p) => p.position == position).length;
  }

  int _getMaxForPosition(String position) {
    switch (position) {
      case 'GKP': return 2;
      case 'DEF': return 5;
      case 'MID': return 5;
      case 'FWD': return 3;
      default: return 0;
    }
  }

  Map<String, dynamic> _analyzeXI() {
    if (_startingXI.isEmpty) return {};
    
    final totalPredictedPoints = _startingXI.fold(0.0, (sum, p) => sum + p.predictedPoints);
    final averageOwnership = _startingXI.fold(0.0, (sum, p) => sum + p.selectedBy) / _startingXI.length;
    final totalValue = _startingXI.fold(0.0, (sum, p) => sum + p.price);
    final riskScore = _startingXI.fold(0.0, (sum, p) => sum + p.injuryRisk) / _startingXI.length;
    
    return {
      'totalPredictedPoints': totalPredictedPoints,
      'averageOwnership': averageOwnership,
      'totalValue': totalValue,
      'riskScore': riskScore,
      'differentialCount': _startingXI.where((p) => p.selectedBy < 10.0).length,
      'captainOptions': _startingXI.where((p) => p.predictedPoints >= 6.0).toList(),
    };
  }

  void _showErrorSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red,
        behavior: SnackBarBehavior.floating,
      ),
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
        title: const Text('Manual Squad Builder'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(icon: Icon(Icons.search), text: 'Players'),
            Tab(icon: Icon(Icons.group), text: 'My Squad'),
            Tab(icon: Icon(Icons.analytics), text: 'XI Analysis'),
          ],
        ),
      ),
      body: FadeTransition(
        opacity: _fadeAnimation,
        child: TabBarView(
          controller: _tabController,
          children: [
            _buildPlayersTab(),
            _buildSquadTab(),
            _buildAnalysisTab(),
          ],
        ),
      ),
    );
  }

  Widget _buildPlayersTab() {
    return Column(
      children: [
        _buildFilters(),
        Expanded(child: _buildPlayersList()),
      ],
    );
  }

  Widget _buildFilters() {
    return Container(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          TextField(
            onChanged: (value) {
              _searchQuery = value;
              _applyFilters();
            },
            decoration: InputDecoration(
              hintText: 'Search players...',
              prefixIcon: const Icon(Icons.search),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  value: _positionFilter,
                  decoration: InputDecoration(
                    labelText: 'Position',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  items: _positions.map((pos) => DropdownMenuItem(
                    value: pos,
                    child: Text(pos),
                  )).toList(),
                  onChanged: (value) {
                    setState(() => _positionFilter = value!);
                    _applyFilters();
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: DropdownButtonFormField<String>(
                  value: _sortBy,
                  decoration: InputDecoration(
                    labelText: 'Sort by',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  items: _sortOptions.map((sort) => DropdownMenuItem(
                    value: sort,
                    child: Text(sort.replaceAll('predictedPoints', 'Predicted Points')
                        .replaceAll('selectedBy', 'Ownership')
                        .replaceAll('price', 'Price')
                        .replaceAll('form', 'Form')),
                  )).toList(),
                  onChanged: (value) {
                    setState(() => _sortBy = value!);
                    _applyFilters();
                  },
                ),
              ),
              IconButton(
                onPressed: () {
                  setState(() => _sortAscending = !_sortAscending);
                  _applyFilters();
                },
                icon: Icon(_sortAscending ? Icons.arrow_upward : Icons.arrow_downward),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPlayersList() {
    if (_filteredPlayers.isEmpty) {
      return const Center(
        child: Text('No players found matching your criteria'),
      );
    }

    return ListView.builder(
      itemCount: _filteredPlayers.length,
      itemBuilder: (context, index) {
        final player = _filteredPlayers[index];
        return _buildPlayerCard(player, showAddButton: true);
      },
    );
  }

  Widget _buildPlayerCard(Player player, {bool showAddButton = false, bool showRemoveButton = false}) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: _getPositionColor(player.position),
          child: Text(
            player.position,
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 11),
          ),
        ),
        title: Text(player.name, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(player.team),
            Row(
              children: [
                Text('£${player.price.toStringAsFixed(1)}M'),
                const SizedBox(width: 12),
                Text('${player.predictedPoints.toStringAsFixed(1)} pts'),
                const SizedBox(width: 12),
                Text('${player.selectedBy.toStringAsFixed(1)}% owned'),
              ],
            ),
          ],
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (showAddButton)
              IconButton(
                onPressed: () => _addPlayer(player),
                icon: const Icon(Icons.add_circle, color: Colors.green),
              ),
            if (showRemoveButton)
              IconButton(
                onPressed: () => _removePlayer(player),
                icon: const Icon(Icons.remove_circle, color: Colors.red),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildSquadTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSquadStats(),
          const SizedBox(height: 16),
          _buildFormationSelector(),
          const SizedBox(height: 16),
          _buildSquadList(),
        ],
      ),
    );
  }

  Widget _buildSquadStats() {
    final squadCost = _squadPlayers.fold(0.0, (sum, p) => sum + p.price);
    final gkpCount = _getPositionCount('GKP');
    final defCount = _getPositionCount('DEF');
    final midCount = _getPositionCount('MID');
    final fwdCount = _getPositionCount('FWD');

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Squad Overview', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(child: _buildStatItem('Players', '${_squadPlayers.length}/15')),
                Expanded(child: _buildStatItem('Budget Used', '£${squadCost.toStringAsFixed(1)}M')),
                Expanded(child: _buildStatItem('Remaining', '£${_remainingBudget.toStringAsFixed(1)}M')),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(child: _buildStatItem('GKP', '$gkpCount/2')),
                Expanded(child: _buildStatItem('DEF', '$defCount/5')),
                Expanded(child: _buildStatItem('MID', '$midCount/5')),
                Expanded(child: _buildStatItem('FWD', '$fwdCount/3')),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatItem(String label, String value) {
    return Column(
      children: [
        Text(value, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        Text(label, style: TextStyle(fontSize: 12, color: Colors.grey[600])),
      ],
    );
  }

  Widget _buildFormationSelector() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Formation', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: _selectedFormation,
              decoration: InputDecoration(
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
              items: _formations.map((formation) => DropdownMenuItem(
                value: formation,
                child: Text(formation),
              )).toList(),
              onChanged: (value) {
                setState(() {
                  _selectedFormation = value!;
                  _updateStartingXI();
                });
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSquadList() {
    if (_squadPlayers.isEmpty) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Center(
            child: Text('No players in squad yet. Go to Players tab to add players.'),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('My Squad', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        ..._squadPlayers.map((player) => _buildPlayerCard(player, showRemoveButton: true)),
      ],
    );
  }

  Widget _buildAnalysisTab() {
    final analysis = _analyzeXI();
    
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildXIOverview(analysis),
          const SizedBox(height: 16),
          _buildStartingXI(),
          const SizedBox(height: 16),
          _buildXIAnalysis(analysis),
          const SizedBox(height: 16),
          _buildCaptainSuggestions(analysis),
        ],
      ),
    );
  }

  Widget _buildXIOverview(Map<String, dynamic> analysis) {
    if (analysis.isEmpty) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Center(
            child: Text('Build your squad first to see XI analysis'),
          ),
        ),
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Starting XI Overview', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(child: _buildStatItem('Predicted Points', '${analysis['totalPredictedPoints']?.toStringAsFixed(1) ?? '0'}')),
                Expanded(child: _buildStatItem('Team Value', '£${analysis['totalValue']?.toStringAsFixed(1) ?? '0'}M')),
                Expanded(child: _buildStatItem('Avg Ownership', '${analysis['averageOwnership']?.toStringAsFixed(1) ?? '0'}%')),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(child: _buildStatItem('Risk Score', '${(analysis['riskScore'] * 100)?.toStringAsFixed(0) ?? '0'}%')),
                Expanded(child: _buildStatItem('Differentials', '${analysis['differentialCount'] ?? 0}')),
                Expanded(child: _buildStatItem('Formation', _selectedFormation)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStartingXI() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Text('Starting XI', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                const Spacer(),
                Text('${_startingXI.length}/11', style: const TextStyle(fontWeight: FontWeight.w500)),
              ],
            ),
            const SizedBox(height: 12),
            if (_startingXI.isEmpty)
              const Text('Auto-selected based on predicted points and formation')
            else
              ..._startingXI.map((player) => ListTile(
                contentPadding: EdgeInsets.zero,
                leading: CircleAvatar(
                  backgroundColor: _getPositionColor(player.position),
                  child: Text(player.position, style: const TextStyle(color: Colors.white, fontSize: 11)),
                ),
                title: Text(player.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text('${player.team} - £${player.price.toStringAsFixed(1)}M'),
                trailing: Text('${player.predictedPoints.toStringAsFixed(1)} pts'),
              )),
          ],
        ),
      ),
    );
  }

  Widget _buildXIAnalysis(Map<String, dynamic> analysis) {
    if (analysis.isEmpty) return const SizedBox.shrink();

    final riskScore = analysis['riskScore'] ?? 0.0;
    final ownershipScore = analysis['averageOwnership'] ?? 0.0;
    
    String riskAssessment = riskScore > 0.6 ? 'High Risk' : riskScore > 0.3 ? 'Medium Risk' : 'Low Risk';
    String ownershipAssessment = ownershipScore > 40 ? 'Template Heavy' : ownershipScore < 20 ? 'Very Differential' : 'Balanced';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('XI Analysis', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            _buildAnalysisItem('Risk Assessment', riskAssessment, _getRiskColor(riskScore)),
            _buildAnalysisItem('Ownership Profile', ownershipAssessment, _getOwnershipColor(ownershipScore)),
            _buildAnalysisItem('Differential Players', '${analysis['differentialCount']}', Colors.blue),
            const SizedBox(height: 12),
            const Text('Recommendations:', style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            ..._getRecommendations(analysis).map((rec) => Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('• ', style: TextStyle(fontWeight: FontWeight.bold)),
                  Expanded(child: Text(rec)),
                ],
              ),
            )),
          ],
        ),
      ),
    );
  }

  Widget _buildAnalysisItem(String label, String value, Color color) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Text('$label: ', style: const TextStyle(fontWeight: FontWeight.w500)),
          Text(value, style: TextStyle(color: color, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Widget _buildCaptainSuggestions(Map<String, dynamic> analysis) {
    final captainOptions = analysis['captainOptions'] as List<Player>? ?? [];
    
    if (captainOptions.isEmpty) {
      return const SizedBox.shrink();
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Captain Suggestions', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            ...captainOptions.take(3).map((player) => ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.star, color: Colors.amber),
              title: Text(player.name, style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text('${player.team} - ${player.predictedPoints.toStringAsFixed(1)} predicted points'),
              trailing: Text('${player.selectedBy.toStringAsFixed(1)}%'),
            )),
          ],
        ),
      ),
    );
  }

  Color _getPositionColor(String position) {
    switch (position) {
      case 'GKP': return Colors.orange;
      case 'DEF': return Colors.blue;
      case 'MID': return Colors.green;
      case 'FWD': return Colors.red;
      default: return Colors.grey;
    }
  }

  Color _getRiskColor(double risk) {
    if (risk > 0.6) return Colors.red;
    if (risk > 0.3) return Colors.orange;
    return Colors.green;
  }

  Color _getOwnershipColor(double ownership) {
    if (ownership > 40) return Colors.red;
    if (ownership < 20) return Colors.blue;
    return Colors.green;
  }

  List<String> _getRecommendations(Map<String, dynamic> analysis) {
    final recommendations = <String>[];
    final riskScore = analysis['riskScore'] ?? 0.0;
    final ownershipScore = analysis['averageOwnership'] ?? 0.0;
    final differentialCount = analysis['differentialCount'] ?? 0;

    if (riskScore > 0.5) {
      recommendations.add('High injury risk detected - consider safer alternatives');
    }

    if (ownershipScore > 40) {
      recommendations.add('Template heavy team - consider more differential picks');
    }

    if (differentialCount > 5) {
      recommendations.add('Very differential team - high risk/reward potential');
    }

    if (_startingXI.length < 11) {
      recommendations.add('Complete your starting XI by adding ${11 - _startingXI.length} more players');
    }

    if (recommendations.isEmpty) {
      recommendations.add('Well-balanced team with good risk/reward profile');
    }

    return recommendations;
  }
}