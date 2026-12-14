import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:one_more/services/ad_configuration.dart';

const _compiledDistributionEnvironment = String.fromEnvironment(
  'AD_DISTRIBUTION_ENV',
);

const _androidProductionIds = AdUnitIds(
  rewarded: 'ca-app-pub-1234567890123456/1000000001',
  interstitial: 'ca-app-pub-1234567890123456/1000000002',
  banner: 'ca-app-pub-1234567890123456/1000000003',
);
const _iosProductionIds = AdUnitIds(
  rewarded: 'ca-app-pub-1234567890123456/2000000001',
  interstitial: 'ca-app-pub-1234567890123456/2000000002',
  banner: 'ca-app-pub-1234567890123456/2000000003',
);

void main() {
  test(
    'compiled configuration uses test IDs unless production is explicit',
    () {
      final config = AdConfiguration.current;
      expect(
        config.environment,
        AdDistributionEnvironment.parse(_compiledDistributionEnvironment),
      );
      if (_compiledDistributionEnvironment != 'production') {
        expect(
          config.unitIds.rewarded,
          defaultTargetPlatform == TargetPlatform.iOS
              ? 'ca-app-pub-3940256099942544/1712485313'
              : 'ca-app-pub-3940256099942544/5224354917',
        );
      }
    },
  );

  test('local and Play testing distributions always use official test IDs', () {
    for (final environment in [
      'local',
      'play_internal',
      'play_closed',
      'play_open',
    ]) {
      final android = _configuration(
        environment,
        TargetPlatform.android,
        androidProductionIds: _androidProductionIds,
        iosProductionIds: _iosProductionIds,
      );
      final ios = _configuration(
        environment,
        TargetPlatform.iOS,
        androidProductionIds: _androidProductionIds,
        iosProductionIds: _iosProductionIds,
      );

      expect(
        android.unitIds.rewarded,
        'ca-app-pub-3940256099942544/5224354917',
      );
      expect(
        android.unitIds.interstitial,
        'ca-app-pub-3940256099942544/1033173712',
      );
      expect(android.unitIds.banner, 'ca-app-pub-3940256099942544/6300978111');
      expect(ios.unitIds.rewarded, 'ca-app-pub-3940256099942544/1712485313');
      expect(
        ios.unitIds.interstitial,
        'ca-app-pub-3940256099942544/4411468910',
      );
      expect(ios.unitIds.banner, 'ca-app-pub-3940256099942544/2934735716');
    }
  });

  test('only explicit production selects configured live unit IDs', () {
    final android = _configuration(
      'production',
      TargetPlatform.android,
      androidProductionIds: _androidProductionIds,
      iosProductionIds: _iosProductionIds,
    );
    final ios = _configuration(
      'production',
      TargetPlatform.iOS,
      androidProductionIds: _androidProductionIds,
      iosProductionIds: _iosProductionIds,
    );

    expect(android.environment, AdDistributionEnvironment.production);
    expect(android.unitIds.rewarded, _androidProductionIds.rewarded);
    expect(android.unitIds.interstitial, _androidProductionIds.interstitial);
    expect(android.unitIds.banner, _androidProductionIds.banner);
    expect(ios.environment, AdDistributionEnvironment.production);
    expect(ios.unitIds.rewarded, _iosProductionIds.rewarded);
    expect(ios.unitIds.interstitial, _iosProductionIds.interstitial);
    expect(ios.unitIds.banner, _iosProductionIds.banner);
  });

  test('missing or unrecognized environment safely selects test IDs', () {
    for (final environment in ['', 'release', 'Production', 'unknown']) {
      final config = _configuration(
        environment,
        TargetPlatform.android,
        androidProductionIds: _androidProductionIds,
        iosProductionIds: _iosProductionIds,
      );
      expect(config.environment, AdDistributionEnvironment.testFallback);
      expect(config.unitIds.rewarded, 'ca-app-pub-3940256099942544/5224354917');
      expect(
        config.unitIds.interstitial,
        'ca-app-pub-3940256099942544/1033173712',
      );
      expect(config.unitIds.banner, 'ca-app-pub-3940256099942544/6300978111');
    }
  });

  test(
    'missing or malformed production unit IDs safely fall back to test IDs',
    () {
      final config = AdConfiguration.forBuild(
        distributionEnvironment: 'production',
        platform: TargetPlatform.iOS,
        iosRewardedProductionUnitId: '',
        iosInterstitialProductionUnitId: 'not-an-ad-unit-id',
        iosBannerProductionUnitId: 'ca-app-pub-invalid/123',
      );

      expect(config.unitIds.rewarded, 'ca-app-pub-3940256099942544/1712485313');
      expect(
        config.unitIds.interstitial,
        'ca-app-pub-3940256099942544/4411468910',
      );
      expect(config.unitIds.banner, 'ca-app-pub-3940256099942544/2934735716');
    },
  );
}

AdConfiguration _configuration(
  String environment,
  TargetPlatform platform, {
  required AdUnitIds androidProductionIds,
  required AdUnitIds iosProductionIds,
}) => AdConfiguration.forBuild(
  distributionEnvironment: environment,
  platform: platform,
  androidRewardedProductionUnitId: androidProductionIds.rewarded,
  androidInterstitialProductionUnitId: androidProductionIds.interstitial,
  androidBannerProductionUnitId: androidProductionIds.banner,
  iosRewardedProductionUnitId: iosProductionIds.rewarded,
  iosInterstitialProductionUnitId: iosProductionIds.interstitial,
  iosBannerProductionUnitId: iosProductionIds.banner,
);
