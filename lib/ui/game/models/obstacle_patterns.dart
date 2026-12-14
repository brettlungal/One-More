import 'dart:math';

import 'game_config.dart';
import 'run_difficulty.dart';

enum ObstacleAction { jump, slide }

class ObstaclePatterns {
  ObstaclePatterns(this._random);

  final Random _random;
  final List<ObstacleAction> _pending = [];
  bool _introducedSlide = false;
  int _actionsSinceRecovery = 0;
  ObstacleAction? _lastAction;
  int _sameActionCount = 0;
  int? _lastPattern;

  static const _patterns = <(double, List<ObstacleAction>)>[
    (0, [ObstacleAction.jump, ObstacleAction.jump, ObstacleAction.slide]),
    (0, [ObstacleAction.jump, ObstacleAction.slide, ObstacleAction.jump]),
    (0, [ObstacleAction.slide, ObstacleAction.jump, ObstacleAction.slide]),
    (0, [ObstacleAction.slide, ObstacleAction.jump, ObstacleAction.jump]),
    (0.25, [ObstacleAction.jump, ObstacleAction.slide, ObstacleAction.slide]),
    (0.25, [ObstacleAction.slide, ObstacleAction.slide, ObstacleAction.jump]),
    (
      0.5,
      [
        ObstacleAction.jump,
        ObstacleAction.slide,
        ObstacleAction.slide,
        ObstacleAction.jump,
      ],
    ),
    (
      0.5,
      [
        ObstacleAction.slide,
        ObstacleAction.jump,
        ObstacleAction.slide,
        ObstacleAction.jump,
      ],
    ),
    (
      0.75,
      [
        ObstacleAction.jump,
        ObstacleAction.jump,
        ObstacleAction.slide,
        ObstacleAction.slide,
      ],
    ),
    (
      0.75,
      [
        ObstacleAction.slide,
        ObstacleAction.slide,
        ObstacleAction.jump,
        ObstacleAction.jump,
      ],
    ),
  ];

  bool get recoveryDue =>
      _actionsSinceRecovery >= GameConfig.actionsPerRecovery;

  ObstacleAction next(RunDifficulty difficulty) {
    _actionsSinceRecovery = recoveryDue ? 1 : _actionsSinceRecovery + 1;
    if (!difficulty.slidesUnlocked) return _record(ObstacleAction.jump);
    if (!_introducedSlide) {
      _introducedSlide = true;
      return _record(ObstacleAction.slide);
    }
    if (_pending.isEmpty) {
      final progress = difficulty.patternProgress;
      var eligibleCount = 0;
      for (var index = 0; index < _patterns.length; index++) {
        if (_eligible(index, progress)) eligibleCount++;
      }
      if (eligibleCount == 0) {
        throw StateError('No obstacle pattern can follow the current sequence');
      }
      var selected = _random.nextInt(eligibleCount);
      for (var index = 0; index < _patterns.length; index++) {
        if (!_eligible(index, progress)) continue;
        if (selected-- == 0) {
          _lastPattern = index;
          _pending.addAll(_patterns[index].$2);
          break;
        }
      }
    }
    return _record(_pending.removeAt(0));
  }

  bool _eligible(int index, double progress) {
    final (minimumProgress, actions) = _patterns[index];
    if (progress < minimumProgress || index == _lastPattern) return false;
    return actions.first != _lastAction ||
        (_sameActionCount < 2 && actions[1] != _lastAction);
  }

  ObstacleAction _record(ObstacleAction action) {
    _sameActionCount = action == _lastAction ? _sameActionCount + 1 : 1;
    _lastAction = action;
    return action;
  }
}
