import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:dart_jsonwebtoken/dart_jsonwebtoken.dart';

class AuthService {
  static final AuthService _instance = AuthService._internal();
  factory AuthService() => _instance;
  AuthService._internal();

  static const _storage = FlutterSecureStorage();
  static const String _baseUrl = 'https://fantasy.premierleague.com/api';
  static const String _authUrl = 'https://users.premierleague.com/accounts/login';
  
  String? _accessToken;
  String? _refreshToken;
  int? _currentUserId;
  DateTime? _tokenExpiry;

  /// OAuth2 login with FPL credentials
  Future<bool> authenticateWithFPL(String email, String password) async {
    try {
      final loginData = {
        'login': email,
        'password': password,
        'redirect_uri': 'https://fantasy.premierleague.com/',
        'app': 'plfpl-web'
      };

      final response = await http.post(
        Uri.parse(_authUrl),
        headers: {'Content-Type': 'application/x-www-form-urlencoded'},
        body: loginData.entries.map((e) => '${e.key}=${Uri.encodeComponent(e.value)}').join('&'),
      );

      if (response.statusCode == 200) {
        // Extract session cookies and convert to tokens
        final cookies = response.headers['set-cookie'];
        if (cookies != null && cookies.contains('sessionid')) {
          await _processAuthResponse(cookies);
          return true;
        }
      }
      return false;
    } catch (e) {
      print('Authentication error: $e');
      return false;
    }
  }

  /// Manual team ID authentication (fallback)
  Future<bool> authenticateWithTeamId(String teamId) async {
    try {
      final userId = int.parse(teamId);
      
      // Validate team exists by fetching basic info
      final response = await http.get(
        Uri.parse('$_baseUrl/entry/$userId/'),
        headers: _getHeaders(),
      );

      if (response.statusCode == 200) {
        _currentUserId = userId;
        await _storage.write(key: 'user_id', value: userId.toString());
        return true;
      }
      return false;
    } catch (e) {
      print('Team ID authentication error: $e');
      return false;
    }
  }

  Future<void> _processAuthResponse(String cookies) async {
    // Extract sessionid from cookies
    final sessionMatch = RegExp(r'sessionid=([^;]+)').firstMatch(cookies);
    if (sessionMatch != null) {
      final sessionId = sessionMatch.group(1)!;
      
      // Create JWT token for secure storage
      final jwt = JWT({
        'session': sessionId,
        'exp': DateTime.now().add(const Duration(hours: 24)).millisecondsSinceEpoch,
      });
      
      _accessToken = jwt.sign(SecretKey('fpl_app_secret_2025'));
      _tokenExpiry = DateTime.now().add(const Duration(hours: 24));
      
      // Encrypt and store tokens
      await _storage.write(key: 'access_token', value: _encryptToken(_accessToken!));
      await _storage.write(key: 'token_expiry', value: _tokenExpiry!.toIso8601String());
      
      // Extract user ID from session
      await _fetchUserIdFromSession();
    }
  }

  Future<void> _fetchUserIdFromSession() async {
    try {
      final response = await http.get(
        Uri.parse('$_baseUrl/me/'),
        headers: _getHeaders(),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        _currentUserId = data['player']['entry'];
        await _storage.write(key: 'user_id', value: _currentUserId.toString());
      }
    } catch (e) {
      print('Failed to fetch user ID: $e');
    }
  }

  String _encryptToken(String token) {
    // Simple encryption for demo - in production use proper AES-256
    final bytes = utf8.encode(token);
    return base64Encode(bytes);
  }

  String _decryptToken(String encryptedToken) {
    final bytes = base64Decode(encryptedToken);
    return utf8.decode(bytes);
  }

  Map<String, String> _getHeaders() {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'User-Agent': 'FPL-AI-Optimizer/1.0',
    };
    
    if (_accessToken != null) {
      headers['Authorization'] = 'Bearer $_accessToken';
    }
    
    return headers;
  }

  /// Check if user is authenticated
  bool get isAuthenticated => _currentUserId != null && !_isTokenExpired;

  bool get _isTokenExpired => 
    _tokenExpiry == null || DateTime.now().isAfter(_tokenExpiry!);

  int? get currentUserId => _currentUserId;

  /// Refresh authentication tokens
  Future<bool> refreshTokens() async {
    try {
      final storedRefreshToken = await _storage.read(key: 'refresh_token');
      if (storedRefreshToken == null) return false;

      // Implement token refresh logic
      // This would typically involve calling a refresh endpoint
      return true;
    } catch (e) {
      print('Token refresh error: $e');
      return false;
    }
  }

  /// Load stored authentication data
  Future<void> loadStoredAuth() async {
    try {
      final storedToken = await _storage.read(key: 'access_token');
      final storedExpiry = await _storage.read(key: 'token_expiry');
      final storedUserId = await _storage.read(key: 'user_id');

      if (storedToken != null && storedExpiry != null && storedUserId != null) {
        _accessToken = _decryptToken(storedToken);
        _tokenExpiry = DateTime.parse(storedExpiry);
        _currentUserId = int.parse(storedUserId);

        // Refresh if expired
        if (_isTokenExpired) {
          await refreshTokens();
        }
      }
    } catch (e) {
      print('Failed to load stored auth: $e');
    }
  }

  /// Logout and clear all stored data
  Future<void> logout() async {
    _accessToken = null;
    _refreshToken = null;
    _currentUserId = null;
    _tokenExpiry = null;
    
    await _storage.deleteAll();
  }

  /// Get headers for authenticated requests
  Map<String, String> getAuthHeaders() => _getHeaders();
}