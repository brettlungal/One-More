import 'dart:async';
import 'dart:math';
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/ui/track_style.dart';

class StartupExperience extends StatefulWidget {
  const StartupExperience({super.key, required this.child});

  final Widget child;

  @override
  State<StartupExperience> createState() => _StartupExperienceState();
}

class _StartupExperienceState extends State<StartupExperience>
    with SingleTickerProviderStateMixin {
  late final AnimationController _fadeController;
  late final Timer _splashTimer;
  bool _splashVisible = true;

  @override
  void initState() {
    super.initState();
    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 450),
    )..addStatusListener(_onFadeStatusChanged);
    _splashTimer = Timer(const Duration(milliseconds: 1250), () {
      if (mounted) _fadeController.forward();
    });
  }

  void _onFadeStatusChanged(AnimationStatus status) {
    if (status == AnimationStatus.completed && mounted) {
      setState(() => _splashVisible = false);
    }
  }

  @override
  void dispose() {
    _splashTimer.cancel();
    _fadeController
      ..removeStatusListener(_onFadeStatusChanged)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      AbsorbPointer(absorbing: _splashVisible, child: widget.child),
      if (_splashVisible)
        Positioned.fill(
          child: FadeTransition(
            opacity: Tween<double>(begin: 1, end: 0).animate(_fadeController),
            child: const LaunchCinematicSplash(),
          ),
        ),
    ],
  );
}

class LaunchCinematicSplash extends StatelessWidget {
  const LaunchCinematicSplash({super.key});

  @override
  Widget build(BuildContext context) {
    final padding = MediaQuery.paddingOf(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        systemNavigationBarColor: TrackStyle.ink,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
      child: Material(
        key: const ValueKey('launch-cinematic'),
        color: TrackStyle.ink,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final height = constraints.maxHeight;
            final bannerHeight = min(width * 500 / 1024, height * 0.3);
            return Stack(
              fit: StackFit.expand,
              children: [
                Positioned.fill(
                  child: ImageFiltered(
                    imageFilter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
                    child: Opacity(
                      opacity: 0.72,
                      child: Image.asset(
                        'assets/feature_graphic.png',
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                ),
                const Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Color(0xB20B1023),
                          Color(0x4010162A),
                          Color(0x4010162A),
                          Color(0xD90B1023),
                        ],
                        stops: [0, 0.34, 0.62, 1],
                      ),
                    ),
                  ),
                ),
                Positioned.fill(
                  child: CustomPaint(painter: _LaunchAtmospherePainter()),
                ),
                Positioned(
                  top: padding.top + 22,
                  left: 26,
                  right: 24,
                  child: Row(
                    children: [
                      Container(
                        width: 30,
                        height: 3,
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              TrackStyle.amber,
                              TrackStyle.coral,
                              Color(0xFFB55CFF),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 11),
                      Text(
                        'ARCADE RUNNER',
                        style: TrackStyle.label.copyWith(
                          color: TrackStyle.chalk.withValues(alpha: 0.78),
                          fontSize: 12,
                          letterSpacing: 2,
                        ),
                      ),
                    ],
                  ),
                ),
                Positioned(
                  top: height * 0.17,
                  left: 24,
                  right: 24,
                  child: Column(
                    children: [
                      Text(
                        'THE NEXT RUN',
                        textAlign: TextAlign.center,
                        style: TrackStyle.label.copyWith(
                          color: TrackStyle.chalk.withValues(alpha: 0.88),
                          fontSize: min(width * 0.075, 27),
                          letterSpacing: 3.4,
                          shadows: [
                            Shadow(
                              color: const Color(
                                0xFFB55CFF,
                              ).withValues(alpha: 0.48),
                              blurRadius: 22,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'IS YOURS TO TAKE',
                        style: TrackStyle.label.copyWith(
                          color: TrackStyle.chalk.withValues(alpha: 0.68),
                          fontSize: 11,
                          letterSpacing: 2.8,
                        ),
                      ),
                    ],
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  top: height * 0.42 - bannerHeight / 2,
                  height: bannerHeight,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFFB55CFF).withValues(alpha: 0.2),
                          blurRadius: 38,
                          spreadRadius: 4,
                        ),
                        BoxShadow(
                          color: TrackStyle.coral.withValues(alpha: 0.16),
                          blurRadius: 54,
                          spreadRadius: 12,
                        ),
                      ],
                    ),
                    child: Image.asset(
                      'assets/feature_graphic.png',
                      key: const ValueKey('launch-banner-art'),
                      fit: BoxFit.fitWidth,
                      semanticLabel: 'One More gameplay feature banner',
                    ),
                  ),
                ),
                Positioned(
                  left: 24,
                  right: 24,
                  bottom: padding.bottom + 34,
                  child: Column(
                    children: [
                      Text(
                        'RUN. JUMP. GO AGAIN.',
                        textAlign: TextAlign.center,
                        style: TrackStyle.label.copyWith(
                          color: TrackStyle.chalk.withValues(alpha: 0.9),
                          fontSize: 13,
                          letterSpacing: 2.6,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        width: 44,
                        height: 3,
                        decoration: BoxDecoration(
                          color: TrackStyle.amber.withValues(alpha: 0.9),
                          borderRadius: BorderRadius.circular(4),
                          boxShadow: [
                            BoxShadow(
                              color: TrackStyle.amber.withValues(alpha: 0.55),
                              blurRadius: 12,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _LaunchAtmospherePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..style = PaintingStyle.fill;
    for (var index = 0; index < 34; index++) {
      final x = (index * 73.0 + 29) % size.width;
      final y = (index * 127.0 + 41) % size.height;
      final radius = index % 7 == 0 ? 1.8 : 0.8;
      paint.color = (index % 3 == 0 ? TrackStyle.amber : TrackStyle.chalk)
          .withValues(alpha: index % 7 == 0 ? 0.34 : 0.16);
      canvas.drawCircle(Offset(x, y), radius, paint);
    }

    final streakPaint =
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 1.4
          ..color = const Color(0xFFFF8A45).withValues(alpha: 0.18);
    for (var index = 0; index < 5; index++) {
      final y = size.height * (0.25 + index * 0.13);
      final path =
          Path()
            ..moveTo(-20, y + 32)
            ..cubicTo(
              size.width * 0.28,
              y - 28,
              size.width * 0.63,
              y + 45,
              size.width + 20,
              y - 6,
            );
      canvas.drawPath(path, streakPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _LaunchAtmospherePainter oldDelegate) => false;
}
