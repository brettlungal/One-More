import 'package:flutter_test/flutter_test.dart';
import 'package:one_more/ui/game/models/obstacle_spacing.dart';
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

  test(
    'obstacles leave room for a full jump and recovery at max difficulty',
    () {
      const sprintFinish = RunDifficulty(mode: RunMode.sprint, elapsed: 60);
      final minimumGap = ObstacleSpacing.minimumSafeGap(
        speed: sprintFinish.speed,
        maximumJumpVelocity: 780,
        gravity: 1620,
        maximumRecovery: sprintFinish.jumpRecovery,
        playerSize: 46,
      );

      expect(minimumGap, greaterThan(580));
      expect(
        minimumGap,
        closeTo(
          sprintFinish.speed * (2 * 780 / 1620 + sprintFinish.jumpRecovery) +
              46,
          0.001,
        ),
      );
    },
  );
}
