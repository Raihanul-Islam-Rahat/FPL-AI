import 'package:flutter/material.dart';
import 'package:lineupgenius/screens/dashboard_screen.dart';
import 'package:lineupgenius/screens/players_screen.dart';
import 'package:lineupgenius/screens/enhanced_optimizer_screen.dart';
import 'package:lineupgenius/screens/transfers_screen.dart';
import 'package:lineupgenius/screens/community_screen.dart';
import 'package:lineupgenius/screens/analysis_screen.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _currentIndex = 0;

  final List<Widget> _screens = [
    const DashboardScreen(),
    const PlayersScreen(),
    const EnhancedOptimizerScreen(),
    const TransfersScreen(),
    const CommunityScreen(),
    const AnalysisScreen(),
  ];

  final List<BottomNavigationBarItem> _navItems = [
    const BottomNavigationBarItem(
      icon: Icon(Icons.dashboard_rounded),
      label: 'Dashboard',
    ),
    const BottomNavigationBarItem(
      icon: Icon(Icons.sports_soccer_rounded),
      label: 'Players',
    ),
    const BottomNavigationBarItem(
      icon: Icon(Icons.auto_awesome_rounded),
      label: 'Optimizer',
    ),
    const BottomNavigationBarItem(
      icon: Icon(Icons.swap_horiz_rounded),
      label: 'Transfers',
    ),
    const BottomNavigationBarItem(
      icon: Icon(Icons.people_rounded),
      label: 'Community',
    ),
    const BottomNavigationBarItem(
      icon: Icon(Icons.analytics_rounded),
      label: 'Analysis',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: _screens,
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.1),
              blurRadius: 10,
              offset: const Offset(0, -2),
            ),
          ],
        ),
        child: BottomNavigationBar(
          currentIndex: _currentIndex,
          onTap: (index) => setState(() => _currentIndex = index),
          type: BottomNavigationBarType.fixed,
          items: _navItems,
          selectedItemColor: Theme.of(context).colorScheme.primary,
          unselectedItemColor: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
          backgroundColor: Theme.of(context).colorScheme.surface,
          elevation: 0,
          selectedFontSize: 12,
          unselectedFontSize: 11,
        ),
      ),
    );
  }
}