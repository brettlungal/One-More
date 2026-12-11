import 'dart:math' as math;

enum PickupType { coin, bonusCoin, shield, groundSlam, mushroom }

class Pickup {
  Pickup({required this.x, required this.y, required this.type});

  double x;
  final double y;
  final PickupType type;
  bool collected = false;

  static double coinHeight({
    required double obstacleHeight,
    required double arc,
    required bool risky,
  }) {
    final height = math.max(105.0, obstacleHeight + 48) + arc * 24;
    return risky ? math.min(190.0, height + 55) : height;
  }
}
