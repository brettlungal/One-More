import 'game_config.dart';

class ObstacleSpacing {
  double? _lastEnd;

  bool canSpawn({
    required double scrollDistance,
    required double spawnX,
    required double requiredGap,
  }) {
    final lastEnd = _lastEnd;
    return lastEnd == null || scrollDistance + spawnX - lastEnd >= requiredGap;
  }

  void recordSpawn({
    required double scrollDistance,
    required double spawnX,
    required double width,
  }) {
    _lastEnd = scrollDistance + spawnX + width;
  }

  void reset() {
    _lastEnd = null;
  }

  static double actionGap({
    required double speed,
    required double maximumJumpVelocity,
    required double gravity,
    required double maximumRecovery,
    required double jumpAnticipation,
    required double slideDuration,
    required double playerSize,
    bool recovery = false,
  }) {
    final jumpTime =
        2 * maximumJumpVelocity / gravity + maximumRecovery + jumpAnticipation;
    final actionTime = jumpTime > slideDuration ? jumpTime : slideDuration;
    final gap = speed * (actionTime + 0.12) + playerSize;
    return recovery ? gap * GameConfig.recoveryGapMultiplier : gap;
  }
}
