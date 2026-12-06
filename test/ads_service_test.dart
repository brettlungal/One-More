import 'package:flutter_test/flutter_test.dart';
import 'package:one_more/services/ads_service.dart';

void main() {
  test('interstitial cadence skips first two completed runs', () {
    expect(AdsService.shouldShowInterstitialAfterRun(0), isFalse);
    expect(AdsService.shouldShowInterstitialAfterRun(1), isFalse);
    expect(AdsService.shouldShowInterstitialAfterRun(2), isFalse);
    expect(AdsService.shouldShowInterstitialAfterRun(3), isTrue);
    expect(AdsService.shouldShowInterstitialAfterRun(4), isFalse);
    expect(AdsService.shouldShowInterstitialAfterRun(6), isTrue);
  });
}
