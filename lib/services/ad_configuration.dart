import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;

enum AdDistributionEnvironment {
  localDevelopment,
  playInternalTesting,
  playClosedTesting,
  playOpenTesting,
  production,
  testFallback;

  static AdDistributionEnvironment parse(String value) => switch (value) {
    'local' => AdDistributionEnvironment.localDevelopment,
    'play_internal' => AdDistributionEnvironment.playInternalTesting,
    'play_closed' => AdDistributionEnvironment.playClosedTesting,
    'play_open' => AdDistributionEnvironment.playOpenTesting,
    'production' => AdDistributionEnvironment.production,
    _ => AdDistributionEnvironment.testFallback,
  };
}

class AdUnitIds {
  const AdUnitIds({
    required this.rewarded,
    required this.interstitial,
    required this.banner,
  });

  final String rewarded;
  final String interstitial;
  final String banner;
}

class AdConfiguration {
  const AdConfiguration._({required this.environment, required this.unitIds});

  static const _buildEnvironment = String.fromEnvironment(
    'AD_DISTRIBUTION_ENV',
  );
  static const _androidRewardedProductionUnitId = String.fromEnvironment(
    'ADMOB_REWARDED_ANDROID',
    defaultValue: 'ca-app-pub-9822768977641107/1619557513',
  );
  static const _androidInterstitialProductionUnitId = String.fromEnvironment(
    'ADMOB_INTERSTITIAL_ANDROID',
    defaultValue: 'ca-app-pub-9822768977641107/8723574809',
  );
  static const _androidBannerProductionUnitId = String.fromEnvironment(
    'ADMOB_BANNER_ANDROID',
  );
  static const _iosRewardedProductionUnitId = String.fromEnvironment(
    'ADMOB_REWARDED_IOS',
  );
  static const _iosInterstitialProductionUnitId = String.fromEnvironment(
    'ADMOB_INTERSTITIAL_IOS',
  );
  static const _iosBannerProductionUnitId = String.fromEnvironment(
    'ADMOB_BANNER_IOS',
  );

  static const _androidTestUnitIds = AdUnitIds(
    rewarded: 'ca-app-pub-3940256099942544/5224354917',
    interstitial: 'ca-app-pub-3940256099942544/1033173712',
    banner: 'ca-app-pub-3940256099942544/6300978111',
  );
  static const _iosTestUnitIds = AdUnitIds(
    rewarded: 'ca-app-pub-3940256099942544/1712485313',
    interstitial: 'ca-app-pub-3940256099942544/4411468910',
    banner: 'ca-app-pub-3940256099942544/2934735716',
  );

  static final current = forBuild(
    distributionEnvironment: _buildEnvironment,
    platform: defaultTargetPlatform,
    androidRewardedProductionUnitId: _androidRewardedProductionUnitId,
    androidInterstitialProductionUnitId: _androidInterstitialProductionUnitId,
    androidBannerProductionUnitId: _androidBannerProductionUnitId,
    iosRewardedProductionUnitId: _iosRewardedProductionUnitId,
    iosInterstitialProductionUnitId: _iosInterstitialProductionUnitId,
    iosBannerProductionUnitId: _iosBannerProductionUnitId,
  );

  final AdDistributionEnvironment environment;
  final AdUnitIds unitIds;

  static AdConfiguration forBuild({
    required String distributionEnvironment,
    required TargetPlatform platform,
    String androidRewardedProductionUnitId = _androidRewardedProductionUnitId,
    String androidInterstitialProductionUnitId =
        _androidInterstitialProductionUnitId,
    String androidBannerProductionUnitId = _androidBannerProductionUnitId,
    String iosRewardedProductionUnitId = _iosRewardedProductionUnitId,
    String iosInterstitialProductionUnitId = _iosInterstitialProductionUnitId,
    String iosBannerProductionUnitId = _iosBannerProductionUnitId,
  }) {
    final environment = AdDistributionEnvironment.parse(
      distributionEnvironment,
    );
    final testIds =
        platform == TargetPlatform.iOS ? _iosTestUnitIds : _androidTestUnitIds;
    if (environment != AdDistributionEnvironment.production) {
      return AdConfiguration._(environment: environment, unitIds: testIds);
    }

    final productionIds =
        platform == TargetPlatform.iOS
            ? AdUnitIds(
              rewarded: iosRewardedProductionUnitId,
              interstitial: iosInterstitialProductionUnitId,
              banner: iosBannerProductionUnitId,
            )
            : AdUnitIds(
              rewarded: androidRewardedProductionUnitId,
              interstitial: androidInterstitialProductionUnitId,
              banner: androidBannerProductionUnitId,
            );
    return AdConfiguration._(
      environment: environment,
      unitIds: AdUnitIds(
        rewarded: _productionOrTest(productionIds.rewarded, testIds.rewarded),
        interstitial: _productionOrTest(
          productionIds.interstitial,
          testIds.interstitial,
        ),
        banner: _productionOrTest(productionIds.banner, testIds.banner),
      ),
    );
  }

  static String _productionOrTest(String productionId, String testId) {
    final id = productionId.trim();
    return RegExp(r'^ca-app-pub-\d+/\d+$').hasMatch(id) ? id : testId;
  }
}
