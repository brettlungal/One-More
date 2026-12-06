# One More

One More is a quick, one-button endless runner built with Flutter. Jump over
the blocks, build a streak, and see if your next run can beat your personal
best.

## Play

- Tap **Play**, then tap the playfield to jump.
- Jumps have a short crouch, smooth rise and fall, and a squash on landing;
  the player stretches on takeoff and while moving through the air.
- Pick **Endless** to chase your record or **60-second Sprint** for a timed
  score attack.
- Choose a run contract before each run: land five perfectly timed jumps or
  risk a jump to grab a shield. Completing it earns bonus coins.
- Time jumps as an obstacle approaches to earn **Perfect** jumps. Chain perfect
  clears to build a combo and boost your score; missing the timing breaks the
  chain. Haptics and on-screen feedback call out clean timing and combo steps.
- Later runs introduce close obstacle pairs. Coins and shield power-ups hover
  directly over obstacles, so reaching them requires a risky jump. Coins add to
  your run payout; a shield can absorb one collision.
- Each world has its own moving scenery and atmosphere, with distant terrain,
  sky details, and a scrolling speed track.
- Pause whenever you need a break.
- Collect rewards after a run: every run earns 5 coins, plus 1 coin for every
  3 score points. Optional coin pickups and completed run contracts add extra
  coins.
- Complete the daily challenge to protect your streak for the day. Consecutive
  daily completions build a streak; missing a day resets the current streak,
  while your longest streak is kept. Completing a daily challenge celebrates
  the streak increase, which is prominently shown on the home screen.
- Reach 3, 7, and 14-day streaks for bonus coins. Weekly streak milestones
  continue after that with increasing coin bonuses; rare generated trail
  cosmetics arrive every 50 days, with bigger looks at 50- and 100-day marks.
- Earn achievement bonuses for milestones, then spend coins in **Make it
  yours** on player colors, trails, jump effects, obstacle styles, and worlds.
- Your coins, personal best, achievements, cosmetics, and streak are saved on
  your device.

## Run locally

Install Flutter 3.29 or newer, then run:

```sh
flutter pub get
flutter run
```

The app also supports Flutter's web and desktop targets. To run its checks:

```sh
flutter analyze
flutter test
```
