import 'dart:async';

import 'package:flutter/material.dart';
import 'package:one_more/services/ads_service.dart';
import 'package:one_more/ui/core/ui/track_style.dart';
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
      theme: TrackStyle.theme,
      home: const Home(),
    );
  }
}
