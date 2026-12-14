class GameConfig {
  const GameConfig._();

  static const playerSize = 46.0;
  static const gravity = 1620.0;
  static const minimumSwipeDistance = 24.0;
  static const maximumSwipeDistance = 140.0;
  static const minimumJumpVelocity = 520.0;
  static const maximumJumpVelocity = 780.0;
  static const jumpAnticipationDuration = 0.075;
  static const inputBufferDuration = 0.14;
  static const landingSquashDuration = 0.18;
  static const slideDuration = 1.05;
  static const slideHeight = 20.0;
  static const slideMeltInDuration = 0.15;
  static const slideMeltOutDuration = 0.18;
  static const fastFallVelocity = 850.0;
  static const slamVelocity = 1100.0;
  static const slamSpeedMultiplier = 3.0;
  static const hazardHitboxScale = 0.88;
  static const recoveryGapMultiplier = 1.35;
  static const actionsPerRecovery = 3;
  static const shieldSpawnInterval = 13;
  static const endlessSpeedRampDuration = 75.0;
}
