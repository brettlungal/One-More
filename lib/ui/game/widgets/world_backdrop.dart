import 'dart:math' as math;

import 'package:flutter/material.dart';

class WorldBackdropPainter extends CustomPainter {
  static const double _nearTerrainParallax = 0.33;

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
    final terrainPhase = switch (worldId) {
      'world_dusk' => 0.9,
      'world_arctic' => 1.8,
      'world_inferno' => 2.7,
      _ => 0.2,
    };
    _paintSkyFeature(canvas, size, horizon, palette.accent);
    _paintRidges(canvas, size, horizon, palette.far, 0.055, 0.16, terrainPhase);
    _paintRidges(
      canvas,
      size,
      horizon + size.height * 0.08,
      palette.near,
      _nearTerrainParallax,
      0.22,
      terrainPhase + 1.1,
    );
    _paintMovingLandmarks(canvas, size, horizon, palette.accent, terrainPhase);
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

  double _ridgeSurfaceY(
    double x,
    double scroll,
    Size size,
    double baseline,
    double amplitude,
    double phase,
  ) {
    final period = math.max(size.width * 0.85, 1.0);
    final angle = (x + scroll) * math.pi * 2 / period + phase;
    final wave =
        math.sin(angle) * 0.58 +
        math.sin(angle * 2.17 + phase * 0.83) * 0.26 +
        math.sin(angle * 3.1 - phase * 0.42) * 0.16;
    return baseline - amplitude * wave;
  }

  void _paintRidges(
    Canvas canvas,
    Size size,
    double baseline,
    Color color,
    double parallax,
    double amplitude,
    double phase,
  ) {
    final scroll = elapsed * speed * parallax;
    final ridgeAmplitude = size.height * amplitude;
    final path =
        Path()
          ..moveTo(0, size.height)
          ..lineTo(
            0,
            _ridgeSurfaceY(0, scroll, size, baseline, ridgeAmplitude, phase),
          );
    for (var x = 24.0; x < size.width; x += 24) {
      path.lineTo(
        x,
        _ridgeSurfaceY(x, scroll, size, baseline, ridgeAmplitude, phase),
      );
    }
    path
      ..lineTo(
        size.width,
        _ridgeSurfaceY(
          size.width,
          scroll,
          size,
          baseline,
          ridgeAmplitude,
          phase,
        ),
      )
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  void _paintMovingLandmarks(
    Canvas canvas,
    Size size,
    double horizon,
    Color accent,
    double terrainPhase,
  ) {
    const spacing = 180.0;
    final scroll = elapsed * speed * _nearTerrainParallax;
    final landmarkOffset = scroll % spacing;
    final landmarkStep = (scroll / spacing).floor();
    final terrainScroll = scroll;
    final terrainBaseline = horizon + size.height * 0.08;
    final terrainAmplitude = size.height * 0.22;
    final trackTop = horizon + size.height * 0.16;

    for (var index = -1; index < size.width / spacing + 2; index++) {
      final x = index * spacing - landmarkOffset;
      final worldIndex = landmarkStep + index;
      final variant = (worldIndex % 3 + 3) % 3;
      final ridgeY = _ridgeSurfaceY(
        x,
        terrainScroll,
        size,
        terrainBaseline,
        terrainAmplitude,
        terrainPhase + 1.1,
      );
      final baseY = math.min(ridgeY, trackTop).toDouble();

      if (worldId == 'world_arctic') {
        final width = 72.0 + variant * 12;
        final height = 58.0 + variant * 9;
        final peak =
            Path()
              ..moveTo(x, baseY)
              ..lineTo(x + width * 0.56, baseY - height)
              ..lineTo(x + width, baseY)
              ..close();
        canvas.drawPath(peak, Paint()..color = accent.withValues(alpha: 0.3));
        final snowline =
            Path()
              ..moveTo(x + width * 0.56, baseY - height)
              ..lineTo(x + width * 0.63, baseY - height * 0.35)
              ..lineTo(x + width * 0.5, baseY - height * 0.48);
        canvas.drawPath(
          snowline,
          Paint()
            ..color = accent.withValues(alpha: 0.34)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..strokeCap = StrokeCap.round,
        );
      } else if (worldId == 'world_dusk') {
        final paint = Paint()..color = accent.withValues(alpha: 0.3);
        final buildingHeight = 34.0 + variant * 14;
        canvas.drawRect(
          Rect.fromLTWH(x + 10, baseY - buildingHeight, 26, buildingHeight),
          paint,
        );
        canvas.drawRect(
          Rect.fromLTWH(
            x + 46,
            baseY - buildingHeight * 0.76,
            19,
            buildingHeight * 0.76,
          ),
          paint,
        );
        final windowPaint =
            Paint()..color = const Color(0xFFFFC857).withValues(alpha: 0.42);
        for (var row = 0; row < 2; row++) {
          canvas.drawRect(
            Rect.fromLTWH(x + 16, baseY - buildingHeight + 9 + row * 12, 4, 4),
            windowPaint,
          );
          canvas.drawRect(
            Rect.fromLTWH(x + 26, baseY - buildingHeight + 9 + row * 12, 4, 4),
            windowPaint,
          );
        }
      } else if (worldId == 'world_inferno') {
        final width = 92.0 + variant * 10;
        final peak =
            Path()
              ..moveTo(x, baseY)
              ..lineTo(x + width * 0.52, baseY - 70 - variant * 8)
              ..lineTo(x + width, baseY)
              ..close();
        canvas.drawPath(peak, Paint()..color = accent.withValues(alpha: 0.3));
        final fissure =
            Path()
              ..moveTo(x + width * 0.52, baseY - 70 - variant * 8)
              ..lineTo(x + width * 0.49, baseY - 28)
              ..lineTo(x + width * 0.57, baseY - 14);
        canvas.drawPath(
          fissure,
          Paint()
            ..color = const Color(0xFFFF6B36).withValues(alpha: 0.78)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3
            ..strokeCap = StrokeCap.round,
        );
        canvas.drawCircle(
          Offset(x + width * 0.52, baseY - 19),
          4,
          Paint()..color = const Color(0xFFFF6B36).withValues(alpha: 0.8),
        );
      } else {
        const centerXOffset = 34.0;
        final treeHeight = 67.0 + variant * 7;
        final treeTop = baseY - treeHeight;
        final treePaint = Paint()..color = accent.withValues(alpha: 0.34);
        for (var tier = 0; tier < 3; tier++) {
          final tierTop = treeTop + tier * 16;
          final tierBottom = tierTop + 29;
          final halfWidth = 12.0 + tier * 7 + variant * 2;
          final branches =
              Path()
                ..moveTo(x + centerXOffset - halfWidth, tierBottom)
                ..lineTo(x + centerXOffset, tierTop)
                ..lineTo(x + centerXOffset + halfWidth, tierBottom)
                ..close();
          canvas.drawPath(branches, treePaint);
        }
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x + centerXOffset - 3, baseY - 19, 6, 19),
            const Radius.circular(2),
          ),
          treePaint,
        );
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
