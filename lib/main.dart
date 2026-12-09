import 'dart:async';

import 'package:flutter/material.dart';
import 'package:one_more/services/ads_service.dart';
import 'package:one_more/ui/core/ui/track_style.dart';
import 'package:one_more/ui/home/home.dart';
import 'package:one_more/ui/splash/launch_splash.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  unawaited(AdsService.instance.initialize());
  runApp(const MyApp(showLaunchSplash: true));
}

class MyApp extends StatelessWidget {
  const MyApp({super.key, this.showLaunchSplash = false});

  final bool showLaunchSplash;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ONE MORE',
      debugShowCheckedModeBanner: false,
      theme: TrackStyle.theme,
      home:
          showLaunchSplash
              ? const StartupExperience(child: Home())
              : const Home(),
    );
  }
}
