import 'dart:async';
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:lineupgenius/services/realtime_service.dart';

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final RealtimeService _realtime = RealtimeService();
  late SharedPreferences _prefs;
  
  final List<StreamSubscription> _subscriptions = [];
  final List<Map<String, dynamic>> _notificationQueue = [];
  
  // User preferences
  Map<String, dynamic> _preferences = {
    'injury_alerts': true,
    'price_change_alerts': true,
    'deadline_reminders': true,
    'lineup_news': true,
    'captain_suggestions': true,
    'transfer_recommendations': true,
    'live_score_updates': false,
    'social_sentiment_alerts': false,
    'weather_impact_alerts': true,
    'differential_picks': true,
  };

  bool _isInitialized = false;

  /// Initialize notification service
  Future<void> initialize() async {
    if (_isInitialized) return;

    _prefs = await SharedPreferences.getInstance();
    await _loadPreferences();
    _setupRealtimeListeners();
    
    _isInitialized = true;
    print('Notification service initialized');
  }

  Future<void> _loadPreferences() async {
    final stored = _prefs.getString('notification_preferences');
    if (stored != null) {
      try {
        _preferences = Map<String, dynamic>.from(jsonDecode(stored));
      } catch (e) {
        print('Error loading notification preferences: $e');
      }
    }
  }

  Future<void> _savePreferences() async {
    await _prefs.setString('notification_preferences', jsonEncode(_preferences));
  }

  void _setupRealtimeListeners() {
    // Listen to player updates
    _subscriptions.add(
      _realtime.playerUpdatesStream.listen(_handlePlayerUpdate)
    );

    // Listen to injury news
    _subscriptions.add(
      _realtime.injuryNewsStream.listen(_handleInjuryNews)
    );

    // Listen to transfer deadline alerts
    _subscriptions.add(
      _realtime.transferDeadlineStream.listen(_handleTransferDeadline)
    );

    // Listen to live scores (if enabled)
    _subscriptions.add(
      _realtime.liveScoresStream.listen(_handleLiveScores)
    );
  }

  void _handlePlayerUpdate(Map<String, dynamic> update) {
    if (!_preferences['price_change_alerts']) return;

    final playerId = update['player_id'];
    final status = update['status'];
    final priceChange = update['price_change'];
    final news = update['news'];

    if (priceChange != null && priceChange != 0.0) {
      _queueNotification({
        'type': 'price_change',
        'title': 'Price Change Alert',
        'message': _formatPriceChangeMessage(playerId, priceChange),
        'priority': 'medium',
        'data': {'player_id': playerId, 'price_change': priceChange},
      });
    }

    if (status != null && status != 'available') {
      _queueNotification({
        'type': 'availability',
        'title': 'Player Status Update',
        'message': _formatStatusMessage(playerId, status, news),
        'priority': status == 'injured' ? 'high' : 'medium',
        'data': {'player_id': playerId, 'status': status},
      });
    }
  }

  void _handleInjuryNews(Map<String, dynamic> injuryData) {
    if (!_preferences['injury_alerts']) return;

    final playerId = injuryData['player_id'];
    final severity = injuryData['severity'];
    final newsText = injuryData['news_text'];
    final confidence = injuryData['confidence'];

    final priority = severity == 'major' ? 'high' : 'medium';

    _queueNotification({
      'type': 'injury',
      'title': 'Injury Alert',
      'message': _formatInjuryMessage(playerId, severity, newsText),
      'priority': priority,
      'data': {
        'player_id': playerId,
        'severity': severity,
        'confidence': confidence,
      },
    });
  }

  void _handleTransferDeadline(Map<String, dynamic> deadlineData) {
    if (!_preferences['deadline_reminders']) return;

    final gameweek = deadlineData['gameweek'];
    final minutesRemaining = deadlineData['minutes_remaining'];
    final isUrgent = deadlineData['urgent'] ?? false;

    String title;
    String message;
    String priority;

    if (minutesRemaining <= 5) {
      title = '🚨 URGENT: Deadline in ${minutesRemaining}min!';
      message = 'GW$gameweek deadline is imminent. Make your final transfers now!';
      priority = 'critical';
    } else if (minutesRemaining <= 60) {
      title = '⏰ 1 Hour Until Deadline';
      message = 'GW$gameweek deadline in ${minutesRemaining} minutes. Time to finalize your team!';
      priority = 'high';
    } else if (minutesRemaining <= 360) { // 6 hours
      title = '📅 Deadline Reminder';
      message = 'GW$gameweek deadline in ${(minutesRemaining / 60).round()} hours. Plan your transfers!';
      priority = 'medium';
    } else {
      return; // Don't notify for deadlines > 6 hours away
    }

    _queueNotification({
      'type': 'deadline',
      'title': title,
      'message': message,
      'priority': priority,
      'data': {
        'gameweek': gameweek,
        'minutes_remaining': minutesRemaining,
      },
    });
  }

  void _handleLiveScores(Map<String, dynamic> scoreData) {
    if (!_preferences['live_score_updates']) return;

    final gameweek = scoreData['gameweek'];
    final playerPoints = scoreData['player_points'] as Map<String, dynamic>?;

    if (playerPoints != null) {
      // Notify about captain/vice-captain performance
      _checkCaptainPerformance(playerPoints);
      
      // Notify about differential picks performing well
      _checkDifferentialPerformance(playerPoints);
    }
  }

  void _checkCaptainPerformance(Map<String, dynamic> playerPoints) {
    // This would typically check user's captain against live points
    // For demo, we'll create a sample notification
    if (_preferences['captain_suggestions']) {
      // Mock captain performance alert
      _queueNotification({
        'type': 'captain_performance',
        'title': '⭐ Captain Update',
        'message': 'Your captain Haaland has scored! Currently on 12 points.',
        'priority': 'low',
        'data': {'player_id': 123, 'points': 12, 'is_captain': true},
      });
    }
  }

  void _checkDifferentialPerformance(Map<String, dynamic> playerPoints) {
    if (!_preferences['differential_picks']) return;

    // Mock differential pick notification
    _queueNotification({
      'type': 'differential',
      'title': '💎 Differential Alert',
      'message': 'Your differential pick Mitoma (3.2% owned) just scored!',
      'priority': 'medium',
      'data': {'player_id': 456, 'ownership': 3.2, 'points': 6},
    });
  }

  void _queueNotification(Map<String, dynamic> notification) {
    notification['timestamp'] = DateTime.now().toIso8601String();
    notification['id'] = DateTime.now().millisecondsSinceEpoch.toString();
    
    _notificationQueue.add(notification);
    
    // Process notification immediately
    _processNotification(notification);
    
    // Store for notification history
    _storeNotificationHistory(notification);
  }

  void _processNotification(Map<String, dynamic> notification) {
    final priority = notification['priority'] as String;
    final title = notification['title'] as String;
    final message = notification['message'] as String;

    // In a real app, this would trigger system notifications
    print('🔔 ${_getPriorityEmoji(priority)} $title: $message');

    // Simulate different notification behaviors based on priority
    switch (priority) {
      case 'critical':
        _showCriticalAlert(notification);
        break;
      case 'high':
        _showHighPriorityNotification(notification);
        break;
      case 'medium':
        _showStandardNotification(notification);
        break;
      case 'low':
        _showLowPriorityNotification(notification);
        break;
    }
  }

  void _showCriticalAlert(Map<String, dynamic> notification) {
    // Would show as full-screen alert or modal
    print('🚨 CRITICAL ALERT: ${notification['message']}');
  }

  void _showHighPriorityNotification(Map<String, dynamic> notification) {
    // Would show as push notification with sound
    print('📢 HIGH PRIORITY: ${notification['message']}');
  }

  void _showStandardNotification(Map<String, dynamic> notification) {
    // Standard push notification
    print('📱 NOTIFICATION: ${notification['message']}');
  }

  void _showLowPriorityNotification(Map<String, dynamic> notification) {
    // Silent notification or in-app badge
    print('💭 INFO: ${notification['message']}');
  }

  String _getPriorityEmoji(String priority) {
    switch (priority) {
      case 'critical': return '🚨';
      case 'high': return '🔴';
      case 'medium': return '🟡';
      case 'low': return '🟢';
      default: return '🔔';
    }
  }

  String _formatPriceChangeMessage(int playerId, double change) {
    final direction = change > 0 ? 'risen' : 'fallen';
    final changeText = change > 0 ? '+${change.abs()}' : '-${change.abs()}';
    return 'Player $playerId price has $direction by £${changeText}m';
  }

  String _formatStatusMessage(int playerId, String status, String? news) {
    final statusText = status == 'injured' ? 'injured' : 
                     status == 'suspended' ? 'suspended' : 
                     'unavailable';
    return 'Player $playerId is now $statusText${news != null ? ': $news' : ''}';
  }

  String _formatInjuryMessage(int playerId, String severity, String? newsText) {
    final severityText = severity == 'major' ? 'serious' : 
                        severity == 'minor' ? 'minor' : 
                        'potential';
    return 'Player $playerId has a $severityText injury${newsText != null ? ': $newsText' : ''}';
  }

  Future<void> _storeNotificationHistory(Map<String, dynamic> notification) async {
    final history = await getNotificationHistory();
    history.insert(0, notification);
    
    // Keep only last 100 notifications
    if (history.length > 100) {
      history.removeRange(100, history.length);
    }
    
    await _prefs.setString('notification_history', jsonEncode(history));
  }

  /// Get notification history
  Future<List<Map<String, dynamic>>> getNotificationHistory() async {
    final stored = _prefs.getString('notification_history');
    if (stored != null) {
      try {
        final List<dynamic> decoded = jsonDecode(stored);
        return decoded.cast<Map<String, dynamic>>();
      } catch (e) {
        print('Error loading notification history: $e');
      }
    }
    return [];
  }

  /// Update notification preferences
  Future<void> updatePreferences(Map<String, dynamic> newPreferences) async {
    _preferences = {..._preferences, ...newPreferences};
    await _savePreferences();
    
    // Send preferences to realtime service for server-side filtering
    _realtime.updateAlertPreferences(_preferences);
  }

  /// Get current preferences
  Map<String, dynamic> get preferences => Map<String, dynamic>.from(_preferences);

  /// Send custom alert
  void sendCustomAlert(String title, String message, [String priority = 'medium']) {
    _queueNotification({
      'type': 'custom',
      'title': title,
      'message': message,
      'priority': priority,
      'data': {},
    });
  }

  /// Clear notification history
  Future<void> clearHistory() async {
    await _prefs.remove('notification_history');
  }

  /// Get unread notification count
  Future<int> getUnreadCount() async {
    // This would typically track read/unread status
    // For demo, return a random count
    return _notificationQueue.length;
  }

  /// Dispose and cleanup
  void dispose() {
    for (final subscription in _subscriptions) {
      subscription.cancel();
    }
    _subscriptions.clear();
    _notificationQueue.clear();
    _isInitialized = false;
  }
}