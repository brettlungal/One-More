import 'dart:math' as math;
import 'dart:ui';

import 'game_config.dart';

enum ObstacleType { block, spike, pillar, overhead }

class Obstacle {
  Obstacle({
    required this.x,
    required this.y,
    this.type = ObstacleType.block,
    this.width = 24,
    this.height = 80,
    this.animationPhase = 0,
    this.scored = false,
    this.perfectlyJumped = false,
    this.hitPlayer = false,
  });

  double x;
  final double y;
  final ObstacleType type;
  final double width;
  final double height;
  final double animationPhase;
  bool scored;
  bool perfectlyJumped;
  bool hitPlayer;

  double heightAt(double elapsed) =>
      type == ObstacleType.spike
          ? height * (0.85 + 0.15 * math.sin(elapsed * 3 + animationPhase))
          : height;

  double clearanceAt(double elapsed) =>
      type == ObstacleType.overhead
          ? 30 + 3 * math.sin(elapsed * 2 + animationPhase)
          : 0;

  Rect boundsAt(double floorY, double elapsed) {
    final currentHeight = heightAt(elapsed);
    return Rect.fromLTWH(
      x,
      floorY - clearanceAt(elapsed) - currentHeight,
      width,
      currentHeight,
    );
  }

  Rect hitBoundsAt(double floorY, double elapsed) {
    final bounds = boundsAt(floorY, elapsed);
    final width = bounds.width * GameConfig.hazardHitboxScale;
    final height = bounds.height * GameConfig.hazardHitboxScale;
    return Rect.fromLTWH(
      bounds.center.dx - width / 2,
      bounds.bottom - height,
      width,
      height,
    );
  }
}
