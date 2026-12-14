import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:one_more/main.dart';
import 'package:one_more/ui/game/game.dart';
import 'package:one_more/ui/game/widgets/player_character.dart';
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
    expect(find.byKey(const ValueKey('menu-pulse-ring')), findsNWidgets(2));
  });

  testWidgets('launch splash fills the screen before opening home', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MyApp(showLaunchSplash: true));
    await tester.pump();

    final splash = find.byKey(const ValueKey('launch-cinematic'));
    expect(splash, findsOneWidget);
    expect(tester.getRect(splash), const Rect.fromLTWH(0, 0, 390, 844));
    expect(find.byKey(const ValueKey('launch-banner-art')), findsOneWidget);
    expect(find.text('ARCADE RUNNER'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 1250));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump();
    expect(splash, findsNothing);
    expect(find.text('PLAY'), findsOneWidget);
  });

  testWidgets('home character previews equipped cosmetics', (tester) async {
    var progress = const PlayerProgress(coins: 2000);
    for (final cosmeticId in ['hat_party', 'trail_bloom', 'effect_flower']) {
      progress = await ProgressStore.buyOrEquipCosmetic(progress, cosmeticId);
    }

    await tester.pumpWidget(const MyApp());
    await tester.pump();

    expect(find.byKey(const ValueKey('menu-character')), findsOneWidget);
    expect(find.byKey(const ValueKey('menu-hat-hat_party')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('menu-trail-trail_bloom')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('menu-effect-effect_flower')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('menu-pulse-ring')), findsNothing);
    final character = tester.widget<PlayerBall>(find.byType(PlayerBall));
    expect(character.size, 46);
    expect(character.effectIcon, Icons.local_florist_rounded);
    expect(
      tester
          .widget<CustomPaint>(find.byKey(const ValueKey('menu-hat-hat_party')))
          .painter,
      isA<PlayerHatPainter>(),
    );
    final characterRect = tester.getRect(
      find.byKey(const ValueKey('menu-character')),
    );
    final hatRect = tester.getRect(
      find.byKey(const ValueKey('menu-hat-hat_party')),
    );
    expect(hatRect.center.dx, closeTo(characterRect.center.dx, 1));
    expect(hatRect.top, lessThan(characterRect.top));
    expect(hatRect.bottom, greaterThan(characterRect.top));
    final trailIcon = find.byKey(const ValueKey('menu-trail-trail_bloom'));
    expect(tester.widget<Icon>(trailIcon).size, greaterThan(10));
    final trailOpacity = tester.widget<Opacity>(
      find.ancestor(of: trailIcon, matching: find.byType(Opacity)).first,
    );
    expect(trailOpacity.opacity, lessThanOrEqualTo(0.82));
  });

  testWidgets('flower jump effect previews its airborne trail', (tester) async {
    await ProgressStore.buyOrEquipCosmetic(
      const PlayerProgress(coins: 300),
      'effect_flower',
    );
    await tester.pumpWidget(const MyApp());
    await tester.pump();

    expect(find.byKey(const ValueKey('menu-pulse-ring')), findsNothing);
    final trail = find.byKey(const ValueKey('menu-trail-effect_flower'));
    expect(trail, findsOneWidget);
    final characterRect = tester.getRect(
      find.byKey(const ValueKey('menu-character')),
    );
    expect(tester.getRect(trail).right, lessThan(characterRect.left));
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
    expect(find.text('HATS'), findsOneWidget);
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
    await tester.tap(find.text('HATS'));
    await tester.pump();
    expect(find.text('Party Cone'), findsOneWidget);
  });

  testWidgets('character designs can be previewed and equipped', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await ProgressStore.buyOrEquipCosmetic(
      const PlayerProgress(coins: 150),
      'character_ziggy',
    );
    await tester.pumpWidget(const MyApp());
    await tester.pump();
    expect(
      tester.widget<PlayerBall>(find.byType(PlayerBall)).characterId,
      'character_ziggy',
    );
    await tester.tap(find.byIcon(Icons.monetization_on_rounded).first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('BUDDY'));
    await tester.pump();
    expect(find.text('Bloop'), findsOneWidget);
    expect(find.text('Ziggy'), findsOneWidget);
    expect(find.text('Orbit'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is PlayerBall && widget.characterId == 'character_orbit',
      ),
      findsOneWidget,
    );
    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey('shop-item-character_bloop')),
        matching: find.text('EQUIP'),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect((await ProgressStore.load()).equippedCharacterId, 'character_bloop');
    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey('shop-item-character_ziggy')),
        matching: find.text('EQUIP'),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    Navigator.of(tester.element(find.text('THE LOOKBOOK'))).pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await _launchGame(tester);
    expect(
      tester.widget<PlayerBall>(find.byType(PlayerBall)).characterId,
      'character_ziggy',
    );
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

  testWidgets('endless speed indicator reflects the faster ramp', (
    tester,
  ) async {
    await tester.pumpWidget(const MyApp());
    await tester.pump();
    await _launchGame(tester);
    await tester.tap(find.text('START RUN'));
    await tester.pump();
    for (var frame = 0; frame < 188; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(find.text('4% SPEED'), findsOneWidget);
  });

  testWidgets('Play opens an endless run directly with live coins', (
    tester,
  ) async {
    await tester.pumpWidget(const MyApp());
    await tester.pump();
    await tester.tap(find.text('PLAY'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('CHOOSE YOUR MODE'), findsNothing);
    expect(find.text('LEVEL 1'), findsOneWidget);
    expect(find.textContaining('Endless run.'), findsOneWidget);
    await tester.tap(find.text('START RUN'));
    await tester.pump();

    expect(find.text('RUN COINS +0'), findsOneWidget);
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

  testWidgets('down swipes slide and buffer a slide after a fast-fall', (
    tester,
  ) async {
    await tester.pumpWidget(const MyApp());
    await tester.pump();
    await _launchGame(tester);
    await tester.tap(find.text('START RUN'));
    await tester.pump();

    final character = find.byType(PlayerBall);
    await tester.timedDragFrom(
      const Offset(400, 350),
      const Offset(0, 80),
      const Duration(milliseconds: 100),
    );
    await tester.pump(const Duration(milliseconds: 16));
    expect(tester.widget<PlayerBall>(character).meltProgress, greaterThan(0));

    for (var frame = 0; frame < 70; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.timedDragFrom(
      const Offset(400, 350),
      const Offset(0, -100),
      const Duration(milliseconds: 100),
    );
    for (var frame = 0; frame < 8; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.timedDragFrom(
      const Offset(400, 350),
      const Offset(0, 80),
      const Duration(milliseconds: 100),
    );
    await tester.pump(const Duration(milliseconds: 16));
    expect(tester.widget<PlayerBall>(character).meltProgress, greaterThan(0));
  });

  testWidgets('downward input starts a slide before the finger is released', (
    tester,
  ) async {
    await tester.pumpWidget(const MyApp());
    await tester.pump();
    await _launchGame(tester);
    await tester.tap(find.text('START RUN'));
    await tester.pump();

    final gesture = await tester.startGesture(const Offset(400, 350));
    await gesture.moveBy(const Offset(0, 40));
    await gesture.moveBy(const Offset(0, 40));
    await tester.pump(const Duration(milliseconds: 16));
    expect(
      tester.widget<PlayerBall>(find.byType(PlayerBall)).meltProgress,
      greaterThan(0),
    );
    await gesture.up();
  });

  testWidgets('a timed slide melts into a puddle and reforms', (tester) async {
    await tester.pumpWidget(const MyApp());
    await tester.pump();
    await _launchGame(tester);
    await tester.tap(find.text('START RUN'));
    await tester.pump();

    await tester.dragFrom(const Offset(400, 350), const Offset(0, 80));
    await tester.pump();
    final character = find.byType(PlayerBall);
    expect(tester.widget<PlayerBall>(character).meltProgress, 0);
    for (var frame = 0; frame < 5; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(
      tester.widget<PlayerBall>(character).meltProgress,
      inExclusiveRange(0, 1),
    );
    for (var frame = 0; frame < 7; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(tester.widget<PlayerBall>(character).meltProgress, 1);
    for (var frame = 0; frame < 47; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(
      tester.widget<PlayerBall>(character).meltProgress,
      inExclusiveRange(0, 1),
    );
    for (var frame = 0; frame < 10; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(tester.widget<PlayerBall>(character).meltProgress, 0);
  });

  testWidgets('an uncharged down swipe reverses an airborne ascent', (
    tester,
  ) async {
    await tester.pumpWidget(const MyApp());
    await tester.pump();
    await _launchGame(tester);
    await tester.tap(find.text('START RUN'));
    await tester.pump();
    final player = find.byKey(const ValueKey('game-player'));
    await tester.dragFrom(const Offset(400, 350), const Offset(0, -120));
    for (var frame = 0; frame < 12; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    final before = tester.getTopLeft(player).dy;
    await tester.dragFrom(const Offset(400, 350), const Offset(0, 80));
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(milliseconds: 16));
    expect(tester.getTopLeft(player).dy, greaterThan(before));
  });

  testWidgets('endless introduces a monster that can be slid under', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        home: Game(
          progress: const PlayerProgress(),
          challenge: DailyChallenge.forDate(DateTime(2026, 1, 1)),
          random: Random(3),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('START RUN'));
    await tester.pump();

    final acted = <Element>{};
    var slidUnderMonster = false;
    var clearedMonster = false;
    int? scoreBeforeSlide;
    for (var frame = 0; frame < 600; frame++) {
      await tester.pump(const Duration(milliseconds: 40));
      expect(find.byTooltip('Pause'), findsOneWidget);
      final playerLeft =
          tester.getTopLeft(find.byKey(const ValueKey('game-player'))).dx;
      final obstacles = <(Element, Rect, bool)>[];
      for (final type in ['block', 'spike', 'pillar', 'overhead']) {
        final finder = find.byKey(ValueKey('game-obstacle-$type'));
        for (var i = 0; i < finder.evaluate().length; i++) {
          final item = finder.at(i);
          final rect = tester.getRect(item);
          if (rect.right > playerLeft) {
            obstacles.add((item.evaluate().single, rect, type == 'overhead'));
          }
        }
      }
      if (obstacles.isEmpty) continue;
      obstacles.sort((a, b) => a.$2.left.compareTo(b.$2.left));
      final (element, rect, overhead) = obstacles.first;
      final gap = rect.left - (playerLeft + 46);
      if (gap <= (overhead ? 125 : 80) && !acted.contains(element)) {
        acted.add(element);
        await tester.dragFrom(
          const Offset(20, 350),
          Offset(0, overhead ? 100 : -140),
        );
        await tester.pump();
      }
      if (overhead && gap < 0 && rect.right > playerLeft) {
        if (!slidUnderMonster) {
          expect(find.text('SWIPE DOWN TO SLIDE'), findsOneWidget);
        }
        expect(find.byKey(const ValueKey('slide-obstacle-cue')), findsWidgets);
        expect(
          tester.widget<PlayerBall>(find.byType(PlayerBall)).meltProgress,
          greaterThan(0),
        );
        slidUnderMonster = true;
        scoreBeforeSlide ??= int.parse(
          tester
              .widget<Text>(find.textContaining(' OBSTACLES'))
              .data!
              .split(' ')
              .first,
        );
      }
      if (slidUnderMonster && !overhead) {
        final score = int.parse(
          tester
              .widget<Text>(find.textContaining(' OBSTACLES'))
              .data!
              .split(' ')
              .first,
        );
        expect(score, greaterThan(scoreBeforeSlide!));
        clearedMonster = true;
        break;
      }
    }
    expect(slidUnderMonster, isTrue);
    expect(clearedMonster, isTrue);
  });

  testWidgets('recovery stretches spawn ground coins and a higher bonus', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        home: Game(
          progress: const PlayerProgress(),
          challenge: DailyChallenge.forDate(DateTime(2026, 1, 1)),
          random: Random(9),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('START RUN'));
    await tester.pump();

    final acted = <Element>{};
    var foundRoute = false;
    for (var frame = 0; frame < 250 && !foundRoute; frame++) {
      await tester.pump(const Duration(milliseconds: 40));
      expect(find.byTooltip('Pause'), findsOneWidget);
      final coins = find.byKey(const ValueKey('game-pickup-coin'));
      final bonuses = find.byKey(const ValueKey('game-pickup-bonusCoin'));
      final coinRects = [
        for (var i = 0; i < coins.evaluate().length; i++)
          tester.getRect(coins.at(i)),
      ];
      for (final left in coinRects) {
        final middle = coinRects.where(
          (rect) =>
              (rect.center.dx - left.center.dx - 40).abs() < 0.1 &&
              (rect.center.dy - left.center.dy).abs() < 0.1,
        );
        final right = coinRects.where(
          (rect) =>
              (rect.center.dx - left.center.dx - 80).abs() < 0.1 &&
              (rect.center.dy - left.center.dy).abs() < 0.1,
        );
        for (var i = 0; i < bonuses.evaluate().length; i++) {
          final bonus = tester.getRect(bonuses.at(i));
          if (middle.isNotEmpty &&
              right.isNotEmpty &&
              (bonus.center.dx - left.center.dx - 40).abs() < 0.1 &&
              bonus.center.dy < left.center.dy - 100) {
            foundRoute = true;
          }
        }
      }
      if (foundRoute) break;

      final playerLeft =
          tester.getTopLeft(find.byKey(const ValueKey('game-player'))).dx;
      for (final type in ['block', 'spike', 'pillar']) {
        final obstacles = find.byKey(ValueKey('game-obstacle-$type'));
        for (var i = 0; i < obstacles.evaluate().length; i++) {
          final obstacle = obstacles.at(i);
          final rect = tester.getRect(obstacle);
          final element = obstacle.evaluate().single;
          final gap = rect.left - (playerLeft + 46);
          if (gap <= 80 && rect.right > playerLeft && acted.add(element)) {
            await tester.dragFrom(const Offset(20, 350), const Offset(0, -140));
            await tester.pump();
          }
        }
      }
    }
    expect(foundRoute, isTrue);
  });

  for (final jumpAtMonster in [false, true]) {
    testWidgets(
      'a slide monster punishes ${jumpAtMonster ? 'jumping' : 'standing'}',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(
          MaterialApp(
            home: Game(
              progress: const PlayerProgress(),
              challenge: DailyChallenge.forDate(DateTime(2026, 1, 1)),
              random: Random(3),
            ),
          ),
        );
        await tester.pump();
        await tester.tap(find.text('START RUN'));
        await tester.pump();

        final acted = <Element>{};
        var reachedDrone = false;
        var hitDrone = false;
        for (var frame = 0; frame < 600; frame++) {
          await tester.pump(const Duration(milliseconds: 40));
          final playerLeft =
              tester.getTopLeft(find.byKey(const ValueKey('game-player'))).dx;
          final obstacles = <(Element, Rect, bool)>[];
          for (final type in ['block', 'spike', 'pillar', 'overhead']) {
            final finder = find.byKey(ValueKey('game-obstacle-$type'));
            for (var i = 0; i < finder.evaluate().length; i++) {
              final item = finder.at(i);
              final rect = tester.getRect(item);
              if (rect.right > playerLeft) {
                obstacles.add((
                  item.evaluate().single,
                  rect,
                  type == 'overhead',
                ));
              }
            }
          }
          if (obstacles.isEmpty) continue;
          obstacles.sort((a, b) => a.$2.left.compareTo(b.$2.left));
          final (element, rect, overhead) = obstacles.first;
          final gap = rect.left - (playerLeft + 46);
          if (gap <= 125 && !acted.contains(element)) {
            acted.add(element);
            if (overhead) {
              reachedDrone = true;
              expect(find.text('SHIELD READY'), findsNothing);
              expect(
                find.byKey(const ValueKey('slide-obstacle-cue')),
                findsWidgets,
              );
            }
            if (!overhead || jumpAtMonster) {
              await tester.dragFrom(
                const Offset(20, 350),
                Offset(0, overhead ? -140 : -100),
              );
              await tester.pump();
            }
          }
          if (reachedDrone && find.byTooltip('Pause').evaluate().isEmpty) {
            hitDrone = true;
            break;
          }
        }
        expect(reachedDrone, isTrue);
        expect(hitDrone, isTrue);
      },
    );
  }

  for (final mushroom in [false, true]) {
    testWidgets(
      '${mushroom ? 'a mushroom-protected' : 'a shielded'} missed slide shows the hit and earns no points',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(
          MaterialApp(
            home: Game(
              progress: const PlayerProgress(),
              challenge: DailyChallenge.forDate(DateTime(2026, 1, 1)),
              random: Random(mushroom ? 1 : 3),
            ),
          ),
        );
        await tester.pump();
        await tester.tap(find.text('START RUN'));
        await tester.pump();

        final acted = <Element>{};
        var awaitingHit = false;
        var sawProtectedHit = false;
        var clearedMonster = false;
        String? scoreBefore;
        double? mushroomBefore;
        for (var frame = 0; frame < 1600; frame++) {
          await tester.pump(const Duration(milliseconds: 40));
          expect(find.byTooltip('Pause'), findsOneWidget);
          final playerLeft =
              tester.getTopLeft(find.byKey(const ValueKey('game-player'))).dx;
          final obstacles = <(Element, Rect, bool)>[];
          for (final type in ['block', 'spike', 'pillar', 'overhead']) {
            final finder = find.byKey(ValueKey('game-obstacle-$type'));
            for (var i = 0; i < finder.evaluate().length; i++) {
              final item = finder.at(i);
              final rect = tester.getRect(item);
              if (rect.right > playerLeft) {
                obstacles.add((
                  item.evaluate().single,
                  rect,
                  type == 'overhead',
                ));
              }
            }
          }
          if (obstacles.isEmpty) continue;
          obstacles.sort((a, b) => a.$2.left.compareTo(b.$2.left));
          final (element, rect, overhead) = obstacles.first;
          final gap = rect.left - (playerLeft + 46);
          if (gap <= (overhead || !mushroom ? 125 : 80) &&
              !acted.contains(element)) {
            acted.add(element);
            final shielded = find.text('SHIELD READY').evaluate().isNotEmpty;
            final mushroomBanner = find.byType(MushroomPowerupBanner);
            final mushroomActive = mushroomBanner.evaluate().isNotEmpty;
            if (overhead &&
                (mushroom ? mushroomActive : shielded && !mushroomActive)) {
              awaitingHit = true;
              scoreBefore =
                  tester.widget<Text>(find.textContaining(' OBSTACLES')).data;
              if (mushroomActive) {
                mushroomBefore =
                    tester
                        .widget<MushroomPowerupBanner>(mushroomBanner)
                        .remainingSeconds;
              }
            } else {
              await tester.dragFrom(
                const Offset(20, 350),
                Offset(0, overhead ? 100 : (mushroom ? -100 : -140)),
              );
              await tester.pump();
            }
          }
          final feedback =
              mushroom
                  ? 'MISSED SLIDE · MUSHROOM TIME LOST'
                  : 'MISSED SLIDE · SHIELD BROKEN';
          if (awaitingHit && find.text(feedback).evaluate().isNotEmpty) {
            if (!mushroom) {
              expect(find.text('SHIELD READY'), findsNothing);
              expect(
                find.byKey(const ValueKey('player-shield-aura')),
                findsNothing,
              );
            }
            if (mushroom && !sawProtectedHit) {
              final banner = find.byType(MushroomPowerupBanner);
              final remaining =
                  banner.evaluate().isEmpty
                      ? 0.0
                      : tester
                          .widget<MushroomPowerupBanner>(banner)
                          .remainingSeconds;
              expect(
                remaining,
                lessThanOrEqualTo(max(0, mushroomBefore! - 1.5)),
              );
            }
            sawProtectedHit = true;
          }
          if (sawProtectedHit && !overhead) {
            expect(
              tester.widget<Text>(find.textContaining(' OBSTACLES')).data,
              scoreBefore,
            );
            clearedMonster = true;
            break;
          }
        }
        expect(sawProtectedHit, isTrue);
        expect(clearedMonster, isTrue);
      },
    );
  }

  testWidgets('shield pickup and a blocked ground hit give clear feedback', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        home: Game(
          progress: const PlayerProgress(),
          challenge: DailyChallenge.forDate(DateTime(2026, 1, 1)),
          random: Random(3),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('START RUN'));
    await tester.pump();

    final acted = <Element>{};
    var sawPickup = false;
    var awaitingGroundHit = false;
    var sawBlockedHit = false;
    for (var frame = 0; frame < 1000; frame++) {
      await tester.pump(const Duration(milliseconds: 40));
      expect(find.byTooltip('Pause'), findsOneWidget);
      if (!sawPickup && find.text('SHIELD READY').evaluate().isNotEmpty) {
        expect(find.text('SHIELD APPLIED · BLOCKS ONE HIT'), findsOneWidget);
        final aura = find.byKey(const ValueKey('player-shield-aura'));
        expect(aura, findsOneWidget);
        expect(
          tester.getSize(aura).width,
          greaterThan(
            tester.getSize(find.byKey(const ValueKey('game-player'))).width,
          ),
        );
        final initialPainter = tester.widget<CustomPaint>(aura).painter;
        expect(initialPainter, isA<ShieldAuraPainter>());
        await tester.pump(const Duration(milliseconds: 40));
        final nextPainter = tester.widget<CustomPaint>(aura).painter;
        expect(
          (nextPainter! as ShieldAuraPainter).elapsed,
          greaterThan((initialPainter! as ShieldAuraPainter).elapsed),
        );
        sawPickup = true;
      }
      if (awaitingGroundHit &&
          find.text('SHIELD BROKEN · HIT BLOCKED').evaluate().isNotEmpty) {
        expect(find.text('SHIELD READY'), findsNothing);
        expect(find.byKey(const ValueKey('player-shield-aura')), findsNothing);
        sawBlockedHit = true;
        break;
      }

      final playerLeft =
          tester.getTopLeft(find.byKey(const ValueKey('game-player'))).dx;
      final obstacles = <(Element, Rect, bool)>[];
      for (final type in ['block', 'spike', 'pillar', 'overhead']) {
        final finder = find.byKey(ValueKey('game-obstacle-$type'));
        for (var i = 0; i < finder.evaluate().length; i++) {
          final item = finder.at(i);
          final rect = tester.getRect(item);
          if (rect.right > playerLeft) {
            obstacles.add((item.evaluate().single, rect, type == 'overhead'));
          }
        }
      }
      if (obstacles.isEmpty) continue;
      obstacles.sort((a, b) => a.$2.left.compareTo(b.$2.left));
      final (element, rect, overhead) = obstacles.first;
      final gap = rect.left - (playerLeft + 46);
      if (gap > (overhead ? 125 : 80) || !acted.add(element)) continue;
      if (sawPickup &&
          !overhead &&
          find.text('SHIELD READY').evaluate().isNotEmpty &&
          find.byType(MushroomPowerupBanner).evaluate().isEmpty) {
        awaitingGroundHit = true;
      } else {
        await tester.dragFrom(
          const Offset(20, 350),
          Offset(0, overhead ? 100 : -140),
        );
        await tester.pump();
      }
    }
    expect(sawPickup, isTrue);
    expect(sawBlockedHit, isTrue);
  });

  testWidgets('longer upward swipes produce higher jumps', (tester) async {
    final shortJumpHeight = await _measureJumpHeight(tester, 40);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    final longJumpHeight = await _measureJumpHeight(tester, 120);

    expect(longJumpHeight, greaterThan(shortJumpHeight + 40));
  });

  for (final nearLanding in [true, false]) {
    testWidgets(
      nearLanding
          ? 'a jump swiped shortly before landing is buffered'
          : 'a jump swiped too early expires before landing',
      (tester) async {
        await tester.pumpWidget(const MyApp());
        await tester.pump();
        await _launchGame(tester);
        await tester.tap(find.text('START RUN'));
        await tester.pump();

        final player = find.byKey(const ValueKey('game-player'));
        final groundTop = tester.getTopLeft(player).dy;
        await tester.dragFrom(const Offset(400, 350), const Offset(0, -40));
        var previousRise = 0.0;
        var foundWindow = false;
        for (var frame = 0; frame < 60; frame++) {
          await tester.pump(const Duration(milliseconds: 16));
          final rise = groundTop - tester.getTopLeft(player).dy;
          if (rise < previousRise &&
              (nearLanding ? rise > 10 && rise < 35 : rise > 60)) {
            foundWindow = true;
            break;
          }
          previousRise = rise;
        }
        expect(foundWindow, isTrue);
        await tester.dragFrom(const Offset(400, 350), const Offset(0, -40));
        for (var frame = 0; frame < 30; frame++) {
          await tester.pump(const Duration(milliseconds: 16));
        }
        final rise = groundTop - tester.getTopLeft(player).dy;
        if (nearLanding) {
          expect(rise, greaterThan(20));
        } else {
          expect(rise, closeTo(0, 1));
        }
      },
    );
  }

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
    expect(find.byKey(const ValueKey('jump-launch-trail_pixel')), findsWidgets);
  });

  testWidgets('bloom trail flowers bloom at launch and follow the player', (
    tester,
  ) async {
    final progress = await ProgressStore.buyOrEquipCosmetic(
      const PlayerProgress(coins: 300),
      'trail_bloom',
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Game(
          progress: progress,
          challenge: DailyChallenge.forDate(DateTime(2026, 1, 1)),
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

    expect(find.byKey(const ValueKey('jump-trail-trail_bloom')), findsWidgets);
    expect(find.byKey(const ValueKey('jump-launch-trail_bloom')), findsWidgets);
  });

  testWidgets('equipped hats render above the player', (tester) async {
    final progress = await ProgressStore.buyOrEquipCosmetic(
      const PlayerProgress(coins: 120),
      'hat_party',
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Game(
          progress: progress,
          challenge: DailyChallenge.forDate(DateTime(2026, 1, 1)),
        ),
      ),
    );
    await tester.pump();

    expect(find.byKey(const ValueKey('player-hat-hat_party')), findsOneWidget);
    expect(find.byType(PlayerBall), findsOneWidget);
    expect(
      tester
          .widget<CustomPaint>(
            find.byKey(const ValueKey('player-hat-hat_party')),
          )
          .painter,
      isA<PlayerHatPainter>(),
    );
  });

  testWidgets('mushroom power-up has a golden invincibility banner', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: MushroomPowerupBanner(
              remainingSeconds: 4.2,
              durationSeconds: 5,
            ),
          ),
        ),
      ),
    );

    expect(find.text('GOLDEN MUSHROOM'), findsOneWidget);
    expect(find.text('INVINCIBLE · 4.2s'), findsOneWidget);
    expect(
      tester
          .widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator))
          .value,
      closeTo(0.84, 0.001),
    );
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
    expect(find.text('AD UNAVAILABLE'), findsOneWidget);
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

Future<void> _launchGame(WidgetTester tester) async {
  await tester.tap(find.text('PLAY'));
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
