# One More

One More is a quick, swipe-controlled endless runner built with Flutter. Jump
over the obstacles, build a streak, and see if your next run can beat your
distance record.

## Play

- Tap **Play**, then swipe upward on the playfield to jump. Longer upward
  swipes produce higher jumps, within a bounded range.
- Swipe downward on the ground to slide under cyan overhead monsters. Their
  glowing field is dangerous too; standing or jumping into it causes a hit.
  A downward swipe in the air still uses a collected ground-slam charge instead.
- Jumps have a short crouch, smooth rise and fall, and a squash on landing;
  the player stretches on takeoff and while moving through the air.
- Pick **Endless** to chase your distance record or **60-second Sprint** for a
  timed run. Runs start with jumps, introduce sliding, then mix both actions in
  increasingly varied sequences. Speed has a ceiling, but patterns continue to
  develop after it is reached. Obstacles leave room to complete an action and
  prepare for the next one.
- Time jumps as an obstacle approaches to earn **Perfect** jumps. Chain perfect
  clears to build a combo and boost your score; missing the timing breaks the
  chain. Haptics and on-screen feedback call out clean timing and combo steps.
- Horned smashers, pulsing spike beasts, coiled sentries, and three-eyed slide
  monsters have distinct animated forms. A charged aerial ground slam descends
  quickly: landing on a smasher destroys it for a reward and a small rebound,
  while slamming a spike beast ends the run. Shields absorb a collision, and a
  mushroom grants up to five seconds of invulnerability. Missing a slide
  consumes the shield or reduces the remaining mushroom time, and gives no
  obstacle points. Coin trails mark jump routes; later difficulty adds more
  valuable bonus coins, some placed higher to reward riskier jumps.
- The live run-coin counter combines distance earnings and collected coins, so
  players can see a second measure of progress before the run ends.
- Coin pickups ding, while jumps, landings, and slams have distinct effects.
  An original looping synth soundtrack adds an arcade-like, Tron-inspired
  pulse, and can be paused with the run.
- Equipped jump effects burst from the launch point and leave a brief mark on
  the ground. Jump trails follow the airborne player, letting effect and trail
  colors combine into a more cohesive cosmetic look.
- Each world has its own moving scenery and atmosphere, with distant terrain,
  sky details, and a scrolling speed track.
- After a run, players can optionally watch a rewarded ad to double only the
  run's earned coins. Daily, streak, and achievement rewards are not multiplied.
  After every third saved run, an interstitial may appear while
  returning to the home screen. After a collision, one optional rewarded revive
  is available per run. Ads are never shown during active gameplay.
- Pause whenever you need a break.
- Collect distance-based rewards after a run: every 30 meters earns a coin.
  Coin trails, bonus coins, and destroyed blocks add extra coins, so surviving
  longer out-earns repeated short restarts.
- Complete the daily challenge to protect your streak for the day. Consecutive
  daily completions build a streak; missing a day resets the current streak,
  while your longest streak is kept. Completing a daily challenge celebrates
  the streak increase, which is prominently shown on the home screen.
- Reach 3, 7, and 14-day streaks for bonus coins. Weekly streak milestones
  continue after that with increasing coin bonuses; rare generated trail
  cosmetics arrive every 50 days, with bigger looks at 50- and 100-day marks.
- Earn achievement bonuses for milestones, then spend coins in **Make it
  yours** on player colors, animated jump trails, jump effects, obstacle styles,
  worlds, and playful hats, including an animated propeller cap.
- Your coins, personal best, achievements, cosmetics, and streak are saved on
  your device.

## Ads and store release setup

The app integrates Google Mobile Ads rewarded video and interstitial ads on
Android and iOS, with Google's User Messaging Platform consent flow.
Android release builds use the production app ID and rewarded and interstitial
ad-unit IDs. Android debug and profile builds use Google's test IDs, which do
not generate revenue. iOS still uses Google's test IDs in all builds unless
its production IDs are configured.

Before publishing:

1. For iOS, create an AdMob app and rewarded and interstitial ad units before
   publishing.
   The Android application ID and iOS bundle ID are both
   `com.lungallabs.onemore`. This is not an AdMob App ID: AdMob App IDs have
   Google's `ca-app-pub-...~...` format and must be copied from your AdMob
   account.
2. Replace the sample `GADApplicationIdentifier` in `ios/Runner/Info.plist`
   with the production iOS AdMob app ID.
3. Configure Android release signing before uploading to Google Play. If this
   app already has an upload key registered in Play Console, keep using that
   key. Otherwise, generate a new upload key and register it with Play Console:

   ```powershell
   keytool -genkeypair -v -keystore android\upload-keystore.jks -storetype JKS -keyalg RSA -keysize 2048 -validity 10000 -alias upload
   Copy-Item android\key.properties.example android\key.properties
   ```

   Edit `android/key.properties` with the passwords used for the key. Keep
   both `key.properties` and `upload-keystore.jks` private; they are excluded
   from Git. Then build a signed Android App Bundle:

   ```powershell
   flutter build appbundle --release
   ```

   The bundle is at `build\app\outputs\bundle\release\app-release.aab`.
4. Android release builds use the configured production ad-unit IDs by
   default. For iOS, supply both production ad-unit IDs when building:

   ```sh
   flutter build ipa \
     --dart-define=ADMOB_REWARDED_IOS=ca-app-pub-.../... \
     --dart-define=ADMOB_INTERSTITIAL_IOS=ca-app-pub-.../...
   ```

   The `ADMOB_REWARDED_ANDROID` and `ADMOB_INTERSTITIAL_ANDROID` build
   definitions can override the Android defaults, including in debug and
   profile builds; use test IDs when testing.

   Google Play testing tracks also use release builds. Build a separate
   bundle with test ad units for internal or closed testing:

   ```powershell
   flutter build appbundle --release `
     --dart-define=ADMOB_REWARDED_ANDROID=ca-app-pub-3940256099942544/5224354917 `
     --dart-define=ADMOB_INTERSTITIAL_ANDROID=ca-app-pub-3940256099942544/1033173712
   ```

   Upload it with a new version code. Do not promote that bundle to production;
   build and upload a new bundle without the test overrides instead.

5. Configure the required consent messages in AdMob Privacy & messaging and
   provide a privacy-options entry point if UMP requires one (the app shows it
   automatically when required).
6. Publish a privacy policy and accurately complete Apple App Privacy and
   Google Play Data safety disclosures for the ad SDK's data practices. Review
   your target regions, audience settings, and store policies before release.
7. Link the app to its public store listing in AdMob, set up and verify
   `app-ads.txt` on the developer website, and complete AdMob's app readiness
   review.

Keep the sample test IDs in development and test builds. Never click live ads
yourself; use Google's test ads while validating the integration.

## Store artwork

- `assets/app_icon.svg` and `assets/app_icon.png` are the editable and 1024px
  app-icon masters. Upload `assets/app_icon_512.png` as the Google Play listing
  icon.
- `assets/feature_graphic.svg` is the editable source for the required
  1024x500 Google Play feature graphic at `assets/feature_graphic.png`.
- Updated 1080x1920 Android phone screenshots are in
  `assets/store_screenshots/phone/current/`. The older captures remain in the
  parent directory.
- Android launcher icons and the iOS AppIcon set are generated from the same
  master artwork.
- To regenerate the PNG assets on Windows, run
  `.\assets\generate_store_art.ps1` with Inkscape installed.

## Run locally

Install Flutter 3.29 or newer, then run:

```sh
flutter pub get
flutter run
```

Android builds require Android 7.0 (API level 24) or newer and target API
level 36 for Google Play.

The app also supports Flutter's web and desktop targets. To run its checks:

```sh
flutter analyze
flutter test
```
