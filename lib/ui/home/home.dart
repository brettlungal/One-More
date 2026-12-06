import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../services/ads_service.dart';
import '../game/game.dart';
import 'progress_store.dart';
import 'widgets/pulse.dart';

class Home extends StatefulWidget {
  const Home({super.key});

  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  late Future<PlayerProgress> _progressFuture;

  @override
  void initState() {
    super.initState();
    _progressFuture = ProgressStore.load();
  }

  Future<void> _play(
    PlayerProgress progress,
    DailyChallenge challenge,
    RunSetup setup,
  ) async {
    final result = await Navigator.of(context).push<RunResult>(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 350),
        pageBuilder:
            (context, animation, secondaryAnimation) => Game(
              progress: progress,
              challenge: challenge,
              contract: setup.contract,
              mode: setup.mode,
            ),
        transitionsBuilder:
            (context, animation, secondaryAnimation, child) =>
                FadeTransition(opacity: animation, child: child),
      ),
    );
    if (!mounted || result == null) return;

    try {
      final current = await _progressFuture;
      final outcome = await ProgressStore.completeRun(
        current,
        result.score,
        jumps: result.jumps,
        perfectJumps: result.perfectJumps,
        powerupsCollected: result.powerupsCollected,
        pickupCoins: result.pickupCoins,
        doubleRunCoins: result.doubleRunCoins,
        contract: result.contract,
        challenge: challenge,
      );
      if (mounted) {
        setState(() {
          _progressFuture = Future.value(outcome.progress);
        });
        final milestone = outcome.streakMilestone;
        if (outcome.dailyChallengeCompleted) {
          HapticFeedback.heavyImpact();
          await _showStreakCelebration(
            outcome.progress,
            challenge,
            milestone: milestone,
          );
          if (!mounted) return;
        }
        if (AdsService.shouldShowInterstitialAfterRun(
          outcome.progress.totalRuns,
        )) {
          await AdsService.instance.showInterstitialAd();
          if (!mounted) return;
        }
        final streakCosmetic =
            milestone != null &&
                    ProgressStore.hasStreakCosmeticReward(milestone)
                ? CosmeticItem.byId(ProgressStore.streakCosmeticId(milestone))
                : null;
        if (outcome.earnedAchievements.isNotEmpty) {
          final titles = outcome.earnedAchievements
              .map((achievement) => achievement.title)
              .join(', ');
          final achievementCoins = outcome.earnedAchievements.fold<int>(
            0,
            (total, achievement) => total + achievement.reward,
          );
          final notices = [
            'Achievement unlocked: $titles (+$achievementCoins coins)',
            if (outcome.contractCompleted)
              '${result.contract.title} complete (+${result.contract.reward} coins)',
            if (result.pickupCoins > 0)
              'Pickups collected (+${result.pickupCoins} coins)',
            if (milestone != null)
              'Streak milestone $milestone days · '
                  '+${ProgressStore.streakRewardFor(milestone)} coins'
                  '${streakCosmetic == null ? '' : ' · ${streakCosmetic.name} unlocked'}',
          ];
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(notices.join(' · ')),
              backgroundColor: const Color(0xFF315C55),
            ),
          );
        } else if (outcome.contractCompleted || result.pickupCoins > 0) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                [
                  if (outcome.contractCompleted)
                    '${result.contract.title} complete '
                        '(+${result.contract.reward} coins)',
                  if (result.pickupCoins > 0)
                    'Pickups collected (+${result.pickupCoins} coins)',
                ].join(' · '),
              ),
              backgroundColor: const Color(0xFF315C55),
            ),
          );
        }
      }
    } on Object catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not save your run: $error'),
          backgroundColor: const Color(0xFF9E3D49),
        ),
      );
    }
  }

  Future<void> _showStreakCelebration(
    PlayerProgress progress,
    DailyChallenge challenge, {
    required int? milestone,
  }) => showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder:
        (context) => StreakCelebrationDialog(
          streak: progress.currentStreak,
          reward: challenge.reward,
          milestoneReward:
              milestone == null ? 0 : ProgressStore.streakRewardFor(milestone),
          cosmetic:
              milestone != null &&
                      ProgressStore.hasStreakCosmeticReward(milestone)
                  ? CosmeticItem.byId(ProgressStore.streakCosmeticId(milestone))
                  : null,
        ),
  );

  Future<void> _chooseContractAndPlay(
    PlayerProgress progress,
    DailyChallenge challenge,
  ) async {
    final setup = await showModalBottomSheet<RunSetup>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (context) => const _RunContractSheet(),
    );
    if (!mounted || setup == null) return;
    await _play(progress, challenge, setup);
  }

  Future<void> _openShop(PlayerProgress progress) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder:
          (context) => _SkinShop(
            progress: progress,
            onProgressChanged: (updated) {
              if (mounted) {
                setState(() {
                  _progressFuture = Future.value(updated);
                });
              }
            },
          ),
    );
  }

  Future<void> _openCollection(
    PlayerProgress progress,
    DailyChallenge challenge,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder:
          (context) =>
              _CollectionSheet(progress: progress, challenge: challenge),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFF0A0F1D),
    body: FutureBuilder<PlayerProgress>(
      future: _progressFuture,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _ProgressError(
            error: snapshot.error!,
            onRetry:
                () => setState(() {
                  _progressFuture = ProgressStore.load();
                }),
          );
        }
        if (!snapshot.hasData) {
          return const Center(
            child: CircularProgressIndicator(color: Color(0xFFFFC857)),
          );
        }

        final progress = snapshot.data!;
        final challenge = DailyChallenge.forDate(DateTime.now());
        final challengeComplete =
            progress.lastDailyChallengeDate == challenge.dateKey;
        return SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final compact = constraints.maxHeight < 760;
              return SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  20,
                  compact ? 8 : 14,
                  20,
                  compact ? 10 : 18,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 520),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _HomeHeader(
                          coins: progress.coins,
                          onShop: () => _openShop(progress),
                        ),
                        SizedBox(height: compact ? 5 : 12),
                        Text(
                          'ONE MORE.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: compact ? 40 : 54,
                            fontWeight: FontWeight.w900,
                            height: 1,
                            letterSpacing: -2,
                          ),
                        ),
                        SizedBox(height: compact ? 2 : 6),
                        Pulse(
                          isAnimating: true,
                          color: progress.equippedSkin.color,
                          size: compact ? 86 : 132,
                        ),
                        const SizedBox(height: 4),
                        _RecordCard(
                          bestScore: progress.bestScore,
                          skin: progress.equippedSkin,
                          unlockedCount: progress.unlockedSkinIds.length,
                          compact: compact,
                        ),
                        SizedBox(height: compact ? 8 : 12),
                        _HomeStreakCard(
                          current: progress.activeStreakOn(DateTime.now()),
                          best: progress.longestStreak,
                          nextMilestone: ProgressStore.nextStreakMilestone(
                            progress.longestStreak,
                          ),
                        ),
                        SizedBox(height: compact ? 8 : 12),
                        _DailyChallengeCard(
                          challenge: challenge,
                          isComplete: challengeComplete,
                          compact: compact,
                          onCollection:
                              () => _openCollection(progress, challenge),
                        ),
                        SizedBox(height: compact ? 8 : 12),
                        FilledButton(
                          onPressed:
                              () => _chooseContractAndPlay(progress, challenge),
                          style: FilledButton.styleFrom(
                            backgroundColor: progress.equippedSkin.color,
                            foregroundColor: const Color(0xFF111421),
                            padding: EdgeInsets.symmetric(
                              vertical: compact ? 12 : 16,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          child: const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.play_arrow_rounded, size: 23),
                              SizedBox(width: 8),
                              Text(
                                'PLAY',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 2,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () => _openShop(progress),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: Colors.white,
                                  side: const BorderSide(
                                    color: Color(0xFF34415A),
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 10,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(13),
                                  ),
                                ),
                                icon: const Icon(
                                  Icons.palette_outlined,
                                  size: 16,
                                ),
                                label: const Text(
                                  'CUSTOMIZE',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed:
                                    () => _openCollection(progress, challenge),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: const Color(0xFFFFC857),
                                  side: const BorderSide(
                                    color: Color(0xFF34415A),
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 10,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(13),
                                  ),
                                ),
                                icon: const Icon(
                                  Icons.collections_bookmark_rounded,
                                  size: 16,
                                ),
                                label: Text(
                                  'COLLECTION  ${progress.unlockedAchievementIds.length}/${Achievement.all.length}',
                                  style: const TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        );
      },
    ),
  );
}

class _HomeStreakCard extends StatelessWidget {
  const _HomeStreakCard({
    required this.current,
    required this.best,
    required this.nextMilestone,
  });

  final int current;
  final int best;
  final int nextMilestone;

  @override
  Widget build(BuildContext context) => Container(
    key: const ValueKey('home-streak-card'),
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        colors: [Color(0xFF3B2630), Color(0xFF211F31)],
      ),
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: const Color(0xFFFF8A4C).withValues(alpha: 0.6)),
      boxShadow: const [
        BoxShadow(
          color: Color(0x221E0E10),
          blurRadius: 16,
          offset: Offset(0, 5),
        ),
      ],
    ),
    child: Row(
      children: [
        const Icon(
          Icons.local_fire_department_rounded,
          color: Color(0xFFFF8A4C),
          size: 38,
        ),
        const SizedBox(width: 8),
        Text(
          '$current',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 38,
            height: 1,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'DAY STREAK',
                style: TextStyle(
                  color: Color(0xFFFFC857),
                  fontSize: 12,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.4,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                current == 0
                    ? 'Complete today’s challenge to begin'
                    : 'Best $best days  ·  next reward $nextMilestone',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Color(0xFFADB7CA), fontSize: 10),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class StreakCelebrationDialog extends StatelessWidget {
  const StreakCelebrationDialog({
    super.key,
    required this.streak,
    required this.reward,
    required this.milestoneReward,
    required this.cosmetic,
  });

  final int streak;
  final int reward;
  final int milestoneReward;
  final CosmeticItem? cosmetic;

  @override
  Widget build(BuildContext context) => Dialog(
    backgroundColor: Colors.transparent,
    child: TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.65, end: 1),
      duration: const Duration(milliseconds: 650),
      curve: Curves.elasticOut,
      builder:
          (context, scale, child) =>
              Transform.scale(scale: scale, child: child),
      child: Container(
        padding: const EdgeInsets.fromLTRB(26, 30, 26, 24),
        decoration: BoxDecoration(
          color: const Color(0xFF151D30),
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: const Color(0xFFFF8A4C), width: 1.5),
          boxShadow: const [
            BoxShadow(
              color: Color(0x55FF8A4C),
              blurRadius: 28,
              spreadRadius: 2,
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.6, end: 1),
              duration: const Duration(milliseconds: 900),
              curve: Curves.easeOutBack,
              builder:
                  (context, value, child) =>
                      Transform.scale(scale: value, child: child),
              child: const Icon(
                Icons.local_fire_department_rounded,
                key: ValueKey('streak-celebration-flame'),
                color: Color(0xFFFF8A4C),
                size: 78,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'STREAK EXTENDED!',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Color(0xFFFFC857),
                fontSize: 13,
                fontWeight: FontWeight.w900,
                letterSpacing: 2,
              ),
            ),
            const SizedBox(height: 2),
            TweenAnimationBuilder<int>(
              tween: IntTween(begin: streak > 0 ? streak - 1 : 0, end: streak),
              duration: const Duration(milliseconds: 850),
              curve: Curves.easeOutCubic,
              builder:
                  (context, value, child) => Text(
                    '$value',
                    key: const ValueKey('streak-celebration-count'),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 72,
                      height: 1,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
            ),
            const Text(
              'DAY STREAK',
              style: TextStyle(
                color: Color(0xFFFF8A4C),
                fontSize: 12,
                fontWeight: FontWeight.w900,
                letterSpacing: 3,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              '+$reward daily coins'
              '${milestoneReward > 0 ? ' · +$milestoneReward streak bonus' : ''}'
              '${cosmetic == null ? '' : ' · ${cosmetic!.name} unlocked'}',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Color(0xFFADB7CA),
                fontSize: 12,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 22),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => Navigator.of(context).pop(),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFFF8A4C),
                  foregroundColor: const Color(0xFF111421),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                child: const Text(
                  'LET’S GO',
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _DailyChallengeCard extends StatelessWidget {
  const _DailyChallengeCard({
    required this.challenge,
    required this.isComplete,
    required this.compact,
    required this.onCollection,
  });

  final DailyChallenge challenge;
  final bool isComplete;
  final bool compact;
  final VoidCallback onCollection;

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.all(compact ? 12 : 15),
    decoration: BoxDecoration(
      color: const Color(0xFF151D30),
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: const Color(0xFF34415A)),
    ),
    child: Row(
      children: [
        Container(
          width: compact ? 34 : 40,
          height: compact ? 34 : 40,
          decoration: BoxDecoration(
            color: const Color(0xFFFFC857).withValues(alpha: 0.13),
            borderRadius: BorderRadius.circular(13),
          ),
          child: Icon(
            isComplete ? Icons.check_rounded : Icons.today_rounded,
            color: const Color(0xFFFFC857),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isComplete ? 'DAILY CHALLENGE COMPLETE' : 'TODAY’S CHALLENGE',
                style: const TextStyle(
                  color: Color(0xFFFFC857),
                  fontSize: 9,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.1,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                challenge.title,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                isComplete
                    ? 'Complete · streak safe until tomorrow'
                    : challenge.description,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Color(0xFF9BA7C0), fontSize: 10),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            const Icon(
              Icons.monetization_on_rounded,
              color: Color(0xFFFFC857),
              size: 17,
            ),
            Text(
              isComplete ? 'DONE' : '+${challenge.reward}',
              style: const TextStyle(
                color: Color(0xFFFFC857),
                fontSize: 9,
                fontWeight: FontWeight.w900,
              ),
            ),
            TextButton(
              onPressed: onCollection,
              style: TextButton.styleFrom(
                padding: EdgeInsets.zero,
                minimumSize: const Size(40, 18),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                foregroundColor: const Color(0xFF9BA7C0),
              ),
              child: const Text(
                'DETAILS',
                style: TextStyle(fontSize: 8, letterSpacing: 0.8),
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

class _RunContractSheet extends StatefulWidget {
  const _RunContractSheet();

  @override
  State<_RunContractSheet> createState() => _RunContractSheetState();
}

class _RunContractSheetState extends State<_RunContractSheet> {
  RunMode _mode = RunMode.endless;

  @override
  Widget build(BuildContext context) => Container(
    constraints: BoxConstraints(
      maxHeight: MediaQuery.sizeOf(context).height * 0.8,
    ),
    decoration: const BoxDecoration(
      color: Color(0xFF111827),
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(22, 16, 22, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: const Color(0xFF48546A),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
          const SizedBox(height: 18),
          const Text(
            'CHOOSE YOUR RUN',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white,
              fontSize: 17,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Pick a mode, then take on a bonus objective.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Color(0xFF9BA7C0), fontSize: 12),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _RunModeTile(
                  mode: RunMode.endless,
                  isSelected: _mode == RunMode.endless,
                  onPressed: () => setState(() => _mode = RunMode.endless),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _RunModeTile(
                  mode: RunMode.sprint,
                  isSelected: _mode == RunMode.sprint,
                  onPressed: () => setState(() => _mode = RunMode.sprint),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          for (final contract in RunContract.all)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _RunContractTile(contract: contract, mode: _mode),
            ),
        ],
      ),
    ),
  );
}

class _RunContractTile extends StatelessWidget {
  const _RunContractTile({required this.contract, required this.mode});

  final RunContract contract;
  final RunMode mode;

  @override
  Widget build(BuildContext context) {
    final isPrecision = contract.goal == RunContractGoal.perfectJumps;
    final accent =
        isPrecision ? const Color(0xFFFFC857) : const Color(0xFF61DDF5);
    return Material(
      color: const Color(0xFF192238),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        key: ValueKey('contract-${contract.id}'),
        borderRadius: BorderRadius.circular(16),
        onTap:
            () => Navigator.of(
              context,
            ).pop(RunSetup(mode: mode, contract: contract)),
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Row(
            children: [
              Icon(
                isPrecision
                    ? Icons.center_focus_strong_rounded
                    : Icons.shield_rounded,
                color: accent,
                size: 25,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      contract.title.toUpperCase(),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.8,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      contract.description,
                      style: const TextStyle(
                        color: Color(0xFF9BA7C0),
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '+${contract.reward} COINS',
                style: TextStyle(
                  color: accent,
                  fontSize: 10,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RunModeTile extends StatelessWidget {
  const _RunModeTile({
    required this.mode,
    required this.isSelected,
    required this.onPressed,
  });

  final RunMode mode;
  final bool isSelected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final isSprint = mode == RunMode.sprint;
    final accent = isSprint ? const Color(0xFF61DDF5) : const Color(0xFFFFC857);
    return Material(
      color: const Color(0xFF192238),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        key: ValueKey('mode-${mode.name}'),
        borderRadius: BorderRadius.circular(14),
        onTap: onPressed,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isSelected ? accent : const Color(0xFF29344C),
            ),
          ),
          child: Column(
            children: [
              Icon(
                isSprint ? Icons.timer_rounded : Icons.all_inclusive_rounded,
                color: accent,
                size: 20,
              ),
              const SizedBox(height: 4),
              Text(
                isSprint ? '60-SECOND SPRINT' : 'ENDLESS',
                style: TextStyle(
                  color: isSelected ? accent : Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                isSprint ? 'Beat the clock' : 'Chase your record',
                style: const TextStyle(color: Color(0xFF9BA7C0), fontSize: 9),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CollectionSheet extends StatelessWidget {
  const _CollectionSheet({required this.progress, required this.challenge});

  final PlayerProgress progress;
  final DailyChallenge challenge;

  @override
  Widget build(BuildContext context) {
    final unlockedCosmetics =
        progress.unlockedSkinIds.length + progress.unlockedCosmeticIds.length;
    final activeStreak = progress.activeStreakOn(DateTime.now());
    final nextMilestone = ProgressStore.nextStreakMilestone(
      progress.longestStreak,
    );
    return Container(
      height: MediaQuery.sizeOf(context).height * 0.84,
      padding: const EdgeInsets.fromLTRB(22, 16, 22, 18),
      decoration: const BoxDecoration(
        color: Color(0xFF111827),
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: const Color(0xFF48546A),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'YOUR PROGRESS',
                      style: TextStyle(
                        color: Color(0xFF9BA7C0),
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.6,
                      ),
                    ),
                    SizedBox(height: 5),
                    Text(
                      'Collection',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 25,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ),
              _CoinBalance(coins: progress.coins),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            '$unlockedCosmetics cosmetics unlocked'
            '  ·  ${progress.totalRuns} runs'
            '  ·  ${progress.totalJumps} jumps',
            style: const TextStyle(color: Color(0xFF9BA7C0), fontSize: 11),
          ),
          const SizedBox(height: 16),
          Expanded(
            child: ListView(
              children: [
                _CollectionSection(
                  title: 'DAILY STREAK',
                  trailing: 'BEST ${progress.longestStreak} DAYS',
                  child: _StreakSummary(
                    current: activeStreak,
                    longest: progress.longestStreak,
                    nextMilestone: nextMilestone,
                  ),
                ),
                const SizedBox(height: 18),
                _CollectionSection(
                  title: 'DAILY CHALLENGE',
                  trailing:
                      progress.lastDailyChallengeDate == challenge.dateKey
                          ? 'COMPLETE'
                          : '+${challenge.reward} COINS',
                  child: _AchievementTile(
                    icon: Icons.today_rounded,
                    title: challenge.title,
                    description:
                        progress.lastDailyChallengeDate == challenge.dateKey
                            ? 'Completed today. Your streak is safe until tomorrow.'
                            : challenge.description,
                    color: const Color(0xFFFFC857),
                    isUnlocked:
                        progress.lastDailyChallengeDate == challenge.dateKey,
                    reward: challenge.reward,
                  ),
                ),
                const SizedBox(height: 18),
                _CollectionSection(
                  title: 'ACHIEVEMENTS',
                  trailing:
                      '${progress.unlockedAchievementIds.length}/${Achievement.all.length}',
                  child: Column(
                    children: [
                      for (final achievement in Achievement.all)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 9),
                          child: _AchievementTile(
                            icon: achievement.icon,
                            title: achievement.title,
                            description: achievement.description,
                            color: const Color(0xFFFFC857),
                            isUnlocked: progress.unlockedAchievementIds
                                .contains(achievement.id),
                            reward: achievement.reward,
                            progress: _achievementProgress(
                              achievement.id,
                              progress,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                _CollectionSection(
                  title: 'UNLOCKED COSMETICS',
                  trailing: '$unlockedCosmetics UNLOCKED',
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final skin in PlayerSkin.all)
                        if (progress.unlockedSkinIds.contains(skin.id))
                          _UnlockedChip(
                            name: skin.name,
                            color: skin.color,
                            icon: Icons.bolt_rounded,
                          ),
                      for (final cosmetic in CosmeticItem.all)
                        if (progress.unlockedCosmeticIds.contains(cosmetic.id))
                          _UnlockedChip(
                            name: cosmetic.name,
                            color: cosmetic.color,
                            icon: cosmetic.icon,
                          ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

String _achievementProgress(String id, PlayerProgress progress) {
  final (current, target) = switch (id) {
    'first_run' => (progress.totalRuns, 1),
    'score_10' => (progress.bestScore, 10),
    'jump_25' => (progress.totalJumps, 25),
    'score_25' => (progress.bestScore, 25),
    _ => (0, 1),
  };
  return '${current.clamp(0, target)}/$target';
}

class _StreakSummary extends StatelessWidget {
  const _StreakSummary({
    required this.current,
    required this.longest,
    required this.nextMilestone,
  });

  final int current;
  final int longest;
  final int? nextMilestone;

  @override
  Widget build(BuildContext context) {
    final milestone = nextMilestone;
    final reward =
        milestone == null ? null : ProgressStore.streakRewardFor(milestone);
    final cosmeticMilestone = ProgressStore.nextStreakCosmeticMilestone(
      longest,
    );
    final cosmetic =
        milestone != null && ProgressStore.hasStreakCosmeticReward(milestone)
            ? CosmeticItem.byId(ProgressStore.streakCosmeticId(milestone))
            : null;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF192238),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: const Color(0xFF3E3540)),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.local_fire_department_rounded,
            color: Color(0xFFFF8A4C),
            size: 28,
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$current ${current == 1 ? 'DAY' : 'DAYS'} · BEST $longest',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  current == 0
                      ? 'Complete today’s daily to build toward day $milestone.'
                      : milestone == null
                      ? 'You’ve unlocked every streak reward.'
                      : cosmetic == null
                      ? 'Next: $milestone days · +$reward coins · rare cosmetic at day $cosmeticMilestone'
                      : 'Next: $milestone days · +$reward coins · ${cosmetic.name}',
                  style: const TextStyle(
                    color: Color(0xFFADB7CA),
                    fontSize: 10,
                  ),
                ),
              ],
            ),
          ),
          if (current > 0)
            Text(
              '$current',
              style: const TextStyle(
                color: Color(0xFFFF8A4C),
                fontSize: 26,
                fontWeight: FontWeight.w900,
              ),
            ),
        ],
      ),
    );
  }
}

class _CollectionSection extends StatelessWidget {
  const _CollectionSection({
    required this.title,
    required this.trailing,
    required this.child,
  });

  final String title;
  final String trailing;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: Color(0xFFFFC857),
              fontSize: 10,
              fontWeight: FontWeight.w900,
              letterSpacing: 1.3,
            ),
          ),
          Text(
            trailing,
            style: const TextStyle(
              color: Color(0xFF9BA7C0),
              fontSize: 9,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
      const SizedBox(height: 10),
      child,
    ],
  );
}

class _AchievementTile extends StatelessWidget {
  const _AchievementTile({
    required this.icon,
    required this.title,
    required this.description,
    required this.color,
    required this.isUnlocked,
    required this.reward,
    this.progress,
  });

  final IconData icon;
  final String title;
  final String description;
  final Color color;
  final bool isUnlocked;
  final int reward;
  final String? progress;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: const Color(0xFF192238),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(
        color:
            isUnlocked
                ? color.withValues(alpha: 0.45)
                : const Color(0xFF29344C),
      ),
    ),
    child: Row(
      children: [
        Icon(
          isUnlocked ? icon : Icons.lock_outline_rounded,
          color: isUnlocked ? color : const Color(0xFF77839B),
          size: 21,
        ),
        const SizedBox(width: 11),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                description,
                style: const TextStyle(color: Color(0xFF9BA7C0), fontSize: 10),
              ),
              if (!isUnlocked && progress != null) ...[
                const SizedBox(height: 4),
                Text(
                  progress!,
                  style: const TextStyle(
                    color: Color(0xFFFFC857),
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(width: 8),
        Text(
          isUnlocked ? 'DONE' : '+$reward',
          style: TextStyle(
            color: isUnlocked ? color : const Color(0xFF9BA7C0),
            fontSize: 9,
            fontWeight: FontWeight.w900,
          ),
        ),
      ],
    ),
  );
}

class _UnlockedChip extends StatelessWidget {
  const _UnlockedChip({
    required this.name,
    required this.color,
    required this.icon,
  });

  final String name;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
    decoration: BoxDecoration(
      color: const Color(0xFF192238),
      borderRadius: BorderRadius.circular(30),
      border: Border.all(color: const Color(0xFF29344C)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 6),
        Text(
          name,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 10,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    ),
  );
}

class _HomeHeader extends StatelessWidget {
  const _HomeHeader({required this.coins, required this.onShop});

  final int coins;
  final VoidCallback onShop;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      const Row(
        children: [
          Icon(Icons.bolt_rounded, color: Color(0xFFFFC857), size: 22),
          SizedBox(width: 6),
          Text(
            'ONE MORE',
            style: TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w900,
              letterSpacing: 1.5,
            ),
          ),
        ],
      ),
      Row(
        children: [
          const _AdPrivacyOptionsButton(),
          TextButton.icon(
            onPressed: onShop,
            style: TextButton.styleFrom(
              foregroundColor: const Color(0xFFFFC857),
              backgroundColor: const Color(0xFF192238),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            ),
            icon: const Icon(Icons.monetization_on_rounded, size: 18),
            label: Text(
              '$coins',
              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14),
            ),
          ),
        ],
      ),
    ],
  );
}

class _AdPrivacyOptionsButton extends StatefulWidget {
  const _AdPrivacyOptionsButton();

  @override
  State<_AdPrivacyOptionsButton> createState() =>
      _AdPrivacyOptionsButtonState();
}

class _AdPrivacyOptionsButtonState extends State<_AdPrivacyOptionsButton> {
  Future<void> _openPrivacyOptions() async {
    try {
      await AdsService.instance.showPrivacyOptions();
    } on Object catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not open ad privacy options: $error')),
      );
    }
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
    valueListenable: AdsService.instance.privacyOptionsRequiredNotifier,
    builder:
        (context, isRequired, child) =>
            isRequired
                ? IconButton(
                  key: const ValueKey('ad-privacy-options'),
                  tooltip: 'Ad privacy options',
                  onPressed: _openPrivacyOptions,
                  icon: const Icon(
                    Icons.privacy_tip_outlined,
                    color: Color(0xFFADB7CA),
                    size: 20,
                  ),
                )
                : const SizedBox.shrink(),
  );
}

class _RecordCard extends StatelessWidget {
  const _RecordCard({
    required this.bestScore,
    required this.skin,
    required this.unlockedCount,
    required this.compact,
  });

  final int bestScore;
  final PlayerSkin skin;
  final int unlockedCount;
  final bool compact;

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.symmetric(
      horizontal: compact ? 10 : 18,
      vertical: compact ? 10 : 15,
    ),
    decoration: BoxDecoration(
      color: const Color(0xFF151D30),
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: const Color(0xFF29344C)),
    ),
    child: Row(
      children: [
        Expanded(
          child: _RecordValue(
            label: 'PERSONAL BEST',
            value: '$bestScore',
            icon: Icons.emoji_events_rounded,
            color: const Color(0xFFFFC857),
          ),
        ),
        Container(width: 1, height: 34, color: const Color(0xFF29344C)),
        Expanded(
          child: _RecordValue(
            label: 'YOUR LOOK',
            value: skin.name.toUpperCase(),
            icon: Icons.circle,
            color: skin.color,
          ),
        ),
        Container(width: 1, height: 34, color: const Color(0xFF29344C)),
        Expanded(
          child: _RecordValue(
            label: 'UNLOCKED',
            value: '$unlockedCount / ${PlayerSkin.all.length}',
            icon: Icons.palette_rounded,
            color: const Color(0xFF9BA7C0),
          ),
        ),
      ],
    ),
  );
}

class _RecordValue extends StatelessWidget {
  const _RecordValue({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 8),
    child: Column(
      children: [
        Icon(icon, size: 15, color: color),
        const SizedBox(height: 6),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 13,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Color(0xFF7E8AA3),
            fontSize: 7,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.5,
          ),
        ),
      ],
    ),
  );
}

class _ProgressError extends StatelessWidget {
  const _ProgressError({required this.error, required this.onRetry});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.cloud_off_rounded,
            color: Color(0xFFFF6574),
            size: 40,
          ),
          const SizedBox(height: 16),
          const Text(
            'Could not load your progress',
            style: TextStyle(
              color: Colors.white,
              fontSize: 19,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '$error',
            textAlign: TextAlign.center,
            style: const TextStyle(color: Color(0xFF9BA7C0)),
          ),
          const SizedBox(height: 18),
          FilledButton(onPressed: onRetry, child: const Text('TRY AGAIN')),
        ],
      ),
    ),
  );
}

class _SkinShop extends StatefulWidget {
  const _SkinShop({required this.progress, required this.onProgressChanged});

  final PlayerProgress progress;
  final ValueChanged<PlayerProgress> onProgressChanged;

  @override
  State<_SkinShop> createState() => _SkinShopState();
}

class _SkinShopState extends State<_SkinShop> {
  late PlayerProgress _progress = widget.progress;
  String? _savingId;
  int _selectedCategory = 0;

  Future<void> _select(
    String id,
    Future<PlayerProgress> Function() update,
  ) async {
    setState(() => _savingId = id);
    try {
      final updated = await update();
      if (!mounted) return;
      setState(() {
        _progress = updated;
        _savingId = null;
      });
      widget.onProgressChanged(updated);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => _savingId = null);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not update your look: $error'),
          backgroundColor: const Color(0xFF9E3D49),
        ),
      );
    }
  }

  List<Widget> _items() {
    if (_selectedCategory == 0) {
      return PlayerSkin.all.map((skin) {
        final unlocked = _progress.unlockedSkinIds.contains(skin.id);
        return _ShopItemTile(
          id: skin.id,
          name: skin.name,
          description:
              unlocked ? 'Player color · unlocked' : 'Player color · new look',
          color: skin.color,
          icon: Icons.bolt_rounded,
          price: skin.price,
          coins: _progress.coins,
          isUnlocked: unlocked,
          isEquipped: _progress.equippedSkinId == skin.id,
          isSaving: _savingId == skin.id,
          onPressed:
              () => _select(
                skin.id,
                () => ProgressStore.buyOrEquip(_progress, skin.id),
              ),
        );
      }).toList();
    }

    final category = CosmeticCategory.values[_selectedCategory - 1];
    final visibleIds = [
      ..._progress.unlockedCosmeticIds,
      ProgressStore.streakCosmeticId(
        ProgressStore.nextStreakCosmeticMilestone(_progress.longestStreak),
      ),
    ];
    return CosmeticItem.inCategoryWithIds(category, visibleIds)
        .where((item) => item.streakDays == 0 || visibleIds.contains(item.id))
        .map((item) {
          final unlocked = _progress.unlockedCosmeticIds.contains(item.id);
          return _ShopItemTile(
            id: item.id,
            name: item.name,
            description:
                item.streakDays > 0
                    ? '${item.description} · ${item.streakDays}-day streak'
                    : item.description,
            color: item.color,
            icon: item.icon,
            price: item.price,
            requiredStreak: item.streakDays,
            coins: _progress.coins,
            isUnlocked: unlocked,
            isEquipped: _progress.equippedIdFor(category) == item.id,
            isSaving: _savingId == item.id,
            onPressed:
                () => _select(
                  item.id,
                  () => ProgressStore.buyOrEquipCosmetic(_progress, item.id),
                ),
          );
        })
        .toList();
  }

  @override
  Widget build(BuildContext context) => Container(
    height: MediaQuery.sizeOf(context).height * 0.84,
    padding: const EdgeInsets.fromLTRB(22, 16, 22, 18),
    decoration: const BoxDecoration(
      color: Color(0xFF111827),
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    child: Column(
      children: [
        Container(
          width: 40,
          height: 4,
          decoration: BoxDecoration(
            color: const Color(0xFF48546A),
            borderRadius: BorderRadius.circular(4),
          ),
        ),
        const SizedBox(height: 20),
        Row(
          children: [
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'THE LOOKBOOK',
                    style: TextStyle(
                      color: Color(0xFF9BA7C0),
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.6,
                    ),
                  ),
                  SizedBox(height: 5),
                  Text(
                    'Make it yours',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 25,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            ),
            _CoinBalance(coins: _progress.coins),
          ],
        ),
        const SizedBox(height: 8),
        const Align(
          alignment: Alignment.centerLeft,
          child: Text(
            'Earn coins every run. Unlock colors, trails, effects, and worlds.',
            style: TextStyle(color: Color(0xFF9BA7C0), fontSize: 12),
          ),
        ),
        const SizedBox(height: 14),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (var index = 0; index < _shopCategories.length; index++)
                Padding(
                  padding: const EdgeInsets.only(right: 7),
                  child: ChoiceChip(
                    label: Text(_shopCategories[index]),
                    selected: _selectedCategory == index,
                    onSelected:
                        (_) => setState(() => _selectedCategory = index),
                    selectedColor: const Color(0xFFFFC857),
                    backgroundColor: const Color(0xFF192238),
                    labelStyle: TextStyle(
                      color:
                          _selectedCategory == index
                              ? const Color(0xFF111421)
                              : const Color(0xFFADB7CA),
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                    ),
                    side: BorderSide.none,
                    visualDensity: VisualDensity.compact,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Expanded(
          child: ListView.separated(
            itemCount: _items().length,
            separatorBuilder: (context, index) => const SizedBox(height: 10),
            itemBuilder: (context, index) => _items()[index],
          ),
        ),
      ],
    ),
  );
}

const _shopCategories = ['PLAYER', 'TRAILS', 'JUMP FX', 'BLOCKS', 'WORLDS'];

class _ShopItemTile extends StatelessWidget {
  const _ShopItemTile({
    required this.id,
    required this.name,
    required this.description,
    required this.color,
    required this.icon,
    required this.price,
    this.requiredStreak = 0,
    required this.coins,
    required this.isUnlocked,
    required this.isEquipped,
    required this.isSaving,
    required this.onPressed,
  });

  final String id;
  final String name;
  final String description;
  final Color color;
  final IconData icon;
  final int price;
  final int requiredStreak;
  final int coins;
  final bool isUnlocked;
  final bool isEquipped;
  final bool isSaving;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final canAfford = coins >= price;
    final actionLabel =
        isEquipped
            ? 'EQUIPPED'
            : isUnlocked
            ? 'EQUIP'
            : requiredStreak > 0
            ? '$requiredStreak-DAY STREAK'
            : canAfford
            ? '$price COINS'
            : 'NEED ${price - coins}';
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color:
            isEquipped
                ? color.withValues(alpha: 0.09)
                : const Color(0xFF192238),
        borderRadius: BorderRadius.circular(17),
        border: Border.all(
          color:
              isEquipped
                  ? color.withValues(alpha: 0.7)
                  : const Color(0xFF29344C),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.16),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  description,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF8A96AD),
                    fontSize: 10,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            height: 36,
            child: FilledButton(
              onPressed:
                  isEquipped ||
                          isSaving ||
                          (!isUnlocked && (requiredStreak > 0 || !canAfford))
                      ? null
                      : onPressed,
              style: FilledButton.styleFrom(
                backgroundColor: color,
                foregroundColor: const Color(0xFF111421),
                disabledBackgroundColor: const Color(0xFF29344C),
                disabledForegroundColor: const Color(0xFFADB7CA),
                padding: const EdgeInsets.symmetric(horizontal: 11),
              ),
              child:
                  isSaving
                      ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                      : Text(
                        actionLabel,
                        style: const TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.4,
                        ),
                      ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CoinBalance extends StatelessWidget {
  const _CoinBalance({required this.coins});

  final int coins;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    decoration: BoxDecoration(
      color: const Color(0xFF192238),
      borderRadius: BorderRadius.circular(30),
    ),
    child: Row(
      children: [
        const Icon(
          Icons.monetization_on_rounded,
          color: Color(0xFFFFC857),
          size: 18,
        ),
        const SizedBox(width: 5),
        Text(
          '$coins',
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w900,
          ),
        ),
      ],
    ),
  );
}
