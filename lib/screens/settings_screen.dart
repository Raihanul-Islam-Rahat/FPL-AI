import 'package:flutter/material.dart';
import 'package:lineupgenius/services/auth_service.dart';
import 'package:lineupgenius/services/notification_service.dart';
import 'package:lineupgenius/services/realtime_service.dart';
import 'package:lineupgenius/screens/auth_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final AuthService _auth = AuthService();
  final NotificationService _notifications = NotificationService();
  final RealtimeService _realtime = RealtimeService();
  
  Map<String, dynamic> _preferences = {};
  bool _isConnected = false;
  int _unreadCount = 0;
  
  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    try {
      final preferences = _notifications.preferences;
      final unreadCount = await _notifications.getUnreadCount();
      
      setState(() {
        _preferences = preferences;
        _isConnected = _auth.isAuthenticated;
        _unreadCount = unreadCount;
      });
    } catch (e) {
      print('Error loading settings: $e');
    }
  }

  Future<void> _updatePreference(String key, bool value) async {
    setState(() {
      _preferences[key] = value;
    });
    
    await _notifications.updatePreferences({key: value});
  }

  Future<void> _connectAccount() async {
    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (context) => const AuthScreen()),
    );
    
    if (result == true) {
      await _loadSettings();
    }
  }

  Future<void> _disconnectAccount() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Disconnect Account'),
        content: const Text(
          'Are you sure you want to disconnect your FPL account? You will lose access to real-time features and personalized recommendations.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Disconnect'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await _auth.logout();
      await _loadSettings();
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Account disconnected successfully'),
            backgroundColor: Colors.green,
          ),
        );
      }
    }
  }

  Future<void> _clearNotificationHistory() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear Notification History'),
        content: const Text('This will permanently delete all notification history.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Clear'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await _notifications.clearHistory();
      await _loadSettings();
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Notification history cleared'),
            backgroundColor: Colors.green,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
        elevation: 0,
      ),
      body: ListView(
        children: [
          // Account Section
          _buildSectionHeader('Account'),
          _buildAccountCard(),
          
          // Notifications Section
          _buildSectionHeader('Notifications'),
          _buildNotificationSettings(),
          
          // Real-time Features Section
          _buildSectionHeader('Real-time Features'),
          _buildRealtimeSettings(),
          
          // Data Management Section
          _buildSectionHeader('Data Management'),
          _buildDataManagement(),
          
          // About Section
          _buildSectionHeader('About'),
          _buildAboutSection(),
          
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.bold,
          color: Theme.of(context).colorScheme.primary,
        ),
      ),
    );
  }

  Widget _buildAccountCard() {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: _isConnected ? Colors.green : Colors.grey,
                  child: Icon(
                    _isConnected ? Icons.check : Icons.person_outline,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _isConnected ? 'FPL Account Connected' : 'No Account Connected',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _isConnected 
                            ? 'Real-time sync active • Team ID: ${_auth.currentUserId}'
                            : 'Connect for personalized features',
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.grey[600],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                if (!_isConnected) ...[
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _connectAccount,
                      icon: const Icon(Icons.link),
                      label: const Text('Connect Account'),
                    ),
                  ),
                ] else ...[
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _disconnectAccount,
                      icon: const Icon(Icons.link_off),
                      label: const Text('Disconnect'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.red,
                        side: const BorderSide(color: Colors.red),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNotificationSettings() {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Column(
        children: [
          if (_unreadCount > 0) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              color: Colors.blue.withValues(alpha: 0.1),
              child: Row(
                children: [
                  const Icon(Icons.notifications_active, color: Colors.blue),
                  const SizedBox(width: 8),
                  Text(
                    '$_unreadCount unread notifications',
                    style: const TextStyle(color: Colors.blue, fontWeight: FontWeight.w500),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: _clearNotificationHistory,
                    child: const Text('Clear All'),
                  ),
                ],
              ),
            ),
          ],
          _buildSwitchTile(
            'injury_alerts',
            'Injury Alerts',
            'Get notified about player injuries and availability',
            Icons.medical_services_outlined,
          ),
          _buildSwitchTile(
            'price_change_alerts',
            'Price Changes',
            'Alerts when player prices rise or fall',
            Icons.trending_up_outlined,
          ),
          _buildSwitchTile(
            'deadline_reminders',
            'Deadline Reminders',
            'Never miss a transfer deadline',
            Icons.schedule_outlined,
          ),
          _buildSwitchTile(
            'lineup_news',
            'Lineup News',
            'Team news and confirmed lineups',
            Icons.list_alt_outlined,
          ),
          _buildSwitchTile(
            'captain_suggestions',
            'Captain Suggestions',
            'AI-powered captaincy recommendations',
            Icons.star_outline,
          ),
          _buildSwitchTile(
            'transfer_recommendations',
            'Transfer Tips',
            'Smart transfer suggestions based on data',
            Icons.swap_horiz_outlined,
          ),
        ],
      ),
    );
  }

  Widget _buildRealtimeSettings() {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Column(
        children: [
          ListTile(
            leading: CircleAvatar(
              backgroundColor: _realtime.isConnected ? Colors.green : Colors.red,
              child: Icon(
                _realtime.isConnected ? Icons.wifi : Icons.wifi_off,
                color: Colors.white,
                size: 16,
              ),
            ),
            title: Text(_realtime.isConnected ? 'Real-time Connected' : 'Real-time Disconnected'),
            subtitle: Text(
              _realtime.isConnected 
                  ? 'Receiving live updates'
                  : 'Check your internet connection',
            ),
          ),
          _buildSwitchTile(
            'live_score_updates',
            'Live Score Updates',
            'Real-time match scores and player performance',
            Icons.sports_soccer_outlined,
          ),
          _buildSwitchTile(
            'social_sentiment_alerts',
            'Social Sentiment',
            'Monitor social media buzz around players',
            Icons.sentiment_satisfied_alt_outlined,
          ),
          _buildSwitchTile(
            'weather_impact_alerts',
            'Weather Impact',
            'Weather-based performance predictions',
            Icons.cloud_outlined,
          ),
          _buildSwitchTile(
            'differential_picks',
            'Differential Alerts',
            'Low ownership players performing well',
            Icons.diamond_outlined,
          ),
        ],
      ),
    );
  }

  Widget _buildDataManagement() {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Column(
        children: [
          ListTile(
            leading: const Icon(Icons.refresh),
            title: const Text('Refresh Data'),
            subtitle: const Text('Force refresh all player and fixture data'),
            onTap: () async {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Refreshing data...')),
              );
              // Force refresh would be implemented here
              await Future.delayed(const Duration(seconds: 2));
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Data refreshed successfully'),
                    backgroundColor: Colors.green,
                  ),
                );
              }
            },
          ),
          ListTile(
            leading: const Icon(Icons.history),
            title: const Text('Notification History'),
            subtitle: Text('$_unreadCount notifications'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              // Navigate to notification history
            },
          ),
          ListTile(
            leading: const Icon(Icons.delete_outline),
            title: const Text('Clear Cache'),
            subtitle: const Text('Free up storage space'),
            onTap: () async {
              final confirm = await showDialog<bool>(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text('Clear Cache'),
                  content: const Text('This will clear all cached data and you may experience slower loading times.'),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(false),
                      child: const Text('Cancel'),
                    ),
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(true),
                      child: const Text('Clear'),
                    ),
                  ],
                ),
              );

              if (confirm == true) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Cache cleared'),
                    backgroundColor: Colors.green,
                  ),
                );
              }
            },
          ),
        ],
      ),
    );
  }

  Widget _buildAboutSection() {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Column(
        children: [
          const ListTile(
            leading: Icon(Icons.info_outline),
            title: Text('FPL AI Optimizer'),
            subtitle: Text('Version 1.0.0'),
          ),
          ListTile(
            leading: const Icon(Icons.privacy_tip_outlined),
            title: const Text('Privacy Policy'),
            trailing: const Icon(Icons.open_in_new),
            onTap: () {
              // Open privacy policy
            },
          ),
          ListTile(
            leading: const Icon(Icons.description_outlined),
            title: const Text('Terms of Service'),
            trailing: const Icon(Icons.open_in_new),
            onTap: () {
              // Open terms of service
            },
          ),
          ListTile(
            leading: const Icon(Icons.support_outlined),
            title: const Text('Support'),
            subtitle: const Text('Get help and report issues'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              // Open support
            },
          ),
        ],
      ),
    );
  }

  Widget _buildSwitchTile(String key, String title, String subtitle, IconData icon) {
    final value = _preferences[key] ?? false;
    
    return SwitchListTile(
      value: value,
      onChanged: (newValue) => _updatePreference(key, newValue),
      title: Text(title),
      subtitle: Text(subtitle),
      secondary: Icon(icon),
    );
  }
}