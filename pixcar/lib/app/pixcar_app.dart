import 'package:flutter/material.dart';

import '../core/services/service_locator.dart';
import '../ui/dashboard_page.dart';

class PixcarApp extends StatefulWidget {
  const PixcarApp({super.key});

  @override
  State<PixcarApp> createState() => _PixcarAppState();
}

class _PixcarAppState extends State<PixcarApp> {
  @override
  void dispose() {
    ServiceLocator.instance.disposeAll();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF0F766E),
      brightness: Brightness.light,
    );

    return MaterialApp(
      title: 'pixcar',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: colorScheme,
        scaffoldBackgroundColor: const Color(0xFFF8FAFC),
        cardTheme: CardThemeData(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: Colors.grey.shade200),
          ),
          color: Colors.white,
        ),
      ),
      home: const DashboardPage(),
    );
  }
}
