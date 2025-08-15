import 'package:flutter/material.dart';
import 'package:lineupgenius/theme.dart';
import 'package:lineupgenius/screens/home_page.dart';
import 'package:lineupgenius/services/fpl_data_service.dart';

void main() async {
  // Ensure Flutter binding is initialized
  WidgetsFlutterBinding.ensureInitialized();
  
  // Initialize FPL Data Service with all real-time integrations
  try {
    await FPLDataService().initialize();
    print('✅ FPL AI Optimizer initialized with real-time data integration');
  } catch (e) {
    print('❌ Failed to initialize real-time services: $e');
    // App will continue with fallback mock data
  }
  
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'FPL AI Optimizer',
      debugShowCheckedModeBanner: false,
      theme: lightTheme,
      darkTheme: darkTheme,
      themeMode: ThemeMode.system,
      home: const HomePage(),
    );
  }
}
