# One More

One More is a quick, swipe-controlled endless runner built with Flutter. Jump
over the obstacles, build a streak, and see if your next run can beat your
distance record.

## Play

- Tap **Play**, then swipe upward on the playfield to jump. Longer upward
  swipes produce higher jumps, within a bounded range. A jump swipe completed
  shortly before landing is buffered and starts the next jump on landing.
- Swipe downward on the ground to slide under cyan overhead monsters. Their
  glowing field is dangerous too; standing or jumping into it causes a hit.
  A downward swipe acts as soon as it is recognized. In the air it fast-falls,
  or uses a collected ground-slam charge instead. A fast-fall shortly before
  landing also buffers a slide. The timed slide melts the character into a
  puddle before it reforms.
- Jumps have a short crouch, smooth rise and fall, and a squash on landing;
  the player stretches on takeoff and while moving through the air.
- Play **Endless** to chase your distance record. Runs start with jumps,
  introduce sliding, then mix both actions in increasingly varied sequences
  without repeating the same pattern back to back. Speed rises to its ceiling
  over 75 seconds, while patterns continue to develop after it is reached.
  Obstacles leave room to complete an action and prepare for the next one, with
  extra recovery space after short sequences.
- Time jumps as an obstacle approaches to earn **Perfect** jumps. Chain perfect
  clears to build a combo and boost your score; missing the timing breaks the
  chain. Haptics and on-screen feedback call out clean timing and combo steps.
- Horned smashers, pulsing spike beasts, coiled sentries, and three-eyed slide
  monsters have distinct animated forms. A charged aerial ground slam descends
  quickly: landing on a smasher destroys it for a reward and a small rebound,
  while slamming a spike beast ends the run. Shields are rare and absorb a
  collision; no new shield spawns while one is equipped. A prismatic animated
  barrier and on-screen messages show when a shield is equipped or broken.
  A mushroom grants up to five seconds of invulnerability. Missing a slide
  consumes the shield or reduces the remaining mushroom time, and gives no
  obstacle points. Coin trails mark jump routes; later difficulty adds more
  valuable bonus coins, some placed higher to reward riskier jumps. Recovery
  stretches offer a ground-level coin line; after jump obstacles, an optional
  higher bonus coin provides another route.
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
  worlds, playful hats, and selectable character designs. Character choices
  work with your equipped color, effect, and hat.
- Your coins, personal best, achievements, cosmetics, and streak are saved on
  your device.

## Ads and store release setup

The app currently uses rewarded and interstitial ads on Android and iOS, with
Google's User Messaging Platform consent flow. Ad unit selection is controlled
only by the explicit build-time `AD_DISTRIBUTION_ENV` define, never by release
mode, signing, or installation source. Only the exact value `production` can
select live ad units. Missing, invalid, or unrecognized values select Google's
official test ad units. Local development and all Google Play testing tracks
must use test ad units, including signed release builds.

The Android production rewarded and interstitial unit IDs are configured in
`lib/services/ad_configuration.dart`. Set `ADMOB_REWARDED_IOS` and
`ADMOB_INTERSTITIAL_IOS` to the production iOS unit IDs when making an iOS
production build. These production unit ID defines are ignored outside the
production environment. A missing or malformed production unit ID also falls
back to the platform's official test unit ID. The configuration includes
official test banner IDs for consistency, although the app does not currently
load banner ads.

The native AdMob application ID is separate from the ad unit ID and does not
select live inventory. Android currently uses its production application ID
for release builds, including Play testing builds; those builds still request
only test ads unless explicitly built for production. Before enabling live iOS
ads, replace the sample `GADApplicationIdentifier` in `ios/Runner/Info.plist`
with the production iOS AdMob application ID.

Before publishing:

1. Create an AdMob app and production rewarded and interstitial ad units for
   each platform before publishing. The Android application ID and iOS bundle
   ID are both `com.lungallabs.onemore`. This is not an AdMob App ID: App IDs
   use Google's `ca-app-pub-...~...` format and must be copied from your AdMob
   account.
2. Replace the sample iOS `GADApplicationIdentifier` with the production iOS
   AdMob App ID before building the production IPA.
3. Configure Android release signing before uploading to Google Play. If this
   app already has an upload key registered in Play Console, keep using that
   key. Otherwise, generate a new upload key and register it with Play Console:

   ```powershell
   keytool -genkeypair -v -keystore android\upload-keystore.jks -storetype JKS -keyalg RSA -keysize 2048 -validity 10000 -alias upload
   Copy-Item android\key.properties.example android\key.properties
   ```

   Edit `android/key.properties` with the passwords used for the key. Keep
   both `key.properties` and `upload-keystore.jks` private; they are excluded
   from Git.
4. Build local development with test ads:

   ```powershell
   flutter run --dart-define=AD_DISTRIBUTION_ENV=local
   ```

5. Build a signed Android App Bundle for the selected Google Play testing
   track. Every command below embeds test ad units, even though it produces a
   release build:

   ```powershell
   flutter build appbundle --release --dart-define=AD_DISTRIBUTION_ENV=play_internal
   flutter build appbundle --release --dart-define=AD_DISTRIBUTION_ENV=play_closed
   flutter build appbundle --release --dart-define=AD_DISTRIBUTION_ENV=play_open
   ```

   The same test-configured bundle can be used in internal, closed, and open
   testing. Do not promote it to production: Play track promotion does not
   change the build-time ad configuration in the AAB.
6. Build a **new** production Android App Bundle with the explicit production
   opt-in and production unit IDs:

   ```powershell
   flutter build appbundle --release `
     --dart-define=AD_DISTRIBUTION_ENV=production `
     --dart-define=ADMOB_REWARDED_ANDROID=ca-app-pub-9822768977641107/1619557513 `
     --dart-define=ADMOB_INTERSTITIAL_ANDROID=ca-app-pub-9822768977641107/8723574809
   ```

   The bundle is at `build\app\outputs\bundle\release\app-release.aab`. Upload
   this production-configured artifact only to the Play production track, with
   a new version code. Never distribute it through a testing track.
7. For iOS, test builds use the same test-only configuration. Build production
   only with an explicit opt-in and the production iOS unit IDs:

   ```powershell
   flutter build ipa --release --dart-define=AD_DISTRIBUTION_ENV=play_internal
   flutter build ipa --release `
     --dart-define=AD_DISTRIBUTION_ENV=production `
     --dart-define=ADMOB_REWARDED_IOS=YOUR_REWARDED_IOS_UNIT_ID `
     --dart-define=ADMOB_INTERSTITIAL_IOS=YOUR_INTERSTITIAL_IOS_UNIT_ID
   ```

   Replace the `YOUR_...` values with the production unit IDs from AdMob. The
   IPA falls back to test units if either production unit ID is missing or
   malformed.

8. Configure the required consent messages in AdMob Privacy & messaging and
   provide a privacy-options entry point if UMP requires one (the app shows it
   automatically when required).
9. Publish a privacy policy and accurately complete Apple App Privacy and
   Google Play Data safety disclosures for the ad SDK's data practices. Review
   your target regions, audience settings, and store policies before release.
10. Link the app to its public store listing in AdMob, set up and verify
   `app-ads.txt` on the developer website, and complete AdMob's app readiness
   review.

There are no CI/CD workflows in this repository. Any external release pipeline
must set `AD_DISTRIBUTION_ENV=production` only for production artifacts and use
the corresponding `play_internal`, `play_closed`, or `play_open` value for
testing artifacts. Never infer the Play track from release mode, signing, or
installation source. Build a fresh production artifact from source; promoting
a test-track AAB does not turn its test ad units into live units.

Never click live ads while validating the integration. Test ad units continue
to support the existing rewarded callbacks, revive, coin doubling, and
interstitial cadence without registering individual test devices.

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
