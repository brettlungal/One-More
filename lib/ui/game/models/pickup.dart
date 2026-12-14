import 'dart:math' as math;

import 'game_config.dart';

enum PickupType { coin, bonusCoin, shield, groundSlam, mushroom }

class Pickup {
  Pickup({required this.x, required this.y, required this.type});

  double x;
  final double y;
  final PickupType type;
  bool collected = false;

  static PickupType? powerupForObstacle({
    required int obstacleNumber,
    required bool shieldActive,
  }) {
    if (obstacleNumber % 7 == 0) return PickupType.mushroom;
    if (obstacleNumber % 6 == 0) return PickupType.groundSlam;
    if (!shieldActive && obstacleNumber % GameConfig.shieldSpawnInterval == 0) {
      return PickupType.shield;
    }
    return null;
  }

  static List<Pickup> recoveryTrail({
    required double obstacleEnd,
    required double floorY,
    required bool includeBonus,
  }) => [
    for (var index = 0; index < 3; index++)
      Pickup(
        x: obstacleEnd + 64 + index * 40,
        y: floorY - 18,
        type: PickupType.coin,
      ),
    if (includeBonus)
      Pickup(x: obstacleEnd + 104, y: floorY - 130, type: PickupType.bonusCoin),
  ];

  static double coinHeight({
    required double obstacleHeight,
    required double arc,
    required bool risky,
  }) {
    final height = math.max(105.0, obstacleHeight + 48) + arc * 24;
    return risky ? math.min(190.0, height + 55) : height;
  }
}
