import 'dart:convert';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class PlayerSkin {
  const PlayerSkin({
    required this.id,
    required this.name,
    required this.color,
    required this.price,
  });

  final String id;
  final String name;
  final Color color;
  final int price;

  static const all = [
    PlayerSkin(id: 'ember', name: 'Ember', color: Color(0xFFFF5C67), price: 0),
    PlayerSkin(
      id: 'ice',
      name: 'Glacier',
      color: Color(0xFF61DDF5),
      price: 120,
    ),
    PlayerSkin(id: 'sun', name: 'Solar', color: Color(0xFFFFC857), price: 210),
    PlayerSkin(
      id: 'violet',
      name: 'Nova',
      color: Color(0xFFB88CFF),
      price: 320,
    ),
    PlayerSkin(id: 'mint', name: 'Mint', color: Color(0xFF68E0B2), price: 450),
  ];

  static PlayerSkin byId(String id) => all.firstWhere((skin) => skin.id == id);
}

enum CosmeticCategory { trail, effect, obstacle, world, hat, character }

class CosmeticItem {
  const CosmeticItem({
    required this.id,
    required this.name,
    required this.description,
    required this.category,
    required this.color,
    required this.icon,
    required this.price,
    this.streakDays = 0,
  });

  final String id;
  final String name;
  final String description;
  final CosmeticCategory category;
  final Color color;
  final IconData icon;
  final int price;
  final int streakDays;

  static const all = [
    CosmeticItem(
      id: 'character_bloop',
      name: 'Bloop',
      description: 'A cheerful little runner.',
      category: CosmeticCategory.character,
      color: Color(0xFFFF8EC7),
      icon: Icons.face_rounded,
      price: 0,
    ),
    CosmeticItem(
      id: 'character_ziggy',
      name: 'Ziggy',
      description: 'A spirited, pointy-eared pal.',
      category: CosmeticCategory.character,
      color: Color(0xFFFFC857),
      icon: Icons.pets_rounded,
      price: 150,
    ),
    CosmeticItem(
      id: 'character_orbit',
      name: 'Orbit',
      description: 'A curious little space explorer.',
      category: CosmeticCategory.character,
      color: Color(0xFF61DDF5),
      icon: Icons.smart_toy_rounded,
      price: 240,
    ),
    CosmeticItem(
      id: 'hat_none',
      name: 'No Hat',
      description: 'Let your ball breathe.',
      category: CosmeticCategory.hat,
      color: Color(0xFF9BA7C0),
      icon: Icons.circle_outlined,
      price: 0,
    ),
    CosmeticItem(
      id: 'hat_party',
      name: 'Party Cone',
      description: 'A tiny hat for a big finish.',
      category: CosmeticCategory.hat,
      color: Color(0xFFFF8EC7),
      icon: Icons.celebration_rounded,
      price: 120,
    ),
    CosmeticItem(
      id: 'hat_propeller',
      name: 'Propeller Cap',
      description: 'The rotor spins while you run.',
      category: CosmeticCategory.hat,
      color: Color(0xFF61DDF5),
      icon: Icons.toys_rounded,
      price: 190,
    ),
    CosmeticItem(
      id: 'hat_crown',
      name: 'Tiny Crown',
      description: 'Royal headwear for every close call.',
      category: CosmeticCategory.hat,
      color: Color(0xFFFFC857),
      icon: Icons.workspace_premium_rounded,
      price: 260,
    ),
    CosmeticItem(
      id: 'hat_mushroom',
      name: 'Mushroom Cap',
      description: 'A little fungi for your fun run.',
      category: CosmeticCategory.hat,
      color: Color(0xFF68E0B2),
      icon: Icons.eco_rounded,
      price: 300,
    ),
    CosmeticItem(
      id: 'trail_none',
      name: 'Clean',
      description: 'No trail, just you.',
      category: CosmeticCategory.trail,
      color: Color(0xFF9BA7C0),
      icon: Icons.blur_off_rounded,
      price: 0,
    ),
    CosmeticItem(
      id: 'trail_comet',
      name: 'Comet',
      description: 'Leave a bright streak.',
      category: CosmeticCategory.trail,
      color: Color(0xFF61DDF5),
      icon: Icons.auto_awesome_rounded,
      price: 140,
    ),
    CosmeticItem(
      id: 'trail_pixel',
      name: 'Pixel',
      description: 'A trail of little sparks.',
      category: CosmeticCategory.trail,
      color: Color(0xFFFFC857),
      icon: Icons.grid_4x4_rounded,
      price: 200,
    ),
    CosmeticItem(
      id: 'trail_bloom',
      name: 'Bloom',
      description: 'Flowers bloom at your jump and trail behind you.',
      category: CosmeticCategory.trail,
      color: Color(0xFFFF8EC7),
      icon: Icons.local_florist_rounded,
      price: 260,
    ),
    CosmeticItem(
      id: 'trail_aurora',
      name: 'Aurora',
      description: 'A soft violet afterglow.',
      category: CosmeticCategory.trail,
      color: Color(0xFFB88CFF),
      icon: Icons.waves_rounded,
      price: 300,
    ),
    CosmeticItem(
      id: 'trail_streakfire',
      name: 'Streakfire',
      description: 'A trail earned by keeping your rhythm.',
      category: CosmeticCategory.trail,
      color: Color(0xFFFF9D4D),
      icon: Icons.local_fire_department_rounded,
      price: 0,
      streakDays: 3,
    ),
    CosmeticItem(
      id: 'effect_spark',
      name: 'Spark',
      description: 'The classic bolt.',
      category: CosmeticCategory.effect,
      color: Color(0xFFFFC857),
      icon: Icons.bolt_rounded,
      price: 0,
    ),
    CosmeticItem(
      id: 'effect_star',
      name: 'Starburst',
      description: 'Shine bright when you jump.',
      category: CosmeticCategory.effect,
      color: Color(0xFFFFC857),
      icon: Icons.star_rounded,
      price: 170,
    ),
    CosmeticItem(
      id: 'effect_flower',
      name: 'Bloom',
      description: 'A little flower power.',
      category: CosmeticCategory.effect,
      color: Color(0xFFFF8EC7),
      icon: Icons.local_florist_rounded,
      price: 230,
    ),
    CosmeticItem(
      id: 'effect_crown',
      name: 'Daybreak',
      description: 'A crown for a week of daily runs.',
      category: CosmeticCategory.effect,
      color: Color(0xFFFFD166),
      icon: Icons.workspace_premium_rounded,
      price: 0,
      streakDays: 7,
    ),
    CosmeticItem(
      id: 'obstacle_classic',
      name: 'Classic',
      description: 'The original red blocks.',
      category: CosmeticCategory.obstacle,
      color: Color(0xFFFF6574),
      icon: Icons.crop_square_rounded,
      price: 0,
    ),
    CosmeticItem(
      id: 'obstacle_neon',
      name: 'Neon',
      description: 'Electric blue blocks.',
      category: CosmeticCategory.obstacle,
      color: Color(0xFF61DDF5),
      icon: Icons.light_mode_rounded,
      price: 190,
    ),
    CosmeticItem(
      id: 'obstacle_gilded',
      name: 'Gilded',
      description: 'Golden blocks, clean lines.',
      category: CosmeticCategory.obstacle,
      color: Color(0xFFFFC857),
      icon: Icons.diamond_rounded,
      price: 250,
    ),
    CosmeticItem(
      id: 'world_midnight',
      name: 'Midnight',
      description: 'The original night sky.',
      category: CosmeticCategory.world,
      color: Color(0xFF111A2D),
      icon: Icons.nightlight_round,
      price: 0,
    ),
    CosmeticItem(
      id: 'world_dusk',
      name: 'Afterglow',
      description: 'A warm horizon at dusk.',
      category: CosmeticCategory.world,
      color: Color(0xFF8F4F75),
      icon: Icons.wb_twilight_rounded,
      price: 220,
    ),
    CosmeticItem(
      id: 'world_arctic',
      name: 'Arctic',
      description: 'Cool tones, clear skies.',
      category: CosmeticCategory.world,
      color: Color(0xFF297B96),
      icon: Icons.ac_unit_rounded,
      price: 280,
    ),
    CosmeticItem(
      id: 'world_inferno',
      name: 'Inferno',
      description: 'A blazing world for a two-week streak.',
      category: CosmeticCategory.world,
      color: Color(0xFFFF7043),
      icon: Icons.whatshot_rounded,
      price: 0,
      streakDays: 14,
    ),
  ];

  static List<CosmeticItem> inCategory(CosmeticCategory category) =>
      all.where((item) => item.category == category).toList(growable: false);

  static List<CosmeticItem> inCategoryWithIds(
    CosmeticCategory category,
    Iterable<String> ids,
  ) {
    final items = <String, CosmeticItem>{
      for (final item in inCategory(category)) item.id: item,
    };
    for (final id in ids) {
      final item = tryById(id);
      if (item != null && item.category == category) items[id] = item;
    }
    return items.values.toList(growable: false);
  }

  static CosmeticItem byId(String id) =>
      tryById(id) ?? (throw StateError('Unknown cosmetic: $id'));

  static CosmeticItem? tryById(String id) {
    for (final item in all) {
      if (item.id == id) return item;
    }
    const prefix = 'streak_trail_';
    if (!id.startsWith(prefix)) return null;
    final days = int.tryParse(id.substring(prefix.length));
    if (days == null) return null;
    if (!ProgressStore.hasStreakCosmeticReward(days) &&
        !(days > 14 && days % 7 == 0)) {
      return null;
    }
    final isRareReward = ProgressStore.hasStreakCosmeticReward(days);
    final tier = days ~/ 50;
    return CosmeticItem(
      id: id,
      name:
          isRareReward
              ? switch (days) {
                50 => 'Solar Flare',
                100 => 'Century Aurora',
                _ => 'Eternal Aura $tier',
              }
              : 'Streak Aura ${(days - 14) ~/ 7}',
      description:
          isRareReward
              ? 'A rare trail earned by reaching a $days-day streak.'
              : 'A legacy trail for your $days-day streak.',
      category: CosmeticCategory.trail,
      color:
          HSVColor.fromAHSV(
            1,
            (days * 31) % 360,
            isRareReward ? 0.82 : 0.62,
            1,
          ).toColor(),
      icon:
          isRareReward && days >= 100
              ? Icons.auto_awesome_rounded
              : Icons.flare_rounded,
      price: 0,
      streakDays: days,
    );
  }
}

class Achievement {
  const Achievement({
    required this.id,
    required this.title,
    required this.description,
    required this.icon,
    required this.reward,
  });

  final String id;
  final String title;
  final String description;
  final IconData icon;
  final int reward;

  static const all = [
    Achievement(
      id: 'first_run',
      title: 'The Beginning',
      description: 'Finish your first run.',
      icon: Icons.flag_rounded,
      reward: 15,
    ),
    Achievement(
      id: 'score_10',
      title: 'Finding Your Feet',
      description: 'Clear 10 blocks in a single run.',
      icon: Icons.directions_run_rounded,
      reward: 20,
    ),
    Achievement(
      id: 'jump_25',
      title: 'Light on Your Feet',
      description: 'Jump 25 times across all runs.',
      icon: Icons.keyboard_double_arrow_up_rounded,
      reward: 25,
    ),
    Achievement(
      id: 'score_25',
      title: 'Just One More',
      description: 'Clear 25 blocks in a single run.',
      icon: Icons.emoji_events_rounded,
      reward: 40,
    ),
  ];

  static Achievement byId(String id) =>
      all.firstWhere((achievement) => achievement.id == id);
}

enum ChallengeGoal { distance, score, jumps }

class DailyChallenge {
  const DailyChallenge({
    required this.id,
    required this.title,
    required this.description,
    required this.goal,
    required this.target,
    required this.reward,
    required this.dateKey,
  });

  final String id;
  final String title;
  final String description;
  final ChallengeGoal goal;
  final int target;
  final int reward;
  final String dateKey;

  int progressFor({
    required int score,
    required int jumps,
    int distanceMeters = 0,
  }) => switch (goal) {
    ChallengeGoal.distance => distanceMeters,
    ChallengeGoal.score => score,
    ChallengeGoal.jumps => jumps,
  };

  bool isComplete({
    required int score,
    required int jumps,
    int distanceMeters = 0,
  }) =>
      progressFor(score: score, jumps: jumps, distanceMeters: distanceMeters) >=
      target;

  static DailyChallenge forDate(DateTime date) {
    final day = DateTime.utc(date.year, date.month, date.day);
    final dateKey =
        '${day.year.toString().padLeft(4, '0')}-'
        '${day.month.toString().padLeft(2, '0')}-'
        '${day.day.toString().padLeft(2, '0')}';
    final challenge =
        _dailyRotations[day.difference(DateTime.utc(2025, 1, 1)).inDays %
            _dailyRotations.length];
    return DailyChallenge(
      id: challenge.id,
      title: challenge.title,
      description: challenge.description,
      goal: challenge.goal,
      target: challenge.target,
      reward: challenge.reward,
      dateKey: dateKey,
    );
  }

  static const _dailyRotations = [
    (
      id: 'daily_distance_500',
      title: 'Find Your Pace',
      description: 'Travel 500 meters in one run.',
      goal: ChallengeGoal.distance,
      target: 500,
      reward: 25,
    ),
    (
      id: 'daily_score_8',
      title: 'Steady Pace',
      description: 'Clear 8 blocks in one run.',
      goal: ChallengeGoal.score,
      target: 8,
      reward: 25,
    ),
    (
      id: 'daily_jumps_8',
      title: 'Air Time',
      description: 'Jump 8 times in one run.',
      goal: ChallengeGoal.jumps,
      target: 8,
      reward: 25,
    ),
    (
      id: 'daily_score_5',
      title: 'Warm-up',
      description: 'Clear 5 blocks in one run.',
      goal: ChallengeGoal.score,
      target: 5,
      reward: 20,
    ),
  ];
}

class PlayerProgress {
  const PlayerProgress({
    this.coins = 0,
    this.bestScore = 0,
    this.bestDistanceMeters = 0,
    this.equippedSkinId = 'ember',
    this.unlockedSkinIds = const ['ember'],
    this.equippedTrailId = 'trail_none',
    this.equippedEffectId = 'effect_spark',
    this.equippedObstacleId = 'obstacle_classic',
    this.equippedWorldId = 'world_midnight',
    this.equippedHatId = 'hat_none',
    this.equippedCharacterId = 'character_bloop',
    this.unlockedCosmeticIds = const [
      'trail_none',
      'effect_spark',
      'obstacle_classic',
      'world_midnight',
      'hat_none',
      'character_bloop',
    ],
    this.totalRuns = 0,
    this.totalJumps = 0,
    this.unlockedAchievementIds = const [],
    this.lastDailyChallengeDate,
    this.currentStreak = 0,
    this.longestStreak = 0,
    this.rewardedStreakMilestones = const [],
  });

  final int coins;
  final int bestScore;
  final int bestDistanceMeters;
  final String equippedSkinId;
  final List<String> unlockedSkinIds;
  final String equippedTrailId;
  final String equippedEffectId;
  final String equippedObstacleId;
  final String equippedWorldId;
  final String equippedHatId;
  final String equippedCharacterId;
  final List<String> unlockedCosmeticIds;
  final int totalRuns;
  final int totalJumps;
  final List<String> unlockedAchievementIds;
  final String? lastDailyChallengeDate;
  final int currentStreak;
  final int longestStreak;
  final List<int> rewardedStreakMilestones;

  PlayerSkin get equippedSkin => PlayerSkin.byId(equippedSkinId);

  int activeStreakOn(DateTime date) {
    final lastDate = lastDailyChallengeDate;
    if (lastDate == null || currentStreak == 0) return 0;
    final parsed = DateTime.tryParse(lastDate);
    if (parsed == null) return 0;
    final today = DateTime.utc(date.year, date.month, date.day);
    final completed = DateTime.utc(parsed.year, parsed.month, parsed.day);
    final daysSince = today.difference(completed).inDays;
    return daysSince >= 0 && daysSince <= 1 ? currentStreak : 0;
  }

  String equippedIdFor(CosmeticCategory category) => switch (category) {
    CosmeticCategory.trail => equippedTrailId,
    CosmeticCategory.effect => equippedEffectId,
    CosmeticCategory.obstacle => equippedObstacleId,
    CosmeticCategory.world => equippedWorldId,
    CosmeticCategory.hat => equippedHatId,
    CosmeticCategory.character => equippedCharacterId,
  };

  Map<String, Object?> toJson() => {
    'coins': coins,
    'bestScore': bestScore,
    'bestDistanceMeters': bestDistanceMeters,
    'equippedSkinId': equippedSkinId,
    'unlockedSkinIds': unlockedSkinIds,
    'equippedTrailId': equippedTrailId,
    'equippedEffectId': equippedEffectId,
    'equippedObstacleId': equippedObstacleId,
    'equippedWorldId': equippedWorldId,
    'equippedHatId': equippedHatId,
    'equippedCharacterId': equippedCharacterId,
    'unlockedCosmeticIds': unlockedCosmeticIds,
    'totalRuns': totalRuns,
    'totalJumps': totalJumps,
    'unlockedAchievementIds': unlockedAchievementIds,
    'lastDailyChallengeDate': lastDailyChallengeDate,
    'currentStreak': currentStreak,
    'longestStreak': longestStreak,
    'rewardedStreakMilestones': rewardedStreakMilestones,
  };

  factory PlayerProgress.fromJson(Map<String, dynamic> json) {
    final coins = json['coins'];
    final bestScore = json['bestScore'];
    final bestDistanceMeters = ProgressStore._readNonNegativeInt(
      json['bestDistanceMeters'],
      0,
    );
    final equippedSkinId = json['equippedSkinId'];
    final unlockedSkinIds = json['unlockedSkinIds'];
    if (coins is! int ||
        bestScore is! int ||
        equippedSkinId is! String ||
        unlockedSkinIds is! List ||
        unlockedSkinIds.any((id) => id is! String)) {
      throw const FormatException('Saved progress has an invalid format.');
    }

    final unlockedSkins = unlockedSkinIds.cast<String>();
    final unlockedCosmetics = {
      ...ProgressStore._readStringList(json['unlockedCosmeticIds'], const [
        'trail_none',
        'effect_spark',
        'obstacle_classic',
        'world_midnight',
      ]),
      'hat_none',
      'character_bloop',
    }.toList(growable: false);
    final equipped = {
      CosmeticCategory.trail: ProgressStore._readString(
        json['equippedTrailId'],
        'trail_none',
      ),
      CosmeticCategory.effect: ProgressStore._readString(
        json['equippedEffectId'],
        'effect_spark',
      ),
      CosmeticCategory.obstacle: ProgressStore._readString(
        json['equippedObstacleId'],
        'obstacle_classic',
      ),
      CosmeticCategory.world: ProgressStore._readString(
        json['equippedWorldId'],
        'world_midnight',
      ),
      CosmeticCategory.hat: ProgressStore._readString(
        json['equippedHatId'],
        'hat_none',
      ),
      CosmeticCategory.character: ProgressStore._readString(
        json['equippedCharacterId'],
        'character_bloop',
      ),
    };
    final totalRuns = ProgressStore._readNonNegativeInt(json['totalRuns'], 0);
    final totalJumps = ProgressStore._readNonNegativeInt(json['totalJumps'], 0);
    final unlockedAchievements = ProgressStore._readStringList(
      json['unlockedAchievementIds'],
      const [],
    );
    final dailyDate = json['lastDailyChallengeDate'];
    final currentStreak = ProgressStore._readNonNegativeInt(
      json['currentStreak'],
      0,
    );
    final longestStreak = ProgressStore._readNonNegativeInt(
      json['longestStreak'],
      currentStreak,
    );
    final rewardedStreakMilestones = ProgressStore._readIntList(
      json['rewardedStreakMilestones'],
      const [],
    );

    if (coins < 0 ||
        bestScore < 0 ||
        bestDistanceMeters < 0 ||
        totalRuns < 0 ||
        totalJumps < 0 ||
        longestStreak < currentStreak ||
        rewardedStreakMilestones.any(
          (milestone) => !ProgressStore.isStreakMilestone(milestone),
        ) ||
        dailyDate != null && dailyDate is! String ||
        !PlayerSkin.all.any((skin) => skin.id == equippedSkinId) ||
        unlockedSkins.any(
          (id) => !PlayerSkin.all.any((skin) => skin.id == id),
        ) ||
        !unlockedSkins.contains(equippedSkinId) ||
        !unlockedSkins.contains('ember') ||
        unlockedCosmetics.any((id) => CosmeticItem.tryById(id) == null) ||
        equipped.entries.any(
          (entry) =>
              !unlockedCosmetics.contains(entry.value) ||
              CosmeticItem.byId(entry.value).category != entry.key,
        ) ||
        unlockedAchievements.any(
          (id) => !Achievement.all.any((achievement) => achievement.id == id),
        )) {
      throw const FormatException('Saved progress contains invalid values.');
    }

    return PlayerProgress(
      coins: coins,
      bestScore: bestScore,
      bestDistanceMeters: bestDistanceMeters,
      equippedSkinId: equippedSkinId,
      unlockedSkinIds: List.unmodifiable(unlockedSkins),
      equippedTrailId: equipped[CosmeticCategory.trail]!,
      equippedEffectId: equipped[CosmeticCategory.effect]!,
      equippedObstacleId: equipped[CosmeticCategory.obstacle]!,
      equippedWorldId: equipped[CosmeticCategory.world]!,
      equippedHatId: equipped[CosmeticCategory.hat]!,
      equippedCharacterId: equipped[CosmeticCategory.character]!,
      unlockedCosmeticIds: List.unmodifiable(unlockedCosmetics),
      totalRuns: totalRuns,
      totalJumps: totalJumps,
      unlockedAchievementIds: List.unmodifiable(unlockedAchievements),
      lastDailyChallengeDate: dailyDate as String?,
      currentStreak: currentStreak,
      longestStreak: longestStreak,
      rewardedStreakMilestones: List.unmodifiable(rewardedStreakMilestones),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PlayerProgress &&
          coins == other.coins &&
          bestScore == other.bestScore &&
          bestDistanceMeters == other.bestDistanceMeters &&
          equippedSkinId == other.equippedSkinId &&
          listEquals(unlockedSkinIds, other.unlockedSkinIds) &&
          equippedTrailId == other.equippedTrailId &&
          equippedEffectId == other.equippedEffectId &&
          equippedObstacleId == other.equippedObstacleId &&
          equippedWorldId == other.equippedWorldId &&
          equippedHatId == other.equippedHatId &&
          equippedCharacterId == other.equippedCharacterId &&
          listEquals(unlockedCosmeticIds, other.unlockedCosmeticIds) &&
          totalRuns == other.totalRuns &&
          totalJumps == other.totalJumps &&
          listEquals(unlockedAchievementIds, other.unlockedAchievementIds) &&
          lastDailyChallengeDate == other.lastDailyChallengeDate &&
          currentStreak == other.currentStreak &&
          longestStreak == other.longestStreak &&
          listEquals(rewardedStreakMilestones, other.rewardedStreakMilestones);

  @override
  int get hashCode => Object.hash(
    coins,
    bestScore,
    bestDistanceMeters,
    equippedSkinId,
    Object.hashAll(unlockedSkinIds),
    equippedTrailId,
    equippedEffectId,
    equippedObstacleId,
    equippedWorldId,
    equippedHatId,
    equippedCharacterId,
    Object.hashAll(unlockedCosmeticIds),
    totalRuns,
    totalJumps,
    Object.hashAll(unlockedAchievementIds),
    lastDailyChallengeDate,
    currentStreak,
    longestStreak,
    Object.hashAll(rewardedStreakMilestones),
  );
}

class RunProgressResult {
  const RunProgressResult({
    required this.progress,
    required this.earnedAchievements,
    required this.dailyChallengeCompleted,
    required this.coinsEarned,
    required this.streakMilestone,
  });

  final PlayerProgress progress;
  final List<Achievement> earnedAchievements;
  final bool dailyChallengeCompleted;
  final int coinsEarned;
  final int? streakMilestone;
}

class ProgressStore {
  static const _progressKey = 'one_more.progress.v1';
  static const Map<int, int> _initialStreakMilestoneRewards = {
    3: 15,
    7: 35,
    14: 75,
  };

  static bool isStreakMilestone(int days) =>
      days == 3 ||
      days == 7 ||
      days == 14 ||
      (days > 14 && days % 7 == 0) ||
      hasStreakCosmeticReward(days);

  static bool hasStreakCosmeticReward(int days) => days >= 50 && days % 50 == 0;

  static int streakRewardFor(int days) {
    if (!isStreakMilestone(days)) {
      throw ArgumentError.value(days, 'days', 'Not a streak milestone.');
    }
    return _initialStreakMilestoneRewards[days] ?? 75 + (days - 14) ~/ 7 * 15;
  }

  static int nextStreakMilestone(int longestStreak) {
    final nextWeeklyMilestone =
        longestStreak < 3
            ? 3
            : longestStreak < 7
            ? 7
            : longestStreak < 14
            ? 14
            : (longestStreak ~/ 7 + 1) * 7;
    final nextCosmeticMilestone = nextStreakCosmeticMilestone(longestStreak);
    return nextWeeklyMilestone < nextCosmeticMilestone
        ? nextWeeklyMilestone
        : nextCosmeticMilestone;
  }

  static int nextStreakCosmeticMilestone(int longestStreak) =>
      (longestStreak ~/ 50 + 1) * 50;

  static String streakCosmeticId(int days) {
    if (!hasStreakCosmeticReward(days)) {
      throw ArgumentError.value(days, 'days', 'Not a cosmetic milestone.');
    }
    return 'streak_trail_$days';
  }

  static Future<PlayerProgress> load() async {
    final preferences = await SharedPreferences.getInstance();
    final stored = preferences.getString(_progressKey);
    if (stored == null) return const PlayerProgress();

    final decoded = jsonDecode(stored);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Saved progress has an invalid format.');
    }
    return PlayerProgress.fromJson(decoded);
  }

  static Future<RunProgressResult> completeRun(
    PlayerProgress progress,
    int score, {
    int distanceMeters = 0,
    int jumps = 0,
    int pickupCoins = 0,
    bool doubleRunCoins = false,
    required DailyChallenge challenge,
  }) async {
    if (score < 0) throw ArgumentError.value(score, 'score');
    if (distanceMeters < 0) {
      throw ArgumentError.value(distanceMeters, 'distanceMeters');
    }
    if (jumps < 0) throw ArgumentError.value(jumps, 'jumps');
    if (pickupCoins < 0) throw ArgumentError.value(pickupCoins, 'pickupCoins');
    final earnedAchievements = Achievement.all
        .where(
          (achievement) =>
              !progress.unlockedAchievementIds.contains(achievement.id) &&
              _achievementComplete(
                achievement.id,
                score,
                progress.totalRuns + 1,
                progress.totalJumps + jumps,
              ),
        )
        .toList(growable: false);
    final completedDaily =
        progress.lastDailyChallengeDate != challenge.dateKey &&
        challenge.isComplete(
          score: score,
          jumps: jumps,
          distanceMeters: distanceMeters,
        );
    final streak =
        completedDaily
            ? _streakForCompletion(progress, challenge.dateKey)
            : progress.currentStreak;
    final streakMilestone =
        completedDaily &&
                isStreakMilestone(streak) &&
                !progress.rewardedStreakMilestones.contains(streak)
            ? streak
            : null;
    final baseCoins = distanceMeters ~/ 30;
    final runCoins = (baseCoins + pickupCoins) * (doubleRunCoins ? 2 : 1);
    final achievementCoins = earnedAchievements.fold<int>(
      0,
      (total, achievement) => total + achievement.reward,
    );
    final dailyCoins = completedDaily ? challenge.reward : 0;
    final streakCoins =
        streakMilestone == null ? 0 : streakRewardFor(streakMilestone);
    final newlyUnlockedStreakCosmetic =
        streakMilestone != null && hasStreakCosmeticReward(streakMilestone)
            ? streakCosmeticId(streakMilestone)
            : null;
    final List<String> unlockedCosmetics =
        newlyUnlockedStreakCosmetic == null ||
                progress.unlockedCosmeticIds.contains(
                  newlyUnlockedStreakCosmetic,
                )
            ? progress.unlockedCosmeticIds
            : List.unmodifiable([
              ...progress.unlockedCosmeticIds,
              newlyUnlockedStreakCosmetic,
            ]);
    final updated = PlayerProgress(
      coins:
          progress.coins +
          runCoins +
          achievementCoins +
          dailyCoins +
          streakCoins,
      bestScore: score > progress.bestScore ? score : progress.bestScore,
      bestDistanceMeters:
          distanceMeters > progress.bestDistanceMeters
              ? distanceMeters
              : progress.bestDistanceMeters,
      equippedSkinId: progress.equippedSkinId,
      unlockedSkinIds: progress.unlockedSkinIds,
      equippedTrailId: progress.equippedTrailId,
      equippedEffectId: progress.equippedEffectId,
      equippedObstacleId: progress.equippedObstacleId,
      equippedWorldId: progress.equippedWorldId,
      equippedHatId: progress.equippedHatId,
      equippedCharacterId: progress.equippedCharacterId,
      unlockedCosmeticIds: unlockedCosmetics,
      totalRuns: progress.totalRuns + 1,
      totalJumps: progress.totalJumps + jumps,
      unlockedAchievementIds: List.unmodifiable([
        ...progress.unlockedAchievementIds,
        ...earnedAchievements.map((achievement) => achievement.id),
      ]),
      lastDailyChallengeDate:
          completedDaily ? challenge.dateKey : progress.lastDailyChallengeDate,
      currentStreak: streak,
      longestStreak:
          streak > progress.longestStreak ? streak : progress.longestStreak,
      rewardedStreakMilestones:
          streakMilestone == null
              ? progress.rewardedStreakMilestones
              : List.unmodifiable([
                ...progress.rewardedStreakMilestones,
                streakMilestone,
              ]),
    );
    await _save(updated);
    return RunProgressResult(
      progress: updated,
      earnedAchievements: earnedAchievements,
      dailyChallengeCompleted: completedDaily,
      coinsEarned: runCoins + achievementCoins + dailyCoins + streakCoins,
      streakMilestone: streakMilestone,
    );
  }

  static int _streakForCompletion(PlayerProgress progress, String dateKey) {
    final previousDate = progress.lastDailyChallengeDate;
    if (previousDate == null) return 1;
    final previousDay = DateTime.tryParse(previousDate);
    final completedDay = DateTime.tryParse(dateKey);
    if (previousDay == null || completedDay == null) return 1;
    final dayGap =
        DateTime.utc(completedDay.year, completedDay.month, completedDay.day)
            .difference(
              DateTime.utc(
                previousDay.year,
                previousDay.month,
                previousDay.day,
              ),
            )
            .inDays;
    if (dayGap == 1) return progress.currentStreak + 1;
    if (dayGap <= 0) return progress.currentStreak;
    return 1;
  }

  static bool _achievementComplete(
    String id,
    int score,
    int totalRuns,
    int totalJumps,
  ) => switch (id) {
    'first_run' => totalRuns >= 1,
    'score_10' => score >= 10,
    'jump_25' => totalJumps >= 25,
    'score_25' => score >= 25,
    _ => false,
  };

  static Future<PlayerProgress> buyOrEquip(
    PlayerProgress progress,
    String skinId,
  ) async {
    final skin = PlayerSkin.byId(skinId);
    final unlocked = progress.unlockedSkinIds.contains(skinId);
    if (!unlocked && progress.coins < skin.price) {
      throw StateError('You need ${skin.price - progress.coins} more coins.');
    }

    final updated = PlayerProgress(
      coins: unlocked ? progress.coins : progress.coins - skin.price,
      bestScore: progress.bestScore,
      bestDistanceMeters: progress.bestDistanceMeters,
      equippedSkinId: skinId,
      unlockedSkinIds:
          unlocked
              ? progress.unlockedSkinIds
              : List.unmodifiable([...progress.unlockedSkinIds, skinId]),
      equippedTrailId: progress.equippedTrailId,
      equippedEffectId: progress.equippedEffectId,
      equippedObstacleId: progress.equippedObstacleId,
      equippedWorldId: progress.equippedWorldId,
      equippedHatId: progress.equippedHatId,
      equippedCharacterId: progress.equippedCharacterId,
      unlockedCosmeticIds: progress.unlockedCosmeticIds,
      totalRuns: progress.totalRuns,
      totalJumps: progress.totalJumps,
      unlockedAchievementIds: progress.unlockedAchievementIds,
      lastDailyChallengeDate: progress.lastDailyChallengeDate,
      currentStreak: progress.currentStreak,
      longestStreak: progress.longestStreak,
      rewardedStreakMilestones: progress.rewardedStreakMilestones,
    );
    await _save(updated);
    return updated;
  }

  static Future<PlayerProgress> buyOrEquipCosmetic(
    PlayerProgress progress,
    String cosmeticId,
  ) async {
    final cosmetic = CosmeticItem.byId(cosmeticId);
    final unlocked = progress.unlockedCosmeticIds.contains(cosmeticId);
    if (!unlocked && cosmetic.streakDays > 0) {
      throw StateError(
        'Reach a ${cosmetic.streakDays}-day streak to unlock this reward.',
      );
    }
    if (!unlocked && progress.coins < cosmetic.price) {
      throw StateError(
        'You need ${cosmetic.price - progress.coins} more coins.',
      );
    }

    final equipped = {
      CosmeticCategory.trail: progress.equippedTrailId,
      CosmeticCategory.effect: progress.equippedEffectId,
      CosmeticCategory.obstacle: progress.equippedObstacleId,
      CosmeticCategory.world: progress.equippedWorldId,
      CosmeticCategory.hat: progress.equippedHatId,
      CosmeticCategory.character: progress.equippedCharacterId,
    }..[cosmetic.category] = cosmetic.id;
    final updated = PlayerProgress(
      coins: unlocked ? progress.coins : progress.coins - cosmetic.price,
      bestScore: progress.bestScore,
      bestDistanceMeters: progress.bestDistanceMeters,
      equippedSkinId: progress.equippedSkinId,
      unlockedSkinIds: progress.unlockedSkinIds,
      equippedTrailId: equipped[CosmeticCategory.trail]!,
      equippedEffectId: equipped[CosmeticCategory.effect]!,
      equippedObstacleId: equipped[CosmeticCategory.obstacle]!,
      equippedWorldId: equipped[CosmeticCategory.world]!,
      equippedHatId: equipped[CosmeticCategory.hat]!,
      equippedCharacterId: equipped[CosmeticCategory.character]!,
      unlockedCosmeticIds:
          unlocked
              ? progress.unlockedCosmeticIds
              : List.unmodifiable([
                ...progress.unlockedCosmeticIds,
                cosmeticId,
              ]),
      totalRuns: progress.totalRuns,
      totalJumps: progress.totalJumps,
      unlockedAchievementIds: progress.unlockedAchievementIds,
      lastDailyChallengeDate: progress.lastDailyChallengeDate,
      currentStreak: progress.currentStreak,
      longestStreak: progress.longestStreak,
      rewardedStreakMilestones: progress.rewardedStreakMilestones,
    );
    await _save(updated);
    return updated;
  }

  static int _readNonNegativeInt(Object? value, int fallback) {
    if (value == null) return fallback;
    if (value is! int || value < 0) {
      throw const FormatException('Saved progress has an invalid number.');
    }
    return value;
  }

  static String _readString(Object? value, String fallback) {
    if (value == null) return fallback;
    if (value is! String) {
      throw const FormatException('Saved progress has an invalid string.');
    }
    return value;
  }

  static List<String> _readStringList(Object? value, List<String> fallback) {
    if (value == null) return List.unmodifiable(fallback);
    if (value is! List || value.any((item) => item is! String)) {
      throw const FormatException('Saved progress has an invalid list.');
    }
    return List.unmodifiable(value.cast<String>());
  }

  static List<int> _readIntList(Object? value, List<int> fallback) {
    if (value == null) return List.unmodifiable(fallback);
    if (value is! List || value.any((item) => item is! int || item < 0)) {
      throw const FormatException('Saved progress has an invalid list.');
    }
    return List.unmodifiable(value.cast<int>());
  }

  static Future<void> _save(PlayerProgress progress) async {
    final preferences = await SharedPreferences.getInstance();
    final saved = await preferences.setString(
      _progressKey,
      jsonEncode(progress.toJson()),
    );
    if (!saved) throw StateError('Could not save player progress.');
  }
}
