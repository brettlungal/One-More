import 'dart:math' as math;

import 'game_config.dart';

class RunDifficulty {
  const RunDifficulty({required this.elapsed});

  final double elapsed;

  double get progress {
    return (elapsed / 120).clamp(0.0, 1.0).toDouble();
  }

  double get speedProgress =>
      (elapsed / GameConfig.endlessSpeedRampDuration)
          .clamp(0.0, 1.0)
          .toDouble();

  static const _startingSpeed = 230.0;
  static const _speedIncrease = 190.0;
  double get speed => _startingSpeed + _speedIncrease * speedProgress;

  double speedAfterDistance(double distance) {
    if (!distance.isFinite || distance < 0) {
      throw ArgumentError.value(
        distance,
        'distance',
        'Must be finite and non-negative.',
      );
    }
    final acceleration = _speedIncrease / GameConfig.endlessSpeedRampDuration;
    return math.min(
      _startingSpeed + _speedIncrease,
      math.sqrt(speed * speed + 2 * acceleration * distance),
    );
  }

  double get spawnInterval => 1.45 - 0.55 * progress;

  double get bonusCoinChance => 0.08 + 0.32 * progress;

  double get jumpRecovery => 0.08 + 0.28 * progress;

  bool get slidesUnlocked => elapsed >= 18;

  double get patternProgress =>
      ((elapsed - 18) / 162).clamp(0.0, 1.0).toDouble();

  int get level => 1 + (progress * 4).floor();
}
