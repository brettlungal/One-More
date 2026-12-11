import 'dart:math';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:one_more/ui/game/models/obstacle.dart';
import 'package:one_more/ui/game/models/obstacle_patterns.dart';
import 'package:one_more/ui/game/models/obstacle_spacing.dart';
import 'package:one_more/ui/game/models/pickup.dart';
import 'package:one_more/ui/game/models/run_difficulty.dart';
import 'package:one_more/ui/home/progress_store.dart';

void main() {
  test('endless difficulty increases gradually and then caps', () {
    const opening = RunDifficulty(mode: RunMode.endless, elapsed: 0);
    const middle = RunDifficulty(mode: RunMode.endless, elapsed: 60);
    const capped = RunDifficulty(mode: RunMode.endless, elapsed: 120);
    const beyondCap = RunDifficulty(mode: RunMode.endless, elapsed: 240);

    expect(middle.speed, greaterThan(opening.speed));
    expect(middle.spawnInterval, lessThan(opening.spawnInterval));
    expect(middle.jumpRecovery, greaterThan(opening.jumpRecovery));
    expect(middle.level, greaterThan(opening.level));
    expect(capped.speed, greaterThan(middle.speed));
    expect(beyondCap.speed, capped.speed);
    expect(beyondCap.spawnInterval, capped.spawnInterval);
  });

  test('sprint starts tougher and reaches its cap within the timed run', () {
    const sprintStart = RunDifficulty(mode: RunMode.sprint, elapsed: 0);
    const endlessStart = RunDifficulty(mode: RunMode.endless, elapsed: 0);
    const sprintFinish = RunDifficulty(mode: RunMode.sprint, elapsed: 60);
    const beyondSprint = RunDifficulty(mode: RunMode.sprint, elapsed: 90);

    expect(sprintStart.speed, greaterThan(endlessStart.speed));
    expect(sprintStart.spawnInterval, lessThan(endlessStart.spawnInterval));
    expect(sprintFinish.speed, greaterThan(sprintStart.speed));
    expect(beyondSprint.speed, sprintFinish.speed);
    expect(
      sprintFinish.bonusCoinChance,
      greaterThan(sprintStart.bonusCoinChance),
    );
  });

  test('slides are introduced once before mixed patterns in both modes', () {
    for (final mode in RunMode.values) {
      final patterns = ObstaclePatterns(Random(9));
      final introduction = mode == RunMode.sprint ? 8.0 : 18.0;
      final before = RunDifficulty(mode: mode, elapsed: introduction - 0.1);
      final after = RunDifficulty(mode: mode, elapsed: introduction);
      for (var i = 0; i < 10; i++) {
        expect(patterns.next(before), ObstacleAction.jump);
      }
      expect(patterns.next(after), ObstacleAction.slide);
      final actions = List.generate(30, (_) => patterns.next(after));
      expect(actions, contains(ObstacleAction.jump));
      expect(actions, contains(ObstacleAction.slide));
    }
  });

  test('pattern complexity continues after the endless speed cap', () {
    const capped = RunDifficulty(mode: RunMode.endless, elapsed: 120);
    const later = RunDifficulty(mode: RunMode.endless, elapsed: 180);
    expect(capped.speed, later.speed);
    expect(later.patternProgress, greaterThan(capped.patternProgress));
    expect(later.patternProgress, 1);
  });

  test('overhead hazards hit a standing player but clear a sliding player', () {
    final obstacle = Obstacle(
      x: 100,
      y: 0,
      type: ObstacleType.overhead,
      width: 80,
      height: 240,
    );
    final bounds = obstacle.boundsAt(200, 0);
    expect(bounds.overlaps(const Rect.fromLTWH(110, 154, 46, 46)), isTrue);
    expect(bounds.overlaps(const Rect.fromLTWH(110, 180, 46, 20)), isFalse);
    expect(bounds.overlaps(const Rect.fromLTWH(110, 120, 46, 46)), isTrue);
    expect(bounds.overlaps(const Rect.fromLTWH(110, -34, 46, 46)), isTrue);
    final lowest = obstacle.boundsAt(200, -pi / 4);
    final highest = obstacle.boundsAt(200, pi / 4);
    expect(lowest.bottom, greaterThan(highest.bottom));
    expect(lowest.overlaps(const Rect.fromLTWH(110, 180, 46, 20)), isFalse);
    expect(highest.overlaps(const Rect.fromLTWH(110, 154, 46, 46)), isTrue);
  });

  test('pulsing spikes change their collision bounds within their maximum', () {
    final obstacle = Obstacle(
      x: 100,
      y: 0,
      type: ObstacleType.spike,
      height: 100,
    );
    final retracted = obstacle.boundsAt(200, -pi / 6);
    final extended = obstacle.boundsAt(200, pi / 6);
    expect(retracted.height, closeTo(70, 0.001));
    expect(extended.height, closeTo(100, 0.001));
    expect(extended.bottom, retracted.bottom);
    expect(extended.top, lessThan(retracted.top));
  });

  test('action gaps allow a full jump or slide plus reaction time', () {
    final gap = ObstacleSpacing.actionGap(
      speed: 420,
      maximumJumpVelocity: 780,
      gravity: 1620,
      maximumRecovery: 0.36,
      jumpAnticipation: 0.075,
      slideDuration: 1.05,
      playerSize: 46,
    );
    final seconds = (gap - 46) / 420;
    expect(seconds, greaterThan(1.05 + 0.12));
    expect(seconds, greaterThan(2 * 780 / 1620 + 0.36 + 0.075));
  });

  test('spacing is preserved after an obstacle leaves a narrow screen', () {
    final spacing = ObstacleSpacing();
    spacing.recordSpawn(scrollDistance: 0, spawnX: 414, width: 80);
    expect(
      spacing.canSpawn(scrollDistance: 520, spawnX: 414, requiredGap: 640),
      isFalse,
    );
    expect(
      spacing.canSpawn(scrollDistance: 720, spawnX: 414, requiredGap: 640),
      isTrue,
    );
    spacing.reset();
    expect(
      spacing.canSpawn(scrollDistance: 0, spawnX: 414, requiredGap: 640),
      isTrue,
    );
  });

  test('high bonus coins reward stronger jumps but remain reachable', () {
    final ordinary = Pickup.coinHeight(
      obstacleHeight: 112,
      arc: 1,
      risky: false,
    );
    final risky = Pickup.coinHeight(obstacleHeight: 112, arc: 1, risky: true);
    final shortJumpReach = 46 + 520 * 520 / (2 * 1620);
    final highJumpReach = 46 + 780 * 780 / (2 * 1620);
    expect(risky, greaterThan(ordinary));
    expect(risky - 10, greaterThan(shortJumpReach));
    expect(risky - 10, lessThan(highJumpReach));
  });
}
