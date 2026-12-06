import 'dart:async';

import 'package:flutter/material.dart';
import 'package:one_more/services/ads_service.dart';
import 'package:one_more/ui/home/home.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  unawaited(AdsService.instance.initialize());
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ONE MORE',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFFF5C67),
          brightness: Brightness.dark,
        ),
        scaffoldBackgroundColor: const Color(0xFF0A0F1D),
        useMaterial3: true,
      ),
      home: const Home(),
    );
  }
}
