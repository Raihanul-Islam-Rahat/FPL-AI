import 'dart:async';
import 'dart:convert';
import 'package:web_socket_channel/web_socket_channel.dart';
import 'package:web_socket_channel/io.dart';
import 'package:connectivity_plus/connectivity_plus.dart';

class RealtimeService {
  static final RealtimeService _instance = RealtimeService._internal();
  factory RealtimeService() => _instance;
  RealtimeService._internal();

  WebSocketChannel? _channel;
  Timer? _heartbeatTimer;
  Timer? _reconnectTimer;
  final Connectivity _connectivity = Connectivity();
  
  // Stream controllers for different data types
  final StreamController<Map<String, dynamic>> _liveScoresController = 
      StreamController<Map<String, dynamic>>.broadcast();
  final StreamController<Map<String, dynamic>> _playerUpdatesController = 
      StreamController<Map<String, dynamic>>.broadcast();
  final StreamController<Map<String, dynamic>> _injuryNewsController = 
      StreamController<Map<String, dynamic>>.broadcast();
  final StreamController<Map<String, dynamic>> _transferDeadlineController = 
      StreamController<Map<String, dynamic>>.broadcast();

  // Public streams
  Stream<Map<String, dynamic>> get liveScoresStream => _liveScoresController.stream;
  Stream<Map<String, dynamic>> get playerUpdatesStream => _playerUpdatesController.stream;
  Stream<Map<String, dynamic>> get injuryNewsStream => _injuryNewsController.stream;
  Stream<Map<String, dynamic>> get transferDeadlineStream => _transferDeadlineController.stream;

  bool _isConnected = false;
  bool _shouldReconnect = true;
  int _reconnectAttempts = 0;
  static const int _maxReconnectAttempts = 5;
  static const Duration _heartbeatInterval = Duration(seconds: 30);
  static const Duration _reconnectDelay = Duration(seconds: 5);

  /// Initialize real-time connection
  Future<void> initialize() async {
    await _checkConnectivity();
    _startConnectivityMonitoring();
    await _connect();
  }

  Future<void> _connect() async {
    if (_isConnected) return;

    try {
      // In production, this would be your WebSocket server endpoint
      // For demo purposes, we'll simulate with a mock WebSocket
      _channel = IOWebSocketChannel.connect(
        Uri.parse('wss://fpl-ai-optimizer.herokuapp.com/ws'),
        headers: {
          'Authorization': 'Bearer your-auth-token',
          'Client-Version': '1.0.0',
        },
      );

      _isConnected = true;
      _reconnectAttempts = 0;
      
      _startHeartbeat();
      _listenToMessages();
      
      print('WebSocket connected successfully');
    } catch (e) {
      print('WebSocket connection failed: $e');
      _scheduleReconnect();
    }
  }

  void _listenToMessages() {
    _channel?.stream.listen(
      (dynamic message) {
        try {
          final data = jsonDecode(message as String);
          _handleMessage(data);
        } catch (e) {
          print('Error parsing WebSocket message: $e');
        }
      },
      onError: (error) {
        print('WebSocket error: $error');
        _handleConnectionError();
      },
      onDone: () {
        print('WebSocket connection closed');
        _handleConnectionClosed();
      },
    );
  }

  void _handleMessage(Map<String, dynamic> data) {
    final type = data['type'] as String?;
    final payload = data['payload'] as Map<String, dynamic>?;

    if (payload == null) return;

    switch (type) {
      case 'live_scores':
        _liveScoresController.add({
          'gameweek': payload['gameweek'],
          'fixtures': payload['fixtures'],
          'player_points': payload['player_points'],
          'timestamp': DateTime.now().toIso8601String(),
        });
        break;

      case 'player_update':
        _playerUpdatesController.add({
          'player_id': payload['player_id'],
          'status': payload['status'], // 'available', 'injured', 'suspended'
          'price_change': payload['price_change'],
          'news': payload['news'],
          'timestamp': DateTime.now().toIso8601String(),
        });
        break;

      case 'injury_news':
        _injuryNewsController.add({
          'player_id': payload['player_id'],
          'severity': payload['severity'], // 'minor', 'major', 'doubtful'
          'expected_return': payload['expected_return'],
          'news_text': payload['news_text'],
          'confidence': payload['confidence'],
          'timestamp': DateTime.now().toIso8601String(),
        });
        break;

      case 'transfer_deadline':
        _transferDeadlineController.add({
          'gameweek': payload['gameweek'],
          'deadline': payload['deadline'],
          'minutes_remaining': payload['minutes_remaining'],
          'urgent': payload['minutes_remaining'] < 60,
          'timestamp': DateTime.now().toIso8601String(),
        });
        break;

      case 'heartbeat':
        // Server heartbeat response
        break;

      default:
        print('Unknown message type: $type');
    }
  }

  void _startHeartbeat() {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = Timer.periodic(_heartbeatInterval, (timer) {
      if (_isConnected) {
        _sendMessage({
          'type': 'heartbeat',
          'timestamp': DateTime.now().toIso8601String(),
        });
      }
    });
  }

  void _sendMessage(Map<String, dynamic> message) {
    if (_isConnected && _channel != null) {
      try {
        _channel!.sink.add(jsonEncode(message));
      } catch (e) {
        print('Error sending WebSocket message: $e');
        _handleConnectionError();
      }
    }
  }

  void _handleConnectionError() {
    _isConnected = false;
    _heartbeatTimer?.cancel();
    _scheduleReconnect();
  }

  void _handleConnectionClosed() {
    _isConnected = false;
    _heartbeatTimer?.cancel();
    
    if (_shouldReconnect) {
      _scheduleReconnect();
    }
  }

  void _scheduleReconnect() {
    if (_reconnectAttempts >= _maxReconnectAttempts) {
      print('Max reconnection attempts reached');
      return;
    }

    _reconnectAttempts++;
    final delay = _reconnectDelay * _reconnectAttempts;
    
    print('Scheduling reconnect in ${delay.inSeconds} seconds (attempt $_reconnectAttempts)');
    
    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(delay, () async {
      if (_shouldReconnect && !_isConnected) {
        await _connect();
      }
    });
  }

  Future<void> _checkConnectivity() async {
    final connectivityResult = await _connectivity.checkConnectivity();
    if (connectivityResult == ConnectivityResult.none) {
      print('No internet connection');
      _handleConnectionError();
    }
  }

  void _startConnectivityMonitoring() {
    _connectivity.onConnectivityChanged.listen((List<ConnectivityResult> results) {
      final result = results.isNotEmpty ? results.first : ConnectivityResult.none;
      
      if (result == ConnectivityResult.none) {
        print('Internet connection lost');
        _handleConnectionError();
      } else if (!_isConnected && _shouldReconnect) {
        print('Internet connection restored, reconnecting...');
        _connect();
      }
    });
  }

  /// Subscribe to specific player updates
  void subscribeToPlayer(int playerId) {
    _sendMessage({
      'type': 'subscribe_player',
      'player_id': playerId,
      'timestamp': DateTime.now().toIso8601String(),
    });
  }

  /// Unsubscribe from player updates
  void unsubscribeFromPlayer(int playerId) {
    _sendMessage({
      'type': 'unsubscribe_player',
      'player_id': playerId,
      'timestamp': DateTime.now().toIso8601String(),
    });
  }

  /// Subscribe to live gameweek updates
  void subscribeToGameweek(int gameweek) {
    _sendMessage({
      'type': 'subscribe_gameweek',
      'gameweek': gameweek,
      'timestamp': DateTime.now().toIso8601String(),
    });
  }

  /// Send user preferences for personalized alerts
  void updateAlertPreferences(Map<String, dynamic> preferences) {
    _sendMessage({
      'type': 'update_preferences',
      'preferences': preferences,
      'timestamp': DateTime.now().toIso8601String(),
    });
  }

  /// Get connection status
  bool get isConnected => _isConnected;

  /// Disconnect and cleanup
  Future<void> disconnect() async {
    _shouldReconnect = false;
    _heartbeatTimer?.cancel();
    _reconnectTimer?.cancel();
    
    if (_isConnected) {
      await _channel?.sink.close();
      _isConnected = false;
    }
  }

  /// Dispose all resources
  void dispose() {
    disconnect();
    _liveScoresController.close();
    _playerUpdatesController.close();
    _injuryNewsController.close();
    _transferDeadlineController.close();
  }
}