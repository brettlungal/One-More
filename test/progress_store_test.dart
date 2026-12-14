import 'package:flutter_test/flutter_test.dart';
import 'package:one_more/ui/home/progress_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  int challengeDistance(DailyChallenge challenge) =>
      challenge.goal == ChallengeGoal.distance ? challenge.target : 0;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('run rewards and personal best persist between loads', () async {
    final challenge = DailyChallenge.forDate(DateTime(2026, 1, 1));
    final firstRun = await ProgressStore.completeRun(
      const PlayerProgress(),
      7,
      distanceMeters: 90,
      jumps: 3,
      challenge: challenge,
    );

    expect(firstRun.progress.coins, 18);
    expect(firstRun.progress.bestScore, 7);
    expect(firstRun.progress.bestDistanceMeters, 90);
    expect(firstRun.earnedAchievements.map((item) => item.id), ['first_run']);

    final nextRun = await ProgressStore.completeRun(
      firstRun.progress,
      2,
      distanceMeters: 60,
      challenge: DailyChallenge.forDate(DateTime(2026, 1, 2)),
    );

    expect(nextRun.progress.coins, 20);
    expect(nextRun.progress.bestScore, 7);
    expect(nextRun.progress.totalRuns, 2);
    expect(await ProgressStore.load(), nextRun.progress);
  });

  test('surviving longer pays better than restarting short runs', () async {
    final challenge = DailyChallenge.forDate(DateTime(2026, 1, 1));
    final shortRun = await ProgressStore.completeRun(
      const PlayerProgress(),
      0,
      distanceMeters: 20,
      challenge: challenge,
    );
    final restartedRun = await ProgressStore.completeRun(
      shortRun.progress,
      0,
      distanceMeters: 20,
      challenge: challenge,
    );
    final longRun = await ProgressStore.completeRun(
      const PlayerProgress(),
      0,
      distanceMeters: 40,
      challenge: challenge,
    );

    expect(restartedRun.progress.coins, 15);
    expect(longRun.progress.coins, 16);
    expect(longRun.coinsEarned, greaterThan(restartedRun.coinsEarned));
  });

  test('distance daily challenge completes at its meter target', () async {
    const challenge = DailyChallenge(
      id: 'daily_distance_test',
      title: 'Distance',
      description: 'Travel 100 meters.',
      goal: ChallengeGoal.distance,
      target: 100,
      reward: 25,
      dateKey: '2026-01-01',
    );
    final short = await ProgressStore.completeRun(
      const PlayerProgress(),
      0,
      distanceMeters: 99,
      challenge: challenge,
    );
    final completed = await ProgressStore.completeRun(
      const PlayerProgress(),
      0,
      distanceMeters: 100,
      challenge: challenge,
    );

    expect(short.dailyChallengeCompleted, isFalse);
    expect(completed.dailyChallengeCompleted, isTrue);
    expect(completed.progress.bestDistanceMeters, 100);
  });

  test('buying a skin deducts coins and equips it', () async {
    const progress = PlayerProgress(coins: 120);

    final updated = await ProgressStore.buyOrEquip(progress, 'ice');

    expect(updated.coins, 0);
    expect(updated.equippedSkinId, 'ice');
    expect(updated.unlockedSkinIds, contains('ice'));
    expect((await ProgressStore.load()).equippedSkinId, 'ice');
  });

  test('an unaffordable skin cannot be equipped', () async {
    await expectLater(
      ProgressStore.buyOrEquip(const PlayerProgress(), 'ice'),
      throwsA(isA<StateError>()),
    );
    expect(await ProgressStore.load(), const PlayerProgress());
  });

  test('cosmetic upgrades equip the selected trail and persist', () async {
    final progress = await ProgressStore.completeRun(
      const PlayerProgress(coins: 140),
      20,
      challenge: DailyChallenge.forDate(DateTime(2026, 1, 1)),
    );
    final updated = await ProgressStore.buyOrEquipCosmetic(
      progress.progress,
      'trail_comet',
    );

    expect(updated.equippedTrailId, 'trail_comet');
    expect(updated.unlockedCosmeticIds, contains('trail_comet'));
    expect(await ProgressStore.load(), updated);
  });

  test('a hat can be unlocked, equipped, and persisted', () async {
    final updated = await ProgressStore.buyOrEquipCosmetic(
      const PlayerProgress(coins: 120),
      'hat_party',
    );

    expect(updated.equippedHatId, 'hat_party');
    expect(updated.equippedIdFor(CosmeticCategory.hat), 'hat_party');
    expect(updated.coins, 0);
    expect(await ProgressStore.load(), updated);
  });

  test('legacy progress gains the free default hat', () {
    final legacy = const PlayerProgress().toJson()..remove('equippedHatId');
    legacy['unlockedCosmeticIds'] = [
      'trail_none',
      'effect_spark',
      'obstacle_classic',
      'world_midnight',
    ];

    final restored = PlayerProgress.fromJson(legacy);

    expect(restored.equippedHatId, 'hat_none');
    expect(restored.unlockedCosmeticIds, contains('hat_none'));
  });

  test('legacy progress gains the free default character', () {
    final legacy =
        const PlayerProgress().toJson()..remove('equippedCharacterId');
    legacy['unlockedCosmeticIds'] = [
      'trail_none',
      'effect_spark',
      'obstacle_classic',
      'world_midnight',
      'hat_none',
    ];
    final restored = PlayerProgress.fromJson(legacy);
    expect(restored.equippedCharacterId, 'character_bloop');
    expect(restored.unlockedCosmeticIds, contains('character_bloop'));
  });

  test(
    'character purchases persist across rewards and other cosmetics',
    () async {
      const progress = PlayerProgress(coins: 400, bestDistanceMeters: 300);
      final purchased = await ProgressStore.buyOrEquipCosmetic(
        progress,
        'character_ziggy',
      );
      expect(purchased.coins, 250);
      expect(purchased.equippedCharacterId, 'character_ziggy');
      expect(purchased.unlockedCosmeticIds, contains('character_ziggy'));
      expect(await ProgressStore.load(), purchased);

      final withSkin = await ProgressStore.buyOrEquip(purchased, 'ice');
      expect(withSkin.equippedCharacterId, 'character_ziggy');
      expect(withSkin.bestDistanceMeters, 300);
      final withHat = await ProgressStore.buyOrEquipCosmetic(
        withSkin,
        'hat_party',
      );
      expect(withHat.equippedCharacterId, 'character_ziggy');
      expect(withHat.bestDistanceMeters, 300);
      final afterRun = await ProgressStore.completeRun(
        withHat,
        0,
        challenge: DailyChallenge.forDate(DateTime(2026, 1, 1)),
      );
      expect(afterRun.progress.equippedCharacterId, 'character_ziggy');
      expect(afterRun.progress.bestDistanceMeters, 300);
      expect(await ProgressStore.load(), afterRun.progress);
    },
  );

  test('an unaffordable character remains locked', () async {
    await expectLater(
      ProgressStore.buyOrEquipCosmetic(
        const PlayerProgress(coins: 149),
        'character_ziggy',
      ),
      throwsA(isA<StateError>()),
    );
    expect(await ProgressStore.load(), const PlayerProgress());
  });

  test('achievement milestone rewards are only awarded once', () async {
    final challenge = DailyChallenge.forDate(DateTime(2026, 1, 1));
    final firstRun = await ProgressStore.completeRun(
      const PlayerProgress(),
      10,
      challenge: challenge,
    );

    expect(
      firstRun.earnedAchievements.map((achievement) => achievement.id),
      containsAll(['first_run', 'score_10']),
    );
    final secondRun = await ProgressStore.completeRun(
      firstRun.progress,
      10,
      challenge: challenge,
    );

    expect(secondRun.earnedAchievements, isEmpty);
    expect(secondRun.dailyChallengeCompleted, isFalse);
    expect(secondRun.progress.unlockedAchievementIds, contains('score_10'));
  });

  test('daily challenge can only pay out once for its date', () async {
    final challenge = DailyChallenge.forDate(DateTime(2026, 1, 1));
    final score = challenge.goal == ChallengeGoal.score ? challenge.target : 0;
    final jumps = challenge.goal == ChallengeGoal.jumps ? challenge.target : 0;
    final firstRun = await ProgressStore.completeRun(
      const PlayerProgress(),
      score,
      distanceMeters: challengeDistance(challenge),
      jumps: jumps,
      challenge: challenge,
    );

    expect(firstRun.dailyChallengeCompleted, isTrue);
    expect(firstRun.progress.lastDailyChallengeDate, challenge.dateKey);
    final secondRun = await ProgressStore.completeRun(
      firstRun.progress,
      score,
      distanceMeters: challengeDistance(challenge),
      jumps: jumps,
      challenge: challenge,
    );

    expect(secondRun.dailyChallengeCompleted, isFalse);
    expect(secondRun.coinsEarned, lessThan(firstRun.coinsEarned));
  });

  test(
    'run coins come from distance and pickups, not optional objectives',
    () async {
      final result = await ProgressStore.completeRun(
        const PlayerProgress(unlockedAchievementIds: ['first_run']),
        0,
        distanceMeters: 30,
        pickupCoins: 5,
        challenge: const DailyChallenge(
          id: 'daily_score_100',
          title: 'Test',
          description: 'Score 100.',
          goal: ChallengeGoal.score,
          target: 100,
          reward: 0,
          dateKey: '2026-01-01',
        ),
      );

      expect(result.coinsEarned, 6);
      expect(result.progress.coins, 6);
    },
  );

  test('rewarded ads double only run and pickup coins', () async {
    final challenge = DailyChallenge.forDate(DateTime(2026, 6, 1));
    const progress = PlayerProgress();
    final standard = await ProgressStore.completeRun(
      progress,
      6,
      distanceMeters: 210,
      pickupCoins: 10,
      challenge: challenge,
    );
    final doubled = await ProgressStore.completeRun(
      progress,
      6,
      distanceMeters: 210,
      pickupCoins: 10,
      doubleRunCoins: true,
      challenge: challenge,
    );

    expect(doubled.coinsEarned - standard.coinsEarned, 17);
    expect(doubled.progress.coins - standard.progress.coins, 17);
  });

  test(
    'consecutive daily completions grant streak milestone rewards',
    () async {
      var progress = const PlayerProgress();
      RunProgressResult? result;

      for (var day = 1; day <= 3; day++) {
        final challenge = DailyChallenge.forDate(DateTime(2026, 1, day));
        result = await ProgressStore.completeRun(
          progress,
          challenge.goal == ChallengeGoal.score ? challenge.target : 0,
          distanceMeters: challengeDistance(challenge),
          jumps: challenge.goal == ChallengeGoal.jumps ? challenge.target : 0,
          challenge: challenge,
        );
        progress = result.progress;
      }

      expect(progress.currentStreak, 3);
      expect(progress.longestStreak, 3);
      expect(result!.streakMilestone, 3);
      expect(progress.rewardedStreakMilestones, contains(3));
      expect(progress.unlockedCosmeticIds, isNot(contains('trail_streakfire')));
      expect(await ProgressStore.load(), progress);
    },
  );

  test(
    'missing a day resets current streak but preserves best streak',
    () async {
      var progress = const PlayerProgress();
      for (final day in [1, 2, 3]) {
        final challenge = DailyChallenge.forDate(DateTime(2026, 1, day));
        progress =
            (await ProgressStore.completeRun(
              progress,
              challenge.goal == ChallengeGoal.score ? challenge.target : 0,
              distanceMeters: challengeDistance(challenge),
              jumps:
                  challenge.goal == ChallengeGoal.jumps ? challenge.target : 0,
              challenge: challenge,
            )).progress;
      }

      expect(progress.activeStreakOn(DateTime(2026, 1, 4)), 3);
      expect(progress.activeStreakOn(DateTime(2026, 1, 5)), 0);

      final challenge = DailyChallenge.forDate(DateTime(2026, 1, 5));
      final result = await ProgressStore.completeRun(
        progress,
        challenge.goal == ChallengeGoal.score ? challenge.target : 0,
        distanceMeters: challengeDistance(challenge),
        jumps: challenge.goal == ChallengeGoal.jumps ? challenge.target : 0,
        challenge: challenge,
      );

      expect(result.progress.currentStreak, 1);
      expect(result.progress.longestStreak, 3);
      expect(result.streakMilestone, isNull);
      expect(result.progress.activeStreakOn(DateTime(2026, 1, 5)), 1);
    },
  );

  test('seven and fourteen day streak milestones reward coins only', () async {
    var progress = const PlayerProgress();
    RunProgressResult? result;

    for (var day = 1; day <= 14; day++) {
      final challenge = DailyChallenge.forDate(DateTime(2026, 2, day));
      result = await ProgressStore.completeRun(
        progress,
        challenge.goal == ChallengeGoal.score ? challenge.target : 0,
        distanceMeters: challengeDistance(challenge),
        jumps: challenge.goal == ChallengeGoal.jumps ? challenge.target : 0,
        challenge: challenge,
      );
      progress = result.progress;
    }

    expect(progress.currentStreak, 14);
    expect(progress.rewardedStreakMilestones, containsAll([3, 7, 14]));
    expect(progress.unlockedCosmeticIds, isNot(contains('trail_streakfire')));
    expect(progress.unlockedCosmeticIds, isNot(contains('effect_crown')));
    expect(progress.unlockedCosmeticIds, isNot(contains('world_inferno')));
    expect(result!.streakMilestone, 14);
  });

  test(
    'weekly streak milestones after 14 days reward coins without cosmetics',
    () async {
      var progress = const PlayerProgress();
      final milestoneResults = <int, RunProgressResult>{};

      for (var day = 1; day <= 28; day++) {
        final challenge = DailyChallenge.forDate(DateTime(2026, 3, day));
        final result = await ProgressStore.completeRun(
          progress,
          challenge.goal == ChallengeGoal.score ? challenge.target : 0,
          distanceMeters: challengeDistance(challenge),
          jumps: challenge.goal == ChallengeGoal.jumps ? challenge.target : 0,
          challenge: challenge,
        );
        progress = result.progress;
        if (result.streakMilestone != null) {
          milestoneResults[result.streakMilestone!] = result;
        }
      }

      expect(milestoneResults.keys, containsAll([21, 28]));
      expect(milestoneResults[21]!.coinsEarned, greaterThan(75));
      expect(milestoneResults[28]!.coinsEarned, greaterThan(105));
      expect(
        ProgressStore.streakRewardFor(28),
        greaterThan(ProgressStore.streakRewardFor(21)),
      );
      expect(progress.rewardedStreakMilestones, containsAll([21, 28]));
      expect(progress.unlockedCosmeticIds, isNot(contains('streak_trail_21')));
      expect(progress.unlockedCosmeticIds, isNot(contains('streak_trail_28')));
      expect(CosmeticItem.byId('streak_trail_28').name, 'Streak Aura 2');
      expect(await ProgressStore.load(), progress);
    },
  );

  test('rare cosmetic rewards unlock at 50 and 100 day streaks', () async {
    var progress = const PlayerProgress();
    final milestoneResults = <int, RunProgressResult>{};

    for (var day = 1; day <= 100; day++) {
      final challenge = DailyChallenge.forDate(DateTime(2026, 5, day));
      final result = await ProgressStore.completeRun(
        progress,
        challenge.goal == ChallengeGoal.score ? challenge.target : 0,
        distanceMeters: challengeDistance(challenge),
        jumps: challenge.goal == ChallengeGoal.jumps ? challenge.target : 0,
        challenge: challenge,
      );
      progress = result.progress;
      if (result.streakMilestone != null) {
        milestoneResults[result.streakMilestone!] = result;
      }
    }

    expect(milestoneResults.keys, containsAll([50, 100]));
    expect(progress.unlockedCosmeticIds, contains('streak_trail_50'));
    expect(progress.unlockedCosmeticIds, contains('streak_trail_100'));
    expect(CosmeticItem.byId('streak_trail_50').name, 'Solar Flare');
    expect(CosmeticItem.byId('streak_trail_100').name, 'Century Aurora');
    expect(ProgressStore.nextStreakCosmeticMilestone(100), 150);
    expect(await ProgressStore.load(), progress);
  });

  test('streak reward schedule has no fixed upper milestone', () {
    expect(ProgressStore.nextStreakMilestone(100), 105);
    expect(ProgressStore.streakRewardFor(105), 270);
    expect(ProgressStore.isStreakMilestone(1000006), isTrue);
    expect(ProgressStore.nextStreakMilestone(49), 50);
    expect(ProgressStore.nextStreakMilestone(50), 56);
  });

  test(
    'streak cosmetics cannot be purchased before earning the streak',
    () async {
      await expectLater(
        ProgressStore.buyOrEquipCosmetic(
          const PlayerProgress(coins: 10000),
          'trail_streakfire',
        ),
        throwsA(isA<StateError>()),
      );
    },
  );

  test('old progress data loads with starter cosmetics', () {
    final migrated = PlayerProgress.fromJson({
      'coins': 12,
      'bestScore': 4,
      'equippedSkinId': 'ice',
      'unlockedSkinIds': ['ember', 'ice'],
    });

    expect(migrated.coins, 12);
    expect(migrated.equippedSkinId, 'ice');
    expect(migrated.equippedTrailId, 'trail_none');
    expect(migrated.bestDistanceMeters, 0);
    expect(migrated.unlockedAchievementIds, isEmpty);
    expect(migrated.currentStreak, 0);
    expect(migrated.longestStreak, 0);
  });
}
