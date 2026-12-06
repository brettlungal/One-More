import 'dart:math' as math;

import 'package:flutter/material.dart';

class WorldBackdropPainter extends CustomPainter {
  const WorldBackdropPainter({
    required this.worldId,
    required this.elapsed,
    required this.speed,
  });

  final String worldId;
  final double elapsed;
  final double speed;

  @override
  void paint(Canvas canvas, Size size) {
    final palette = switch (worldId) {
      'world_dusk' => (
        top: const Color(0xFF5C315D),
        bottom: const Color(0xFF171827),
        far: const Color(0xFF34243F),
        near: const Color(0xFF1E2435),
        accent: const Color(0xFFFFB36B),
      ),
      'world_arctic' => (
        top: const Color(0xFF225A72),
        bottom: const Color(0xFF0B1424),
        far: const Color(0xFF436D7C),
        near: const Color(0xFF1D3548),
        accent: const Color(0xFFB7F4FF),
      ),
      'world_inferno' => (
        top: const Color(0xFF552324),
        bottom: const Color(0xFF120F1A),
        far: const Color(0xFF4A2528),
        near: const Color(0xFF251A25),
        accent: const Color(0xFFFF8952),
      ),
      _ => (
        top: const Color(0xFF172743),
        bottom: const Color(0xFF090D18),
        far: const Color(0xFF1B2940),
        near: const Color(0xFF121D31),
        accent: const Color(0xFF9DCEFF),
      ),
    };

    final background =
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [palette.top, palette.bottom],
          ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, background);

    final horizon = size.height * 0.66;
    _paintSkyFeature(canvas, size, horizon, palette.accent);
    _paintRidges(canvas, size, horizon, palette.far, 0.055, 0.16);
    _paintRidges(
      canvas,
      size,
      horizon + size.height * 0.08,
      palette.near,
      0.12,
      0.25,
    );
    _paintMovingLandmarks(canvas, size, horizon, palette.accent);
    _paintSpeedTrack(canvas, size, horizon, palette.accent);
  }

  void _paintSkyFeature(
    Canvas canvas,
    Size size,
    double horizon,
    Color accent,
  ) {
    if (worldId == 'world_dusk') {
      final sun =
          Paint()..color = const Color(0xFFFFB36B).withValues(alpha: 0.85);
      canvas.drawCircle(
        Offset(size.width * 0.73, horizon - size.height * 0.22),
        29,
        sun,
      );
      for (var index = 0; index < 3; index++) {
        final y = horizon - size.height * (0.12 + index * 0.045);
        canvas.drawRect(
          Rect.fromLTWH(0, y, size.width, 2),
          Paint()..color = accent.withValues(alpha: 0.12),
        );
      }
      return;
    }
    if (worldId == 'world_arctic') {
      final snow = Paint()..color = accent.withValues(alpha: 0.64);
      for (var index = 0; index < 34; index++) {
        final x =
            (index * 97.0 + elapsed * (12 + index % 4) * 0.3) % size.width;
        final y = (index * 53.0) % (horizon - 10);
        canvas.drawCircle(Offset(x, y), index % 5 == 0 ? 1.8 : 1, snow);
      }
      return;
    }
    final stars = Paint()..color = accent.withValues(alpha: 0.7);
    for (var index = 0; index < 32; index++) {
      final x = (index * 83.0 + elapsed * (4 + index % 3)) % size.width;
      final y = (index * 47.0) % (horizon - 12);
      canvas.drawCircle(Offset(x, y), index % 7 == 0 ? 1.7 : 1, stars);
    }
    if (worldId == 'world_inferno') {
      final ember = Paint()..color = accent.withValues(alpha: 0.75);
      for (var index = 0; index < 13; index++) {
        final x =
            (index * 109.0 + elapsed * (18 + index % 5) * 0.6) % size.width;
        final y =
            (horizon - 5 - (elapsed * 24 + index * 31) % horizon)
                .clamp(0, horizon)
                .toDouble();
        canvas.drawCircle(Offset(x, y), index % 3 == 0 ? 2 : 1.2, ember);
      }
    } else {
      final moon =
          Paint()..color = const Color(0xFFE7EEFF).withValues(alpha: 0.9);
      canvas.drawCircle(
        Offset(size.width * 0.76, horizon - size.height * 0.23),
        17,
        moon,
      );
      canvas.drawCircle(
        Offset(size.width * 0.79, horizon - size.height * 0.25),
        16,
        Paint()..color = const Color(0xFF14223A),
      );
    }
  }

  void _paintRidges(
    Canvas canvas,
    Size size,
    double baseline,
    Color color,
    double parallax,
    double amplitude,
  ) {
    final path = Path()..moveTo(0, size.height);
    final cycle = size.width * 0.85;
    final shift = elapsed * speed * parallax % cycle;
    final points = (size.width / 60).ceil() + 4;
    for (var index = -2; index < points; index++) {
      final x = index * 60.0 - shift;
      final variation = math.sin(index * 2.17 + worldId.hashCode % 13);
      final peak = baseline - variation.abs() * size.height * amplitude;
      path.lineTo(x, peak);
      path.lineTo(x + 60, baseline + math.sin(index * 1.3) * 8);
    }
    path
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  void _paintMovingLandmarks(
    Canvas canvas,
    Size size,
    double horizon,
    Color accent,
  ) {
    final paint = Paint()..color = accent.withValues(alpha: 0.3);
    final cycle = 180.0;
    final shift = elapsed * speed * 0.33 % cycle;
    for (var index = -1; index < size.width / cycle + 2; index++) {
      final x = index * cycle - shift;
      if (worldId == 'world_arctic') {
        final path =
            Path()
              ..moveTo(x, horizon + 28)
              ..lineTo(x + 45, horizon - 42)
              ..lineTo(x + 90, horizon + 28)
              ..close();
        canvas.drawPath(path, paint);
      } else if (worldId == 'world_dusk') {
        final buildingHeight = 24.0 + (index.abs() % 3) * 16;
        canvas.drawRect(
          Rect.fromLTWH(x, horizon + 8, 24, buildingHeight),
          paint,
        );
        canvas.drawRect(
          Rect.fromLTWH(x + 37, horizon + 2, 19, buildingHeight + 10),
          paint,
        );
      } else if (worldId == 'world_inferno') {
        final path =
            Path()
              ..moveTo(x, horizon + 45)
              ..lineTo(x + 48, horizon - 23)
              ..lineTo(x + 92, horizon + 45)
              ..close();
        canvas.drawPath(path, paint);
        canvas.drawCircle(
          Offset(x + 48, horizon + 22),
          8,
          Paint()..color = const Color(0xFFFF6B36).withValues(alpha: 0.8),
        );
      } else {
        final treeTop = horizon - 16 - (index.abs() % 3) * 8;
        canvas.drawRect(Rect.fromLTWH(x + 30, treeTop, 7, 44), paint);
        final tree =
            Path()
              ..moveTo(x + 5, treeTop + 14)
              ..lineTo(x + 33, treeTop - 34)
              ..lineTo(x + 62, treeTop + 14)
              ..close();
        canvas.drawPath(tree, paint);
      }
    }
  }

  void _paintSpeedTrack(
    Canvas canvas,
    Size size,
    double horizon,
    Color accent,
  ) {
    final ground =
        Paint()..color = const Color(0xFF080B13).withValues(alpha: 0.75);
    canvas.drawRect(
      Rect.fromLTWH(0, horizon + size.height * 0.16, size.width, size.height),
      ground,
    );
    final dashPaint =
        Paint()
          ..color = accent.withValues(alpha: 0.36)
          ..strokeWidth = 2;
    final dashWidth = 34.0;
    final spacing = 86.0;
    final shift = elapsed * speed * 0.9 % spacing;
    for (var index = -1; index < size.width / spacing + 2; index++) {
      final x = index * spacing - shift;
      canvas.drawLine(
        Offset(x, horizon + size.height * 0.2),
        Offset(x + dashWidth, horizon + size.height * 0.2),
        dashPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant WorldBackdropPainter oldDelegate) =>
      worldId != oldDelegate.worldId ||
      elapsed != oldDelegate.elapsed ||
      speed != oldDelegate.speed;
}
