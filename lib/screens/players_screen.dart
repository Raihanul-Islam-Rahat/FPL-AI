import 'package:flutter/material.dart';
import 'package:lineupgenius/services/fpl_data_service.dart';
import 'package:lineupgenius/models/player.dart';
import 'package:lineupgenius/widgets/player_card.dart';

class PlayersScreen extends StatefulWidget {
  const PlayersScreen({super.key});

  @override
  State<PlayersScreen> createState() => _PlayersScreenState();
}

class _PlayersScreenState extends State<PlayersScreen> with TickerProviderStateMixin {
  final FPLDataService _dataService = FPLDataService();
  final TextEditingController _searchController = TextEditingController();
  
  List<Player> _allPlayers = [];
  List<Player> _filteredPlayers = [];
  String _selectedPosition = 'ALL';
  String _sortBy = 'predicted_points';
  bool _isLoading = true;
  
  late TabController _tabController;

  final List<String> _positions = ['ALL', 'GKP', 'DEF', 'MID', 'FWD'];
  final Map<String, String> _sortOptions = {
    'predicted_points': 'Predicted Points',
    'total_points': 'Total Points',
    'price': 'Price',
    'value': 'Value (Points/£)',
    'name': 'Name',
  };

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: _positions.length, vsync: this);
    _loadPlayers();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadPlayers() async {
    try {
      final players = await _dataService.getAllPlayers();
      if (mounted) {
        setState(() {
          _allPlayers = players;
          _applyFilters();
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _applyFilters() {
    List<Player> filtered = _allPlayers;
    
    // Filter by position
    if (_selectedPosition != 'ALL') {
      filtered = filtered.where((p) => p.position == _selectedPosition).toList();
    }
    
    // Filter by search term
    final searchTerm = _searchController.text.toLowerCase();
    if (searchTerm.isNotEmpty) {
      filtered = filtered.where((p) => 
        p.name.toLowerCase().contains(searchTerm) ||
        p.team.toLowerCase().contains(searchTerm)
      ).toList();
    }
    
    // Sort players
    filtered.sort((a, b) {
      switch (_sortBy) {
        case 'predicted_points':
          return b.predictedPoints.compareTo(a.predictedPoints);
        case 'total_points':
          return b.totalPoints.compareTo(a.totalPoints);
        case 'price':
          return b.price.compareTo(a.price);
        case 'value':
          return b.valueRating.compareTo(a.valueRating);
        case 'name':
          return a.name.compareTo(b.name);
        default:
          return 0;
      }
    });
    
    _filteredPlayers = filtered;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : NestedScrollView(
              headerSliverBuilder: (context, innerBoxIsScrolled) => [
                SliverAppBar(
                  floating: true,
                  pinned: true,
                  expandedHeight: 160.0,
                  backgroundColor: Theme.of(context).colorScheme.primary,
                  flexibleSpace: FlexibleSpaceBar(
                    title: Text(
                      'Players',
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
                    ),
                  ),
                  bottom: PreferredSize(
                    preferredSize: const Size.fromHeight(108),
                    child: Container(
                      color: Theme.of(context).colorScheme.surface,
                      child: Column(
                        children: [
                          _buildSearchBar(),
                          _buildPositionTabs(),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
              body: Column(
                children: [
                  _buildSortFilter(),
                  Expanded(
                    child: _filteredPlayers.isEmpty
                        ? _buildEmptyState()
                        : ListView.builder(
                            padding: const EdgeInsets.all(16),
                            itemCount: _filteredPlayers.length,
                            itemBuilder: (context, index) => PlayerCard(
                              player: _filteredPlayers[index],
                            ),
                          ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: TextField(
        controller: _searchController,
        decoration: InputDecoration(
          hintText: 'Search players or teams...',
          prefixIcon: const Icon(Icons.search_rounded),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide.none,
          ),
          filled: true,
          fillColor: Theme.of(context).colorScheme.primaryContainer.withValues(alpha: 0.1),
        ),
        onChanged: (_) {
          setState(() => _applyFilters());
        },
      ),
    );
  }

  Widget _buildPositionTabs() {
    return TabBar(
      controller: _tabController,
      isScrollable: true,
      tabAlignment: TabAlignment.start,
      labelColor: Theme.of(context).colorScheme.primary,
      unselectedLabelColor: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
      indicatorColor: Theme.of(context).colorScheme.primary,
      tabs: _positions.map((position) => 
        Tab(text: position == 'ALL' ? 'All Players' : position)
      ).toList(),
      onTap: (index) {
        setState(() {
          _selectedPosition = _positions[index];
          _applyFilters();
        });
      },
    );
  }

  Widget _buildSortFilter() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      color: Theme.of(context).colorScheme.surface,
      child: Row(
        children: [
          Icon(
            Icons.sort_rounded,
            color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
            size: 20,
          ),
          const SizedBox(width: 8),
          Text(
            'Sort by:',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: _sortBy,
                onChanged: (value) {
                  if (value != null) {
                    setState(() {
                      _sortBy = value;
                      _applyFilters();
                    });
                  }
                },
                items: _sortOptions.entries.map((entry) =>
                  DropdownMenuItem(
                    value: entry.key,
                    child: Text(entry.value),
                  ),
                ).toList(),
              ),
            ),
          ),
          Text(
            '${_filteredPlayers.length} players',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.search_off_rounded,
            size: 64,
            color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.3),
          ),
          const SizedBox(height: 16),
          Text(
            'No players found',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Try adjusting your search or filters',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.5),
            ),
          ),
        ],
      ),
    );
  }
}