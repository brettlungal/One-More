import 'dart:math';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:one_more/ui/game/models/game_config.dart';
import 'package:one_more/ui/game/models/obstacle.dart';
import 'package:one_more/ui/game/models/obstacle_patterns.dart';
import 'package:one_more/ui/game/models/obstacle_spacing.dart';
import 'package:one_more/ui/game/models/pickup.dart';
import 'package:one_more/ui/game/models/run_difficulty.dart';

void main() {
  test('endless difficulty increases gradually and then caps', () {
    const opening = RunDifficulty(elapsed: 0);
    const middle = RunDifficulty(elapsed: 60);
    const capped = RunDifficulty(elapsed: 75);
    const pacingCapped = RunDifficulty(elapsed: 120);
    const beyondCap = RunDifficulty(elapsed: 240);

    expect(middle.speed, greaterThan(opening.speed));
    expect(middle.spawnInterval, lessThan(opening.spawnInterval));
    expect(middle.jumpRecovery, greaterThan(opening.jumpRecovery));
    expect(middle.level, greaterThan(opening.level));
    expect(capped.speed, greaterThan(middle.speed));
    expect(opening.speed, 230);
    expect(capped.speed, 420);
    expect(beyondCap.speed, capped.speed);
    expect(beyondCap.spawnInterval, pacingCapped.spawnInterval);
    expect(capped.speedProgress, 1);
    expect(capped.progress, closeTo(75 / 120, 0.0001));
  });

  test('endless speed is around 56 percent at 1184 meters', () {
    var elapsed = 0.0;
    var distance = 0.0;
    const dt = 1 / 60;
    while (distance < 1184) {
      elapsed += dt;
      final difficulty = RunDifficulty(elapsed: elapsed);
      distance += difficulty.speed * dt / 10;
    }
    final difficulty = RunDifficulty(elapsed: elapsed);
    expect(difficulty.speedProgress, inInclusiveRange(0.55, 0.57));
  });

  test('arrival speed leaves enough action time as endless speed rises', () {
    const dt = 0.002;
    for (final elapsed in [0.0, 30.0, 74.0, 75.0, 120.0]) {
      for (final width in [320.0, 390.0, 800.0, 1440.0]) {
        final difficulty = RunDifficulty(elapsed: elapsed);
        final distance = max(
          0.0,
          width + 24 - (width * 0.24 + GameConfig.playerSize),
        );
        final arrivalSpeed = difficulty.speedAfterDistance(distance);
        var travelled = 0.0;
        var simulatedElapsed = elapsed;
        var actualSpeed = difficulty.speed;
        while (travelled < distance) {
          simulatedElapsed += dt;
          actualSpeed = RunDifficulty(elapsed: simulatedElapsed).speed;
          travelled += actualSpeed * dt;
        }
        expect(arrivalSpeed + 0.01, greaterThanOrEqualTo(actualSpeed));
        final gap = ObstacleSpacing.actionGap(
          speed: arrivalSpeed,
          maximumJumpVelocity: GameConfig.maximumJumpVelocity,
          gravity: GameConfig.gravity,
          maximumRecovery: 0.36,
          jumpAnticipation: GameConfig.jumpAnticipationDuration,
          slideDuration: GameConfig.slideDuration,
          playerSize: GameConfig.playerSize,
        );
        final jumpTime =
            2 * GameConfig.maximumJumpVelocity / GameConfig.gravity +
            0.36 +
            GameConfig.jumpAnticipationDuration;
        final neededTime = max(jumpTime, GameConfig.slideDuration) + 0.12;
        expect(
          (gap - GameConfig.playerSize) / actualSpeed,
          greaterThan(neededTime - 0.001),
        );
      }
    }
  });

  test('arrival speed handles zero distance and rejects invalid distance', () {
    const difficulty = RunDifficulty(elapsed: 30);
    expect(difficulty.speedAfterDistance(0), difficulty.speed);
    expect(() => difficulty.speedAfterDistance(-1), throwsArgumentError);
    expect(
      () => difficulty.speedAfterDistance(double.nan),
      throwsArgumentError,
    );
  });

  test('slides are introduced before mixed endless patterns', () {
    final patterns = ObstaclePatterns(Random(9));
    const before = RunDifficulty(elapsed: 17.9);
    const after = RunDifficulty(elapsed: 18);
    for (var i = 0; i < 10; i++) {
      expect(patterns.next(before), ObstacleAction.jump);
    }
    expect(patterns.next(after), ObstacleAction.slide);
    final actions = List.generate(30, (_) => patterns.next(after));
    expect(actions, contains(ObstacleAction.jump));
    expect(actions, contains(ObstacleAction.slide));
  });

  test('pattern complexity continues after the endless speed cap', () {
    const capped = RunDifficulty(elapsed: 120);
    const later = RunDifficulty(elapsed: 180);
    expect(capped.speed, later.speed);
    expect(later.patternProgress, greaterThan(capped.patternProgress));
    expect(later.patternProgress, 1);
  });

  test('mixed sequences vary without repeating patterns or triple actions', () {
    const opening = RunDifficulty(elapsed: 18);
    for (var seed = 0; seed < 30; seed++) {
      final patterns = ObstaclePatterns(Random(seed));
      expect(patterns.next(opening), ObstacleAction.slide);
      var previousAction = ObstacleAction.slide;
      var consecutive = 1;
      String? previousPattern;
      final seen = <String>{};
      for (var chunk = 0; chunk < 40; chunk++) {
        final actions = List.generate(3, (_) => patterns.next(opening));
        final pattern = actions.map((action) => action.name).join(',');
        expect(pattern, isNot(previousPattern));
        seen.add(pattern);
        for (final action in actions) {
          consecutive = action == previousAction ? consecutive + 1 : 1;
          expect(consecutive, lessThanOrEqualTo(2));
          previousAction = action;
        }
        previousPattern = pattern;
      }
      expect(seen.length, greaterThanOrEqualTo(4));
    }
  });

  test('late patterns also avoid triple actions across their boundaries', () {
    const difficulty = RunDifficulty(elapsed: 180);
    for (var seed = 0; seed < 30; seed++) {
      final patterns = ObstaclePatterns(Random(seed));
      ObstacleAction? previous;
      var consecutive = 0;
      for (var i = 0; i < 200; i++) {
        final action = patterns.next(difficulty);
        consecutive = action == previous ? consecutive + 1 : 1;
        expect(consecutive, lessThanOrEqualTo(2));
        previous = action;
      }
    }
  });

  test('obstacle sequences regularly schedule a recovery gap', () {
    final patterns = ObstaclePatterns(Random(9));
    const difficulty = RunDifficulty(elapsed: 0);
    for (var i = 0; i < GameConfig.actionsPerRecovery; i++) {
      expect(patterns.recoveryDue, isFalse);
      patterns.next(difficulty);
    }
    expect(patterns.recoveryDue, isTrue);
    patterns.next(difficulty);
    expect(patterns.recoveryDue, isFalse);
  });

  test('hazard hitboxes are smaller without changing floor clearance', () {
    for (final type in ObstacleType.values) {
      final obstacle = Obstacle(
        x: 100,
        y: 0,
        type: type,
        width: 80,
        height: 100,
      );
      final visual = obstacle.boundsAt(200, 0);
      final hitbox = obstacle.hitBoundsAt(200, 0);
      expect(hitbox.width, closeTo(visual.width * 0.88, 0.001));
      expect(hitbox.height, closeTo(visual.height * 0.88, 0.001));
      expect(hitbox.bottom, visual.bottom);
      expect(hitbox.center.dx, visual.center.dx);
    }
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
    for (final elapsed in [-pi / 4, pi / 4]) {
      final hitbox = obstacle.hitBoundsAt(200, elapsed);
      expect(hitbox.overlaps(const Rect.fromLTWH(110, 154, 46, 46)), isTrue);
      expect(hitbox.overlaps(const Rect.fromLTWH(110, 180, 46, 20)), isFalse);
    }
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

  test('recovery gaps scale with speed and exceed normal action gaps', () {
    double gap(double speed, bool recovery) => ObstacleSpacing.actionGap(
      speed: speed,
      maximumJumpVelocity: 780,
      gravity: 1620,
      maximumRecovery: 0.36,
      jumpAnticipation: 0.075,
      slideDuration: 1.05,
      playerSize: 46,
      recovery: recovery,
    );
    expect(gap(420, true), greaterThan(gap(420, false)));
    expect(gap(420, true), greaterThan(gap(230, true)));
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

  test('shields spawn less often and not while one is active', () {
    PickupType? powerup(int obstacle, {bool shieldActive = false}) =>
        Pickup.powerupForObstacle(
          obstacleNumber: obstacle,
          shieldActive: shieldActive,
        );

    expect(powerup(5), isNull);
    expect(powerup(13), PickupType.shield);
    expect(powerup(26), PickupType.shield);
    expect(powerup(13, shieldActive: true), isNull);
    expect(powerup(26, shieldActive: true), isNull);
    expect(powerup(6, shieldActive: true), PickupType.groundSlam);
    expect(powerup(7, shieldActive: true), PickupType.mushroom);
    expect(powerup(78), PickupType.groundSlam);
    expect(powerup(91), PickupType.mushroom);
  });

  test(
    'recovery coin routes are optional, reachable and leave action room',
    () {
      const floorY = 500.0;
      const obstacleEnd = 200.0;
      final trail = Pickup.recoveryTrail(
        obstacleEnd: obstacleEnd,
        floorY: floorY,
        includeBonus: true,
      );
      final ground = trail.where((pickup) => pickup.type == PickupType.coin);
      final bonus = trail.singleWhere(
        (pickup) => pickup.type == PickupType.bonusCoin,
      );
      expect(ground.length, 3);
      expect(ground.every((pickup) => pickup.y > floorY - 30), isTrue);
      expect(bonus.y, lessThan(floorY - GameConfig.playerSize - 10));
      final shortJumpReach =
          GameConfig.playerSize +
          GameConfig.minimumJumpVelocity *
              GameConfig.minimumJumpVelocity /
              (2 * GameConfig.gravity);
      expect(floorY - bonus.y - 10, lessThan(shortJumpReach));

      for (final speed in [230.0, 430.0]) {
        final gap = ObstacleSpacing.actionGap(
          speed: speed,
          maximumJumpVelocity: GameConfig.maximumJumpVelocity,
          gravity: GameConfig.gravity,
          maximumRecovery: 0.36,
          jumpAnticipation: GameConfig.jumpAnticipationDuration,
          slideDuration: GameConfig.slideDuration,
          playerSize: GameConfig.playerSize,
          recovery: true,
        );
        final conservativeJumpTime =
            2 * GameConfig.maximumJumpVelocity / GameConfig.gravity +
            0.36 +
            GameConfig.jumpAnticipationDuration;
        expect(
          gap - (bonus.x - obstacleEnd),
          greaterThan(speed * conservativeJumpTime),
        );
      }
      final afterSlide = Pickup.recoveryTrail(
        obstacleEnd: obstacleEnd,
        floorY: floorY,
        includeBonus: false,
      );
      expect(afterSlide, hasLength(3));
      expect(
        afterSlide.every((pickup) => pickup.type == PickupType.coin),
        isTrue,
      );
    },
  );
}
