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
- After a run, players can optionally watch a rewarded ad to double only the
  run's earned coins. Daily, streak, achievement, and contract rewards are not
  multiplied. After every third saved run, an interstitial may appear while
  returning to the home screen. After a collision, one optional rewarded revive
  is available per run. Ads are never shown during active gameplay.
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

## Ads and store release setup

The app integrates Google Mobile Ads rewarded video and interstitial ads on
Android and iOS, with Google's User Messaging Platform consent flow.
Development builds use Google's official test app IDs and ad-unit IDs; these
do not generate revenue.

Before publishing:

1. Create an AdMob app and rewarded and interstitial ad units for each store
   platform.
2. Replace the sample `APPLICATION_ID` in
   `android/app/src/main/AndroidManifest.xml` and `GADApplicationIdentifier`
   in `ios/Runner/Info.plist` with your production AdMob app IDs.
3. Build with your production rewarded-ad unit IDs:

   ```sh
   flutter build appbundle \
     --dart-define=ADMOB_REWARDED_ANDROID=ca-app-pub-.../... \
     --dart-define=ADMOB_REWARDED_IOS=ca-app-pub-.../... \
     --dart-define=ADMOB_INTERSTITIAL_ANDROID=ca-app-pub-.../... \
     --dart-define=ADMOB_INTERSTITIAL_IOS=ca-app-pub-.../...
   flutter build ipa \
     --dart-define=ADMOB_REWARDED_ANDROID=ca-app-pub-.../... \
     --dart-define=ADMOB_REWARDED_IOS=ca-app-pub-.../... \
     --dart-define=ADMOB_INTERSTITIAL_ANDROID=ca-app-pub-.../... \
     --dart-define=ADMOB_INTERSTITIAL_IOS=ca-app-pub-.../...
   ```

4. Configure the required consent messages in AdMob Privacy & messaging and
   provide a privacy-options entry point if UMP requires one (the app shows it
   automatically when required).
5. Publish a privacy policy and accurately complete Apple App Privacy and
   Google Play Data safety disclosures for the ad SDK's data practices. Review
   your target regions, audience settings, and store policies before release.

Keep the sample test IDs in development and test builds. Never click live ads
yourself; use Google's test ads while validating the integration.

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
