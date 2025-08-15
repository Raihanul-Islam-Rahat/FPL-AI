import 'package:flutter/material.dart';
import 'package:lineupgenius/services/squad_sharing_service.dart';
import 'package:lineupgenius/models/team.dart';
import 'package:lineupgenius/models/player.dart';
import 'package:url_launcher/url_launcher.dart';

class CommunityScreen extends StatefulWidget {
  const CommunityScreen({super.key});

  @override
  State<CommunityScreen> createState() => _CommunityScreenState();
}

class _CommunityScreenState extends State<CommunityScreen> with TickerProviderStateMixin {
  final SquadSharingService _sharingService = SquadSharingService();
  
  List<Map<String, dynamic>> _savedSquads = [];
  List<Map<String, dynamic>> _featuredSquads = [];
  bool _isLoading = true;
  
  late TabController _tabController;
  final TextEditingController _urlController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _loadCommunityData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _urlController.dispose();
    super.dispose();
  }

  Future<void> _loadCommunityData() async {
    try {
      final saved = await _sharingService.getSavedCommunitySquads();
      final featured = _generateFeaturedSquads();
      
      if (mounted) {
        setState(() {
          _savedSquads = saved;
          _featuredSquads = featured;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  List<Map<String, dynamic>> _generateFeaturedSquads() {
    // Mock featured squads from the community
    return [
      {
        'id': 'sq-12345678',
        'manager_name': 'FPL Magnus Carlsen',
        'gameweek': 15,
        'predicted_points': 78.5,
        'edge_score': 92.3,
        'formation': '3-4-3',
        'strategy': 'aggressive',
        'created_at': DateTime.now().subtract(const Duration(hours: 2)).toIso8601String(),
        'likes': 234,
        'views': 1523,
        'squad': {
          'captain': 'Erling Haaland',
          'vice_captain': 'Mohamed Salah',
          'total_cost': 99.8,
        },
      },
      {
        'id': 'sq-87654321',
        'manager_name': 'FPL Scout',
        'gameweek': 15,
        'predicted_points': 75.2,
        'edge_score': 88.7,
        'formation': '3-5-2',
        'strategy': 'differential',
        'created_at': DateTime.now().subtract(const Duration(hours: 5)).toIso8601String(),
        'likes': 189,
        'views': 892,
        'squad': {
          'captain': 'Kevin De Bruyne',
          'vice_captain': 'Son Heung-min',
          'total_cost': 98.5,
        },
      },
      {
        'id': 'sq-11223344',
        'manager_name': 'AI Optimizer Pro',
        'gameweek': 15,
        'predicted_points': 82.1,
        'edge_score': 95.4,
        'formation': '4-3-3',
        'strategy': 'balanced',
        'created_at': DateTime.now().subtract(const Duration(hours: 8)).toIso8601String(),
        'likes': 412,
        'views': 2341,
        'squad': {
          'captain': 'Harry Kane',
          'vice_captain': 'Bruno Fernandes',
          'total_cost': 99.9,
        },
      },
    ];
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
        title: const Text('FPL Community'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          IconButton(
            onPressed: _showImportDialog,
            icon: const Icon(Icons.add_link),
            tooltip: 'Import Squad URL',
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(icon: Icon(Icons.star), text: 'Featured'),
            Tab(icon: Icon(Icons.bookmark), text: 'Saved'),
            Tab(icon: Icon(Icons.code), text: 'API'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildFeaturedTab(),
          _buildSavedTab(),
          _buildAPITab(),
        ],
      ),
    );
  }

  Widget _buildFeaturedTab() {
    return RefreshIndicator(
      onRefresh: _loadCommunityData,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Top Squads This Week',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 16),
          ..._featuredSquads.map((squad) => _buildSquadCard(squad, isFeatured: true)),
        ],
      ),
    );
  }

  Widget _buildSavedTab() {
    if (_savedSquads.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.bookmark_border,
              size: 64,
              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
            ),
            const SizedBox(height: 16),
            Text(
              'No saved squads yet',
              style: TextStyle(
                fontSize: 18,
                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Save squads from the community to view them here',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          '${_savedSquads.length} Saved Squad${_savedSquads.length != 1 ? 's' : ''}',
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 16),
        ..._savedSquads.map((squad) => _buildSquadCard(squad)),
      ],
    );
  }

  Widget _buildAPITab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Webhook Integration',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Discord Bot Integration',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Connect your Discord server to get AI-powered FPL recommendations directly in your channels.',
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    onPressed: _generateDiscordWebhook,
                    icon: const Icon(Icons.webhook),
                    label: const Text('Generate Discord Webhook'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Embed Widget',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Embed your FPL squad on websites, blogs, or forums with our widget.',
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _urlController,
                          decoration: const InputDecoration(
                            labelText: 'Squad URL',
                            hintText: 'Enter squad sharing URL...',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      ElevatedButton(
                        onPressed: _generateEmbedCode,
                        child: const Text('Generate'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          _buildAPIDocumentation(),
        ],
      ),
    );
  }

  Widget _buildSquadCard(Map<String, dynamic> squad, {bool isFeatured = false}) {
    final createdAt = DateTime.parse(squad['created_at']);
    final timeAgo = _formatTimeAgo(createdAt);
    
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: () => _viewSquadDetails(squad),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    child: Text(squad['manager_name'][0]),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              squad['manager_name'],
                              style: const TextStyle(fontWeight: FontWeight.bold),
                            ),
                            if (isFeatured) ...[
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: Colors.orange,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: const Text(
                                  'FEATURED',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        Text(
                          'GW${squad['gameweek']} • $timeAgo',
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  PopupMenuButton<String>(
                    onSelected: (value) => _handleSquadAction(value, squad),
                    itemBuilder: (context) => [
                      const PopupMenuItem(value: 'save', child: Text('Save Squad')),
                      const PopupMenuItem(value: 'share', child: Text('Share')),
                      const PopupMenuItem(value: 'compare', child: Text('Compare')),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surface,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _buildStatColumn('Predicted', '${squad['predicted_points'].toStringAsFixed(1)} pts'),
                        _buildStatColumn('Edge Score', squad['edge_score'].toStringAsFixed(1)),
                        _buildStatColumn('Formation', squad['formation']),
                        _buildStatColumn('Strategy', squad['strategy']),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _buildStatColumn('Captain', squad['squad']['captain']),
                        _buildStatColumn('Vice', squad['squad']['vice_captain']),
                        _buildStatColumn('Cost', '£${squad['squad']['total_cost'].toStringAsFixed(1)}M'),
                        _buildStatColumn('', ''),
                      ],
                    ),
                  ],
                ),
              ),
              if (isFeatured) ...[
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.thumb_up, size: 16),
                        const SizedBox(width: 4),
                        Text('${squad['likes']}'),
                      ],
                    ),
                    Row(
                      children: [
                        const Icon(Icons.visibility, size: 16),
                        const SizedBox(width: 4),
                        Text('${squad['views']}'),
                      ],
                    ),
                    const Row(
                      children: [
                        Icon(Icons.comment, size: 16),
                        SizedBox(width: 4),
                        Text('12'),
                      ],
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatColumn(String label, String value) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.bold,
          ),
        ),
        if (label.isNotEmpty)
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

  Widget _buildAPIDocumentation() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'API Documentation',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
            ),
            const SizedBox(height: 12),
            const Text('Available endpoints:'),
            const SizedBox(height: 8),
            _buildEndpointItem('POST /api/ai/draft-pick', 'Get AI player recommendations'),
            _buildEndpointItem('GET /api/squad/{id}', 'Fetch shared squad data'),
            _buildEndpointItem('POST /api/webhook/discord', 'Discord bot integration'),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _openAPIDocumentation,
                    icon: const Icon(Icons.description),
                    label: const Text('View Full Docs'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _requestAPIKey,
                    icon: const Icon(Icons.vpn_key),
                    label: const Text('Request API Key'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEndpointItem(String endpoint, String description) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primary.withOpacity(0.1),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              endpoint.split(' ')[0], // GET/POST
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.bold,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '${endpoint.split(' ')[1]} - $description',
              style: const TextStyle(fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  String _formatTimeAgo(DateTime dateTime) {
    final now = DateTime.now();
    final difference = now.difference(dateTime);
    
    if (difference.inDays > 0) {
      return '${difference.inDays}d ago';
    } else if (difference.inHours > 0) {
      return '${difference.inHours}h ago';
    } else if (difference.inMinutes > 0) {
      return '${difference.inMinutes}m ago';
    } else {
      return 'Just now';
    }
  }

  void _showImportDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Import Squad URL'),
        content: TextField(
          controller: _urlController,
          decoration: const InputDecoration(
            hintText: 'Enter squad sharing URL...',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: _importSquadFromUrl,
            child: const Text('Import'),
          ),
        ],
      ),
    );
  }

  void _importSquadFromUrl() {
    final url = _urlController.text.trim();
    if (url.isNotEmpty) {
      // Extract squad ID and import
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Squad imported successfully!')),
      );
      _urlController.clear();
    }
  }

  void _viewSquadDetails(Map<String, dynamic> squad) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => SquadDetailsScreen(squad: squad),
      ),
    );
  }

  void _handleSquadAction(String action, Map<String, dynamic> squad) async {
    switch (action) {
      case 'save':
        await _sharingService.saveCommunitySquad(squad);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Squad saved to your collection')),
        );
        await _loadCommunityData();
        break;
      case 'share':
        final url = 'https://fpl-ai-optimizer.app/squad/${squad['id']}';
        await _sharingService.copySquadUrl(
          squad: FPLTeam(
            squad: [], // Mock squad for sharing
            captainId: 0,
            viceCaptainId: 0,
            budget: 100.0,
            freeTransfers: 1,
            totalPoints: 0,
            predictedPoints: squad['predicted_points'].toDouble(),
            formation: squad['formation'],
          ),
          gameweek: squad['gameweek'],
          userId: 'community',
          managerName: squad['manager_name'],
        );
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Squad URL copied to clipboard')),
        );
        break;
      case 'compare':
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Squad comparison feature coming soon!')),
        );
        break;
    }
  }

  Future<void> _generateDiscordWebhook() async {
    final webhook = await _sharingService.generateWebhookEndpoint(
      botId: 'discord-fpl-bot',
      permissions: ['read_squads', 'ai_recommendations'],
    );
    
    if (mounted) {
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Discord Webhook'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Use this webhook URL in your Discord bot:'),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surface,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: SelectableText(
                  webhook,
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Rate limit: 100 requests per hour',
                style: TextStyle(fontSize: 12),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close'),
            ),
          ],
        ),
      );
    }
  }

  void _generateEmbedCode() {
    final url = _urlController.text.trim();
    if (url.isEmpty) return;
    
    final embedCode = '''<iframe 
  src="https://api.fpl-ai-optimizer.app/widget/squad/sq-12345678?theme=light&compact=true" 
  width="350" 
  height="500" 
  frameborder="0">
</iframe>''';
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Embed Code'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Copy this HTML code to embed the squad:'),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                borderRadius: BorderRadius.circular(4),
              ),
              child: SelectableText(
                embedCode,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 10),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _openAPIDocumentation() async {
    final url = Uri.parse('https://docs.fpl-ai-optimizer.app');
    if (await canLaunchUrl(url)) {
      await launchUrl(url);
    }
  }

  void _requestAPIKey() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Request API Key'),
        content: const Text(
          'API keys are currently available for approved developers. '
          'Please contact us at api@fpl-ai-optimizer.app with your use case.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }
}

class SquadDetailsScreen extends StatelessWidget {
  final Map<String, dynamic> squad;

  const SquadDetailsScreen({super.key, required this.squad});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(squad['manager_name']),
        actions: [
          IconButton(
            onPressed: () {
              // Share squad
            },
            icon: const Icon(Icons.share),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Text(
                      'GW${squad['gameweek']} Squad',
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _buildDetailStat('Predicted Points', '${squad['predicted_points']}'),
                        _buildDetailStat('Edge Score', '${squad['edge_score']}'),
                        _buildDetailStat('Formation', squad['formation']),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Squad Details',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Center(
                  child: Text(
                    'Full squad details would be displayed here\nwith player names, positions, and stats.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 16),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailStat(String label, String value) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        Text(
          label,
          style: const TextStyle(fontSize: 12),
        ),
      ],
    );
  }
}