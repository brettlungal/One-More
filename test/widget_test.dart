import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:one_more/main.dart';
import 'package:one_more/ui/game/game.dart';
import 'package:one_more/ui/game/widgets/world_backdrop.dart';
import 'package:one_more/ui/home/home.dart';
import 'package:one_more/ui/home/progress_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('home shows game and customization entry points', (tester) async {
    await tester.pumpWidget(const MyApp());
    await tester.pump();

    expect(find.text('ONE MORE.'), findsOneWidget);
    expect(find.text('PLAY'), findsOneWidget);
    expect(find.byKey(const ValueKey('home-streak-card')), findsOneWidget);
    expect(find.text('DAY STREAK'), findsOneWidget);
    expect(find.byIcon(Icons.monetization_on_rounded).first, findsOneWidget);
  });

  testWidgets('home fits primary content on a typical phone screen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MyApp());
    await tester.pump();

    final scrollable = tester.state<ScrollableState>(
      find
          .descendant(
            of: find.byType(SingleChildScrollView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(scrollable.position.maxScrollExtent, 0);
    expect(find.text('PLAY'), findsOneWidget);
    expect(find.textContaining('COLLECTION'), findsOneWidget);
  });

  testWidgets('streak celebration animates and celebrates the new streak', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder:
              (context) => Scaffold(
                body: Center(
                  child: TextButton(
                    onPressed:
                        () => showDialog<void>(
                          context: context,
                          builder:
                              (context) => const StreakCelebrationDialog(
                                streak: 8,
                                reward: 25,
                                milestoneReward: 0,
                                cosmetic: null,
                              ),
                        ),
                    child: const Text('OPEN'),
                  ),
                ),
              ),
        ),
      ),
    );

    await tester.tap(find.text('OPEN'));
    await tester.pump();
    expect(find.text('STREAK EXTENDED!'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('streak-celebration-flame')),
      findsOneWidget,
    );
    await tester.pump(const Duration(milliseconds: 900));
    expect(find.text('8'), findsOneWidget);
    await tester.tap(find.text('LET’S GO'));
    await tester.pumpAndSettle();
    expect(find.text('STREAK EXTENDED!'), findsNothing);
  });

  testWidgets('game renders the selected moving world painter', (tester) async {
    const painter = WorldBackdropPainter(
      worldId: 'world_arctic',
      elapsed: 3,
      speed: 300,
    );
    await tester.pumpWidget(
      const MaterialApp(
        home: SizedBox(
          width: 390,
          height: 844,
          child: CustomPaint(
            key: ValueKey('world-painter-test'),
            painter: painter,
          ),
        ),
      ),
    );
    expect(find.byKey(const ValueKey('world-painter-test')), findsOneWidget);
    expect(
      painter.shouldRepaint(
        const WorldBackdropPainter(
          worldId: 'world_arctic',
          elapsed: 2,
          speed: 300,
        ),
      ),
      isTrue,
    );
    expect(
      painter.shouldRepaint(
        const WorldBackdropPainter(
          worldId: 'world_dusk',
          elapsed: 3,
          speed: 300,
        ),
      ),
      isTrue,
    );
  });

  testWidgets('lookbook shows unlockable player styles', (tester) async {
    await tester.pumpWidget(const MyApp());
    await tester.pump();
    await tester.tap(find.byIcon(Icons.monetization_on_rounded).first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('THE LOOKBOOK'), findsOneWidget);
    expect(find.text('Glacier'), findsOneWidget);
    expect(find.text('EQUIPPED'), findsOneWidget);
    await tester.tap(find.text('TRAILS'));
    await tester.pump();
    expect(find.text('Comet'), findsOneWidget);
    expect(find.text('Leave a bright streak.'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Solar Flare'),
      200,
      scrollable:
          find
              .descendant(
                of: find.byType(ListView),
                matching: find.byType(Scrollable),
              )
              .last,
    );
    expect(find.text('Solar Flare'), findsOneWidget);
    expect(find.text('50-DAY STREAK'), findsOneWidget);
    expect(find.text('Streakfire'), findsNothing);
  });

  testWidgets('collection shows achievements and the daily goal', (
    tester,
  ) async {
    await tester.pumpWidget(const MyApp());
    await tester.pump();
    await tester.tap(find.text('DETAILS'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('YOUR PROGRESS'), findsOneWidget);
    expect(find.text('DAILY STREAK'), findsOneWidget);
    expect(find.text('ACHIEVEMENTS'), findsOneWidget);
    expect(find.text('The Beginning'), findsOneWidget);
    expect(find.text('DAILY CHALLENGE'), findsOneWidget);
  });

  testWidgets('a run can start, pause, and resume', (tester) async {
    await tester.pumpWidget(const MyApp());
    await tester.pump();
    await _launchGame(tester);

    expect(find.text('START RUN'), findsOneWidget);
    await tester.tap(find.text('START RUN'));
    await tester.pump();
    await tester.tap(find.byTooltip('Pause'));
    await tester.pump();

    expect(find.text('PAUSED'), findsOneWidget);
    await tester.tap(find.text('RESUME RUN'));
    await tester.pump();
    expect(find.text('LEVEL 1'), findsOneWidget);
  });

  testWidgets('a sprint mode can be selected before the run', (tester) async {
    await tester.pumpWidget(const MyApp());
    await tester.pump();
    await _launchGame(tester, mode: RunMode.sprint);

    expect(find.text('SPRINT · 60s'), findsOneWidget);
    expect(find.text('PRECISION 0/5'), findsOneWidget);
  });

  testWidgets('swiping up from the ready screen starts and jumps', (
    tester,
  ) async {
    await tester.pumpWidget(const MyApp());
    await tester.pump();
    await _launchGame(tester);

    expect(find.text('START RUN'), findsOneWidget);
    final player = find.byKey(const ValueKey('game-player'));
    final groundTop = tester.getTopLeft(player).dy;
    await tester.timedDragFrom(
      const Offset(20, 300),
      const Offset(0, -80),
      const Duration(milliseconds: 100),
    );
    for (var frame = 0; frame < 12; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
    }

    expect(find.text('START RUN'), findsNothing);
    expect(find.byTooltip('Pause'), findsOneWidget);
    expect(tester.getTopLeft(player).dy, lessThan(groundTop));
  });

  testWidgets('tapping the playfield does not trigger a jump', (tester) async {
    await tester.pumpWidget(const MyApp());
    await tester.pump();
    await _launchGame(tester);
    await tester.tap(find.text('START RUN'));
    await tester.pump();

    final player = find.byKey(const ValueKey('game-player'));
    final groundTop = tester.getTopLeft(player).dy;
    await tester.tapAt(const Offset(400, 350));
    await tester.pump(const Duration(milliseconds: 16));

    expect(tester.getTopLeft(player).dy, closeTo(groundTop, 2));
  });

  testWidgets('longer upward swipes produce higher jumps', (tester) async {
    final shortJumpHeight = await _measureJumpHeight(tester, 40);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    final longJumpHeight = await _measureJumpHeight(tester, 120);

    expect(longJumpHeight, greaterThan(shortJumpHeight + 40));
  });

  testWidgets('equipped jump trail emits its selected visual style', (
    tester,
  ) async {
    final progress = await ProgressStore.buyOrEquipCosmetic(
      const PlayerProgress(coins: 200),
      'trail_pixel',
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Game(
          progress: progress,
          challenge: DailyChallenge.forDate(DateTime(2026, 1, 1)),
          contract: RunContract.all.first,
          mode: RunMode.endless,
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('START RUN'));
    await tester.pump();
    await tester.timedDragFrom(
      const Offset(400, 350),
      const Offset(0, -120),
      const Duration(milliseconds: 100),
    );
    for (var frame = 0; frame < 18; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
    }

    expect(find.byKey(const ValueKey('jump-trail-trail_pixel')), findsWidgets);
    expect(find.byKey(const ValueKey('jump-trail-trail_comet')), findsNothing);
  });

  testWidgets('player squashes for takeoff and stretches in the air', (
    tester,
  ) async {
    await tester.pumpWidget(const MyApp());
    await tester.pump();
    await _launchGame(tester);
    await tester.tap(find.text('START RUN'));
    await tester.pump();

    final playerShape = find.byKey(const ValueKey('game-player-shape'));
    final player = find.byKey(const ValueKey('game-player'));
    final groundTop = tester.getTopLeft(player).dy;
    await tester.timedDragFrom(
      const Offset(400, 350),
      const Offset(0, -90),
      const Duration(milliseconds: 100),
    );
    await tester.pump(const Duration(milliseconds: 16));

    final anticipation = tester.widget<Transform>(playerShape).transform;
    expect(anticipation.storage[0], greaterThan(1));
    expect(anticipation.storage[5], lessThan(1));

    for (var frame = 0; frame < 8; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    final takeoff = tester.widget<Transform>(playerShape).transform;
    expect(takeoff.storage[5], greaterThan(1));
    expect(tester.getTopLeft(player).dy, lessThan(groundTop));

    var sawLandingSquash = false;
    for (var frame = 0; frame < 70 && !sawLandingSquash; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
      final shape = tester.widget<Transform>(playerShape).transform;
      sawLandingSquash = shape.storage[0] > 1.2 && shape.storage[5] < 0.85;
    }
    expect(sawLandingSquash, isTrue);
  });

  testWidgets('a finished run can be collected for persistent coins', (
    tester,
  ) async {
    await tester.pumpWidget(const MyApp());
    await tester.pump();
    await _launchGame(tester);
    await tester.tap(find.text('START RUN'));
    await tester.pump();

    for (var frame = 0; frame < 260; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
    }

    expect(find.text('REVIVE?'), findsOneWidget);
    expect(find.text('OPTIONAL · ONE REVIVE PER RUN'), findsOneWidget);
    await tester.tap(find.text('END RUN'));
    await tester.pump();

    expect(find.text('RUN OVER'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Text &&
            RegExp(r'^\+\d+ COINS$').hasMatch(widget.data ?? ''),
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('COLLECT REWARDS'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();

    final progress = await ProgressStore.load();
    expect(find.text('${progress.coins}'), findsOneWidget);
    expect(progress.coins, greaterThan(0));
    expect(progress.bestDistanceMeters, greaterThan(0));
  });
}

Future<void> _launchGame(
  WidgetTester tester, {
  RunMode mode = RunMode.endless,
}) async {
  await tester.tap(find.text('PLAY'));
  await tester.pump();
  expect(find.text('CHOOSE YOUR RUN'), findsOneWidget);
  await tester.pump(const Duration(milliseconds: 400));
  await tester.tap(find.byKey(ValueKey('mode-${mode.name}')));
  await tester.pump();
  await tester.tap(find.byKey(const ValueKey('contract-precision')));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

Future<double> _measureJumpHeight(
  WidgetTester tester,
  double swipeDistance,
) async {
  await tester.pumpWidget(const MyApp());
  await tester.pump();
  await _launchGame(tester);
  await tester.tap(find.text('START RUN'));
  await tester.pump();

  final player = find.byKey(const ValueKey('game-player'));
  final groundTop = tester.getTopLeft(player).dy;
  await tester.timedDragFrom(
    const Offset(400, 350),
    Offset(0, -swipeDistance),
    const Duration(milliseconds: 100),
  );

  var maximumRise = 0.0;
  for (var frame = 0; frame < 65; frame++) {
    await tester.pump(const Duration(milliseconds: 16));
    final rise = groundTop - tester.getTopLeft(player).dy;
    if (rise > maximumRise) maximumRise = rise;
  }
  return maximumRise;
}
