import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

enum RewardedAdStatus { loading, ready, unavailable }

class AdsService {
  AdsService._();

  static final AdsService instance = AdsService._();

  static const _androidRewardedUnitId = String.fromEnvironment(
    'ADMOB_REWARDED_ANDROID',
    defaultValue:
        kReleaseMode
            ? 'ca-app-pub-9822768977641107/1619557513'
            : 'ca-app-pub-3940256099942544/5224354917',
  );
  static const _iosRewardedUnitId = String.fromEnvironment(
    'ADMOB_REWARDED_IOS',
    defaultValue: 'ca-app-pub-3940256099942544/1712485313',
  );
  static const _androidInterstitialUnitId = String.fromEnvironment(
    'ADMOB_INTERSTITIAL_ANDROID',
    defaultValue:
        kReleaseMode
            ? 'ca-app-pub-9822768977641107/8723574809'
            : 'ca-app-pub-3940256099942544/1033173712',
  );
  static const _iosInterstitialUnitId = String.fromEnvironment(
    'ADMOB_INTERSTITIAL_IOS',
    defaultValue: 'ca-app-pub-3940256099942544/4411468910',
  );
  static const _interstitialRunInterval = 3;

  final ValueNotifier<RewardedAdStatus> rewardedAdStatus = ValueNotifier(
    RewardedAdStatus.unavailable,
  );
  final ValueNotifier<bool> privacyOptionsRequiredNotifier = ValueNotifier(
    false,
  );
  RewardedAd? _rewardedAd;
  InterstitialAd? _interstitialAd;
  bool _rewardedAdLoading = false;
  bool _interstitialAdLoading = false;
  bool _initializationStarted = false;
  bool _canRequestAds = false;

  bool get canRetryAds => _canRequestAds;

  static bool shouldShowInterstitialAfterRun(int completedRuns) =>
      completedRuns > 0 && completedRuns % _interstitialRunInterval == 0;

  bool get _isSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  Future<void> initialize() async {
    if (!_isSupported || _initializationStarted) return;
    _initializationStarted = true;
    rewardedAdStatus.value = RewardedAdStatus.loading;

    try {
      await MobileAds.instance.initialize();
      ConsentInformation.instance.requestConsentInfoUpdate(
        ConsentRequestParameters(),
        () {
          unawaited(_finishConsentUpdate());
        },
        (error) {
          debugPrint('Ad consent update failed: $error');
          unawaited(_useSavedConsent());
        },
      );
    } on Object catch (error, stackTrace) {
      debugPrint('Ad SDK initialization failed: $error\n$stackTrace');
      rewardedAdStatus.value = RewardedAdStatus.unavailable;
    }
  }

  Future<void> _finishConsentUpdate() async {
    try {
      await ConsentForm.loadAndShowConsentFormIfRequired((error) {
        if (error != null) {
          debugPrint('Ad consent form failed: $error');
        }
      });
      await _refreshPrivacyOptionsStatus();
      await _requestAdsIfAllowed();
    } on Object catch (error, stackTrace) {
      debugPrint('Could not complete ad consent flow: $error\n$stackTrace');
      await _useSavedConsent();
    }
  }

  Future<void> _useSavedConsent() async {
    try {
      await _refreshPrivacyOptionsStatus();
      await _requestAdsIfAllowed();
    } on Object catch (error, stackTrace) {
      debugPrint('Could not read saved ad consent: $error\n$stackTrace');
      rewardedAdStatus.value = RewardedAdStatus.unavailable;
    }
  }

  Future<void> _requestAdsIfAllowed() async {
    final allowed = await ConsentInformation.instance.canRequestAds();
    _canRequestAds = allowed;
    if (allowed) {
      _loadRewardedAd();
      _loadInterstitialAd();
    } else {
      final ad = _rewardedAd;
      _rewardedAd = null;
      rewardedAdStatus.value = RewardedAdStatus.unavailable;
      ad?.dispose();
      final interstitialAd = _interstitialAd;
      _interstitialAd = null;
      interstitialAd?.dispose();
    }
  }

  Future<void> _refreshPrivacyOptionsStatus() async {
    try {
      privacyOptionsRequiredNotifier.value =
          await ConsentInformation.instance
              .getPrivacyOptionsRequirementStatus() ==
          PrivacyOptionsRequirementStatus.required;
    } on Object catch (error, stackTrace) {
      debugPrint(
        'Could not read ad privacy options status: $error\n$stackTrace',
      );
    }
  }

  Future<void> showPrivacyOptions() async {
    if (!_isSupported || !_initializationStarted) return;
    try {
      await ConsentForm.showPrivacyOptionsForm((error) {
        if (error != null) {
          debugPrint('Ad privacy options form failed: $error');
        }
      });
      await _refreshPrivacyOptionsStatus();
      await _requestAdsIfAllowed();
    } on Object catch (error, stackTrace) {
      debugPrint('Could not show ad privacy options: $error\n$stackTrace');
      rethrow;
    }
  }

  Future<bool> showRewardedAd() async {
    final ad = _rewardedAd;
    if (ad == null || !_canRequestAds) return false;
    _rewardedAd = null;
    rewardedAdStatus.value = RewardedAdStatus.loading;

    final completer = Completer<bool>();
    var earnedReward = false;
    ad.fullScreenContentCallback = FullScreenContentCallback<RewardedAd>(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        _loadRewardedAd();
        if (!completer.isCompleted) completer.complete(earnedReward);
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        debugPrint('Rewarded ad failed to show: $error');
        ad.dispose();
        _loadRewardedAd();
        if (!completer.isCompleted) completer.complete(false);
      },
    );

    try {
      await ad.show(
        onUserEarnedReward: (adWithoutView, reward) {
          earnedReward = true;
        },
      );
    } on Object catch (error, stackTrace) {
      debugPrint('Rewarded ad show failed: $error\n$stackTrace');
      ad.dispose();
      _loadRewardedAd();
      if (!completer.isCompleted) completer.complete(false);
    }
    return completer.future;
  }

  Future<void> showInterstitialAd() async {
    final ad = _interstitialAd;
    if (ad == null || !_canRequestAds) return;
    _interstitialAd = null;

    final completer = Completer<void>();
    ad.fullScreenContentCallback = FullScreenContentCallback<InterstitialAd>(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        _loadInterstitialAd();
        if (!completer.isCompleted) completer.complete();
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        debugPrint('Interstitial ad failed to show: $error');
        ad.dispose();
        _loadInterstitialAd();
        if (!completer.isCompleted) completer.complete();
      },
    );

    try {
      await ad.show();
    } on Object catch (error, stackTrace) {
      debugPrint('Interstitial ad show failed: $error\n$stackTrace');
      ad.dispose();
      _loadInterstitialAd();
      if (!completer.isCompleted) completer.complete();
    }
    await completer.future;
  }

  void retryAds() {
    if (!_canRequestAds) return;
    _loadRewardedAd();
    _loadInterstitialAd();
  }

  Future<void> _loadRewardedAd() async {
    if (!_isSupported ||
        !_canRequestAds ||
        _rewardedAd != null ||
        _rewardedAdLoading) {
      return;
    }
    _rewardedAdLoading = true;
    rewardedAdStatus.value = RewardedAdStatus.loading;
    final adUnitId =
        defaultTargetPlatform == TargetPlatform.iOS
            ? _iosRewardedUnitId
            : _androidRewardedUnitId;
    try {
      await RewardedAd.load(
        adUnitId: adUnitId,
        request: const AdRequest(),
        rewardedAdLoadCallback: RewardedAdLoadCallback(
          onAdLoaded: (ad) {
            _rewardedAdLoading = false;
            if (!_canRequestAds) {
              ad.dispose();
              return;
            }
            _rewardedAd = ad;
            rewardedAdStatus.value = RewardedAdStatus.ready;
          },
          onAdFailedToLoad: (error) {
            _rewardedAdLoading = false;
            rewardedAdStatus.value = RewardedAdStatus.unavailable;
            debugPrint('Rewarded ad failed to load: $error');
          },
        ),
      );
    } on Object catch (error, stackTrace) {
      _rewardedAdLoading = false;
      rewardedAdStatus.value = RewardedAdStatus.unavailable;
      debugPrint('Rewarded ad request failed: $error\n$stackTrace');
    }
  }

  Future<void> _loadInterstitialAd() async {
    if (!_isSupported ||
        !_canRequestAds ||
        _interstitialAd != null ||
        _interstitialAdLoading) {
      return;
    }
    _interstitialAdLoading = true;
    final adUnitId =
        defaultTargetPlatform == TargetPlatform.iOS
            ? _iosInterstitialUnitId
            : _androidInterstitialUnitId;
    try {
      await InterstitialAd.load(
        adUnitId: adUnitId,
        request: const AdRequest(),
        adLoadCallback: InterstitialAdLoadCallback(
          onAdLoaded: (ad) {
            _interstitialAdLoading = false;
            if (!_canRequestAds) {
              ad.dispose();
              return;
            }
            _interstitialAd = ad;
          },
          onAdFailedToLoad: (error) {
            _interstitialAdLoading = false;
            debugPrint('Interstitial ad failed to load: $error');
          },
        ),
      );
    } on Object catch (error, stackTrace) {
      _interstitialAdLoading = false;
      debugPrint('Interstitial ad request failed: $error\n$stackTrace');
    }
  }
}
