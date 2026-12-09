class ObstacleSpacing {
  const ObstacleSpacing._();

  static double minimumSafeGap({
    required double speed,
    required double maximumJumpVelocity,
    required double gravity,
    required double maximumRecovery,
    required double playerSize,
  }) {
    final maximumAirTime = 2 * maximumJumpVelocity / gravity;
    return speed * (maximumAirTime + maximumRecovery) + playerSize;
  }
}
