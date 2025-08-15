import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:lineupgenius/models/team.dart';
import 'package:lineupgenius/models/player.dart';

/// Social sharing and interlinking service for FPL squads
/// Enables fantasyfootballmanager.app-style community features
class SquadSharingService {
  static final SquadSharingService _instance = SquadSharingService._internal();
  factory SquadSharingService() => _instance;
  SquadSharingService._internal();

  static const String _baseUrl = 'https://fpl-ai-optimizer.app';
  static const String _apiEndpoint = 'https://api.fpl-ai-optimizer.app';

  /// Generate shareable URL for squad (fantasyfootballmanager-style)
  Future<String> generateSquadShareUrl({
    required FPLTeam squad,
    required int gameweek,
    String? userId,
    String? managerName,
  }) async {
    try {
      // Generate unique squad ID
      final squadId = _generateSquadId(squad, gameweek);
      
      // Store squad data for later retrieval
      await _storeSquadData(squadId, squad, gameweek, userId, managerName);
      
      // Generate shareable URL
      final shareUrl = '$_baseUrl/${userId ?? 'guest'}/gw-$gameweek/$squadId';
      
      return shareUrl;
    } catch (e) {
      print('Error generating share URL: $e');
      return _generateFallbackUrl(squad, gameweek);
    }
  }

  String _generateSquadId(FPLTeam squad, int gameweek) {
    // Create deterministic hash from squad composition
    final playerIds = squad.squad.map((p) => p.id).toList()..sort();
    final composition = '$gameweek-${playerIds.join('-')}-${squad.captainId}-${squad.viceCaptainId}';
    
    // Simple hash (in production, use crypto package)
    final hash = composition.hashCode.abs().toString();
    return 'sq-${hash.substring(0, 8)}';
  }

  Future<void> _storeSquadData(
    String squadId, 
    FPLTeam squad, 
    int gameweek, 
    String? userId, 
    String? managerName,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    
    final squadData = {
      'id': squadId,
      'gameweek': gameweek,
      'user_id': userId,
      'manager_name': managerName ?? 'Anonymous Manager',
      'squad': squad.toJson(),
      'created_at': DateTime.now().toIso8601String(),
      'total_cost': squad.squad.fold(0.0, (sum, p) => sum + p.price),
      'predicted_points': squad.predictedPoints,
      'edge_score': squad.edgeScore,
      'formation': squad.formation,
      'strategy': squad.aiStrategy,
      'meta_tags': _generateMetaTags(squad, gameweek, managerName),
    };
    
    await prefs.setString('shared_squad_$squadId', jsonEncode(squadData));
  }

  Map<String, String> _generateMetaTags(FPLTeam squad, int gameweek, String? managerName) {
    final totalCost = squad.squad.fold(0.0, (sum, p) => sum + p.price);
    final captain = squad.squad.firstWhere(
      (p) => p.id == squad.captainId, 
      orElse: () => squad.squad.first,
    );
    
    return {
      'og:title': '${managerName ?? 'FPL Manager'} - GW$gameweek Squad',
      'og:description': 'AI-Optimized FPL Squad: ${squad.predictedPoints.toStringAsFixed(1)} predicted points, ${squad.formation} formation, Captain: ${captain.name}',
      'og:image': _generateSquadImageUrl(squad),
      'og:url': '$_baseUrl/squad/${_generateSquadId(squad, gameweek)}',
      'twitter:card': 'summary_large_image',
      'twitter:title': '${managerName ?? 'FPL Manager'} - GW$gameweek Squad',
      'twitter:description': 'Check out my AI-optimized FPL squad for GW$gameweek! Predicted: ${squad.predictedPoints.toStringAsFixed(1)} pts',
    };
  }

  String _generateSquadImageUrl(FPLTeam squad) {
    // In production, this would generate dynamic OG images
    final captain = squad.squad.firstWhere(
      (p) => p.id == squad.captainId, 
      orElse: () => squad.squad.first,
    );
    return '$_apiEndpoint/og-image/squad/${captain.id}/${squad.formation}';
  }

  String _generateFallbackUrl(FPLTeam squad, int gameweek) {
    // Fallback URL with basic squad info encoded
    final playerIds = squad.squad.map((p) => p.id).join(',');
    return '$_baseUrl/share?gw=$gameweek&players=$playerIds&captain=${squad.captainId}&vice=${squad.viceCaptainId}';
  }

  /// Share squad with multiple options
  Future<void> shareSquad({
    required FPLTeam squad,
    required int gameweek,
    String? userId,
    String? managerName,
    GlobalKey? widgetKey,
    ShareFormat format = ShareFormat.url,
  }) async {
    switch (format) {
      case ShareFormat.url:
        await _shareAsUrl(squad, gameweek, userId, managerName);
        break;
      case ShareFormat.image:
        if (widgetKey != null) {
          await _shareAsImage(squad, widgetKey);
        }
        break;
      case ShareFormat.text:
        await _shareAsText(squad, gameweek, managerName);
        break;
      case ShareFormat.widget:
        await _shareAsWidget(squad, gameweek, userId);
        break;
    }
  }

  Future<void> _shareAsUrl(FPLTeam squad, int gameweek, String? userId, String? managerName) async {
    final shareUrl = await generateSquadShareUrl(
      squad: squad,
      gameweek: gameweek,
      userId: userId,
      managerName: managerName,
    );
    
    final shareText = '''
🚀 Check out my AI-optimized FPL squad for GW$gameweek!

📊 Predicted Points: ${squad.predictedPoints.toStringAsFixed(1)}
⚡ AI Edge Score: ${squad.edgeScore?.toStringAsFixed(1) ?? 'N/A'}
📋 Formation: ${squad.formation}
💰 Total Cost: £${squad.squad.fold(0.0, (sum, p) => sum + p.price).toStringAsFixed(1)}M

$shareUrl

#FPL #FantasyPremierLeague #AI
''';

    await Share.share(shareText, subject: 'My FPL GW$gameweek Squad');
  }

  Future<void> _shareAsImage(FPLTeam squad, GlobalKey widgetKey) async {
    try {
      final RenderRepaintBoundary boundary = 
          widgetKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
      
      final image = await boundary.toImage(pixelRatio: 3.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      final uint8List = byteData!.buffer.asUint8List();
      
      final directory = await getTemporaryDirectory();
      final file = File('${directory.path}/fpl_squad_${DateTime.now().millisecondsSinceEpoch}.png');
      await file.writeAsBytes(uint8List);
      
      await Share.shareXFiles(
        [XFile(file.path)],
        text: 'My AI-optimized FPL squad! 🚀 #FPL',
      );
    } catch (e) {
      print('Error sharing as image: $e');
      // Fallback to text sharing
      await _shareAsText(squad, 1, null);
    }
  }

  Future<void> _shareAsText(FPLTeam squad, int gameweek, String? managerName) async {
    final captain = squad.squad.firstWhere(
      (p) => p.id == squad.captainId, 
      orElse: () => squad.squad.first,
    );
    
    final gkps = squad.squad.where((p) => p.isGoalkeeper).toList();
    final defs = squad.squad.where((p) => p.isDefender).toList();
    final mids = squad.squad.where((p) => p.isMidfielder).toList();
    final fwds = squad.squad.where((p) => p.isForward).toList();
    
    final shareText = '''
🏆 ${managerName ?? 'My'} FPL Squad - GW$gameweek

🥅 GKP: ${gkps.map((p) => p.name).join(', ')}
🛡️ DEF: ${defs.map((p) => p.name).join(', ')}
⚽ MID: ${mids.map((p) => p.name).join(', ')}
🎯 FWD: ${fwds.map((p) => p.name).join(', ')}

(C) ${captain.name}
📊 Predicted: ${squad.predictedPoints.toStringAsFixed(1)} pts
💰 Cost: £${squad.squad.fold(0.0, (sum, p) => sum + p.price).toStringAsFixed(1)}M

Powered by AI FPL Optimizer 🤖
''';

    await Share.share(shareText);
  }

  Future<void> _shareAsWidget(FPLTeam squad, int gameweek, String? userId) async {
    final widgetUrl = await _generateWidgetUrl(squad, gameweek, userId);
    
    final embedCode = '''
<iframe 
  src="$widgetUrl" 
  width="350" 
  height="500" 
  frameborder="0">
</iframe>
''';
    
    await Share.share(
      'Embed my FPL squad on your website:\n\n$embedCode',
      subject: 'FPL Squad Widget',
    );
  }

  Future<String> _generateWidgetUrl(FPLTeam squad, int gameweek, String? userId) async {
    final squadId = _generateSquadId(squad, gameweek);
    return '$_apiEndpoint/widget/squad/$squadId?theme=light&compact=true';
  }

  /// Generate webhook endpoint for third-party bots
  Future<String> generateWebhookEndpoint({
    required String botId,
    required List<String> permissions,
  }) async {
    final endpoint = '$_apiEndpoint/webhook/$botId';
    
    // Store bot configuration
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('bot_config_$botId', jsonEncode({
      'bot_id': botId,
      'permissions': permissions,
      'created_at': DateTime.now().toIso8601String(),
      'rate_limit': 100, // requests per hour
    }));
    
    return endpoint;
  }

  /// Copy squad URL to clipboard
  Future<void> copySquadUrl({
    required FPLTeam squad,
    required int gameweek,
    String? userId,
    String? managerName,
  }) async {
    final url = await generateSquadShareUrl(
      squad: squad,
      gameweek: gameweek,
      userId: userId,
      managerName: managerName,
    );
    
    await Clipboard.setData(ClipboardData(text: url));
  }

  /// Open squad in browser
  Future<void> openSquadInBrowser(String shareUrl) async {
    final uri = Uri.parse(shareUrl);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  /// Get shared squad data by ID
  Future<Map<String, dynamic>?> getSharedSquadData(String squadId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final data = prefs.getString('shared_squad_$squadId');
      
      if (data != null) {
        return jsonDecode(data);
      }
      
      // In production, this would fetch from API
      return null;
    } catch (e) {
      print('Error getting shared squad data: $e');
      return null;
    }
  }

  /// Save community squad
  Future<void> saveCommunitySquad(Map<String, dynamic> squadData) async {
    final prefs = await SharedPreferences.getInstance();
    final savedSquads = prefs.getStringList('saved_community_squads') ?? [];
    
    final squadId = squadData['id'];
    if (!savedSquads.contains(squadId)) {
      savedSquads.add(squadId);
      await prefs.setStringList('saved_community_squads', savedSquads);
      await prefs.setString('community_squad_$squadId', jsonEncode(squadData));
    }
  }

  /// Get saved community squads
  Future<List<Map<String, dynamic>>> getSavedCommunitySquads() async {
    final prefs = await SharedPreferences.getInstance();
    final squadIds = prefs.getStringList('saved_community_squads') ?? [];
    final squads = <Map<String, dynamic>>[];
    
    for (final squadId in squadIds) {
      final data = prefs.getString('community_squad_$squadId');
      if (data != null) {
        squads.add(jsonDecode(data));
      }
    }
    
    return squads;
  }

  /// Compare squads
  Map<String, dynamic> compareSquads(FPLTeam squad1, FPLTeam squad2) {
    return {
      'predicted_points_diff': squad2.predictedPoints - squad1.predictedPoints,
      'cost_diff': squad2.squad.fold(0.0, (sum, p) => sum + p.price) - 
                   squad1.squad.fold(0.0, (sum, p) => sum + p.price),
      'common_players': _getCommonPlayers(squad1, squad2),
      'unique_to_squad1': _getUniquePlayers(squad1, squad2),
      'unique_to_squad2': _getUniquePlayers(squad2, squad1),
      'captain_diff': {
        'squad1': squad1.squad.firstWhere((p) => p.id == squad1.captainId).name,
        'squad2': squad2.squad.firstWhere((p) => p.id == squad2.captainId).name,
      },
    };
  }

  List<Player> _getCommonPlayers(FPLTeam squad1, FPLTeam squad2) {
    final ids1 = squad1.squad.map((p) => p.id).toSet();
    return squad2.squad.where((p) => ids1.contains(p.id)).toList();
  }

  List<Player> _getUniquePlayers(FPLTeam squad1, FPLTeam squad2) {
    final ids2 = squad2.squad.map((p) => p.id).toSet();
    return squad1.squad.where((p) => !ids2.contains(p.id)).toList();
  }

  /// Generate squad statistics for sharing
  Map<String, dynamic> generateSquadStats(FPLTeam squad) {
    final totalCost = squad.squad.fold(0.0, (sum, p) => sum + p.price);
    final avgAge = 26.5; // Mock data - would calculate from player ages
    
    final positionCounts = <String, int>{};
    final teamCounts = <String, int>{};
    
    for (final player in squad.squad) {
      positionCounts[player.position] = (positionCounts[player.position] ?? 0) + 1;
      teamCounts[player.team] = (teamCounts[player.team] ?? 0) + 1;
    }
    
    return {
      'total_cost': totalCost,
      'predicted_points': squad.predictedPoints,
      'formation': squad.formation,
      'avg_age': avgAge,
      'position_distribution': positionCounts,
      'team_distribution': teamCounts,
      'risk_level': _calculateSquadRisk(squad),
      'differential_count': squad.squad.where((p) => p.selectedBy < 10).length,
      'template_count': squad.squad.where((p) => p.selectedBy > 50).length,
    };
  }

  String _calculateSquadRisk(FPLTeam squad) {
    final avgRisk = squad.squad.fold(0.0, (sum, p) => sum + p.injuryRisk) / squad.squad.length;
    
    if (avgRisk > 0.6) return 'High';
    if (avgRisk > 0.3) return 'Medium';
    return 'Low';
  }
}

enum ShareFormat {
  url,
  image,
  text,
  widget,
}