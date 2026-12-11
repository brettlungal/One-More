import 'dart:math';

import 'run_difficulty.dart';

enum ObstacleAction { jump, slide }

class ObstaclePatterns {
  ObstaclePatterns(this._random);

  final Random _random;
  final List<ObstacleAction> _pending = [];
  bool _introducedSlide = false;

  ObstacleAction next(RunDifficulty difficulty) {
    if (!difficulty.slidesUnlocked) return ObstacleAction.jump;
    if (!_introducedSlide) {
      _introducedSlide = true;
      return ObstacleAction.slide;
    }
    if (_pending.isEmpty) {
      final patterns = <List<ObstacleAction>>[
        [ObstacleAction.jump, ObstacleAction.jump, ObstacleAction.slide],
        [ObstacleAction.jump, ObstacleAction.slide, ObstacleAction.jump],
        if (difficulty.patternProgress >= 0.25)
          [ObstacleAction.slide, ObstacleAction.jump, ObstacleAction.slide],
        if (difficulty.patternProgress >= 0.5)
          [
            ObstacleAction.jump,
            ObstacleAction.slide,
            ObstacleAction.slide,
            ObstacleAction.jump,
          ],
        if (difficulty.patternProgress >= 0.75)
          [
            ObstacleAction.slide,
            ObstacleAction.jump,
            ObstacleAction.slide,
            ObstacleAction.jump,
          ],
      ];
      _pending.addAll(patterns[_random.nextInt(patterns.length)]);
    }
    return _pending.removeAt(0);
  }
}
