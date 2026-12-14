import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:google_mobile_ads/src/ad_instance_manager.dart';
import 'package:google_mobile_ads/src/ump/user_messaging_codec.dart';
import 'package:one_more/services/ad_configuration.dart';
import 'package:one_more/services/ads_service.dart';

class _NoFillError extends LoadAdError {
  _NoFillError() : super(3, 'test', 'No fill', null);
}

void main() {
  test('interstitial cadence skips first two completed runs', () {
    expect(AdsService.shouldShowInterstitialAfterRun(0), isFalse);
    expect(AdsService.shouldShowInterstitialAfterRun(1), isFalse);
    expect(AdsService.shouldShowInterstitialAfterRun(2), isFalse);
    expect(AdsService.shouldShowInterstitialAfterRun(3), isTrue);
    expect(AdsService.shouldShowInterstitialAfterRun(4), isFalse);
    expect(AdsService.shouldShowInterstitialAfterRun(6), isTrue);
  });

  testWidgets(
    'failed ad loads can be retried without duplicate requests',
    (tester) async {
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final adsChannel = instanceManager.channel;
      final consentChannel = MethodChannel(
        'plugins.flutter.io/google_mobile_ads/ump',
        StandardMethodCodec(UserMessagingCodec()),
      );
      final rewardedIds = <int>[];
      final interstitialIds = <int>[];
      final rewardedUnitIds = <String>[];
      final interstitialUnitIds = <String>[];
      var allowed = true;

      messenger.setMockMethodCallHandler(adsChannel, (call) async {
        switch (call.method) {
          case 'MobileAds#initialize':
            return InitializationStatus({});
          case 'loadRewardedAd':
            rewardedIds.add(call.arguments['adId'] as int);
            rewardedUnitIds.add(call.arguments['adUnitId'] as String);
          case 'loadInterstitialAd':
            interstitialIds.add(call.arguments['adId'] as int);
            interstitialUnitIds.add(call.arguments['adUnitId'] as String);
        }
        return null;
      });
      messenger.setMockMethodCallHandler(consentChannel, (call) async {
        switch (call.method) {
          case 'ConsentInformation#canRequestAds':
            return allowed;
          case 'ConsentInformation#getPrivacyOptionsRequirementStatus':
            return 0;
          default:
            return null;
        }
      });
      addTearDown(() {
        messenger.setMockMethodCallHandler(adsChannel, null);
        messenger.setMockMethodCallHandler(consentChannel, null);
      });

      Future<void> adEvent(int id, String event, [LoadAdError? error]) async {
        final data = adsChannel.codec.encodeMethodCall(
          MethodCall('onAdEvent', {
            'adId': id,
            'eventName': event,
            if (error != null) 'loadAdError': error,
          }),
        );
        await messenger.handlePlatformMessage(adsChannel.name, data, (_) {});
      }

      final service = AdsService.instance;
      await service.initialize();
      await tester.pump();
      await tester.pump();
      expect(rewardedIds, hasLength(1));
      expect(interstitialIds, hasLength(1));
      expect(rewardedUnitIds, [AdConfiguration.current.unitIds.rewarded]);
      expect(interstitialUnitIds, [
        AdConfiguration.current.unitIds.interstitial,
      ]);
      expect(service.rewardedAdStatus.value, RewardedAdStatus.loading);

      await adEvent(rewardedIds.last, 'onAdFailedToLoad', _NoFillError());
      await adEvent(interstitialIds.last, 'onAdFailedToLoad', _NoFillError());
      expect(service.rewardedAdStatus.value, RewardedAdStatus.unavailable);
      service.retryAds();
      service.retryAds();
      await tester.pump();
      expect(rewardedIds, hasLength(2));
      expect(interstitialIds, hasLength(2));
      expect(service.rewardedAdStatus.value, RewardedAdStatus.loading);

      await adEvent(rewardedIds.last, 'onAdLoaded');
      expect(service.rewardedAdStatus.value, RewardedAdStatus.ready);
      service.retryAds();
      await tester.pump();
      expect(rewardedIds, hasLength(2));
      expect(interstitialIds, hasLength(2));

      allowed = false;
      await service.showPrivacyOptions();
      expect(service.rewardedAdStatus.value, RewardedAdStatus.unavailable);
      service.retryAds();
      await tester.pump();
      expect(rewardedIds, hasLength(2));
      expect(interstitialIds, hasLength(2));
    },
    variant: TargetPlatformVariant({TargetPlatform.android}),
  );
}
