// Flow: Unit tests guaranteeing debug safety with Google Test Ad IDs and release ID resolution.
// Public: main
// Depends: package:flutter/foundation.dart, package:flutter_test/flutter_test.dart, package:flutter_monetization_kit/flutter_monetization_kit.dart
// CalledBy: flutter test

import 'package:flutter/foundation.dart';
import 'package:flutter_monetization_kit/flutter_monetization_kit.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('MonetizationConfig ID safety', () {
    const prodAndroid = PlatformAdUnits(
      banner: 'ca-app-pub-1111111111111111/1000000001',
      interstitial: 'ca-app-pub-1111111111111111/1000000002',
      rewarded: 'ca-app-pub-1111111111111111/1000000003',
      appOpen: 'ca-app-pub-1111111111111111/1000000004',
    );
    const prodIos = PlatformAdUnits(
      banner: 'ca-app-pub-1111111111111111/2000000001',
      interstitial: 'ca-app-pub-1111111111111111/2000000002',
      rewarded: 'ca-app-pub-1111111111111111/2000000003',
      appOpen: 'ca-app-pub-1111111111111111/2000000004',
    );

    test('debug mode always enforces Google Test Ad IDs even with prod IDs', () {
      final androidDebug = MonetizationConfig(
        androidAdUnits: prodAndroid,
        iosAdUnits: prodIos,
        isDebugOverride: true,
        platformOverride: TargetPlatform.android,
      );
      expect(androidDebug.bannerAdUnitId, GoogleTestAdIds.androidBanner);
      expect(
        androidDebug.interstitialAdUnitId,
        GoogleTestAdIds.androidInterstitial,
      );
      expect(androidDebug.rewardedAdUnitId, GoogleTestAdIds.androidRewarded);
      expect(androidDebug.appOpenAdUnitId, GoogleTestAdIds.androidAppOpen);
      expect(androidDebug.isUsingTestAdIds, isTrue);

      final iosDebug = MonetizationConfig(
        androidAdUnits: prodAndroid,
        iosAdUnits: prodIos,
        isDebugOverride: true,
        platformOverride: TargetPlatform.iOS,
      );
      expect(iosDebug.bannerAdUnitId, GoogleTestAdIds.iosBanner);
      expect(iosDebug.interstitialAdUnitId, GoogleTestAdIds.iosInterstitial);
      expect(iosDebug.rewardedAdUnitId, GoogleTestAdIds.iosRewarded);
      expect(iosDebug.appOpenAdUnitId, GoogleTestAdIds.iosAppOpen);
      expect(iosDebug.isUsingTestAdIds, isTrue);
    });

    test('release mode uses real IDs when provided', () {
      final androidRelease = MonetizationConfig(
        androidAdUnits: prodAndroid,
        iosAdUnits: prodIos,
        isDebugOverride: false,
        platformOverride: TargetPlatform.android,
      );
      expect(androidRelease.bannerAdUnitId, prodAndroid.banner);
      expect(androidRelease.interstitialAdUnitId, prodAndroid.interstitial);
      expect(androidRelease.rewardedAdUnitId, prodAndroid.rewarded);
      expect(androidRelease.appOpenAdUnitId, prodAndroid.appOpen);
      expect(androidRelease.isUsingTestAdIds, isFalse);

      final iosRelease = MonetizationConfig(
        androidAdUnits: prodAndroid,
        iosAdUnits: prodIos,
        isDebugOverride: false,
        platformOverride: TargetPlatform.iOS,
      );
      expect(iosRelease.bannerAdUnitId, prodIos.banner);
      expect(iosRelease.appOpenAdUnitId, prodIos.appOpen);
      expect(iosRelease.isUsingTestAdIds, isFalse);
    });

    test('release mode falls back to test IDs unless strictReleaseIds is true', () {
      final permissive = MonetizationConfig(
        isDebugOverride: false,
        platformOverride: TargetPlatform.android,
      );
      expect(permissive.bannerAdUnitId, GoogleTestAdIds.androidBanner);
      expect(permissive.isUsingTestAdIds, isTrue);

      final strict = MonetizationConfig(
        isDebugOverride: false,
        strictReleaseIds: true,
        platformOverride: TargetPlatform.android,
      );
      expect(() => strict.bannerAdUnitId, throwsStateError);
      expect(() => strict.interstitialAdUnitId, throwsStateError);
    });

    test('fromEnvironment resolves safely with empty defaults', () {
      final config = MonetizationConfig.fromEnvironment(
        isDebugOverride: true,
        platformOverride: TargetPlatform.android,
      );
      expect(config.bannerAdUnitId, GoogleTestAdIds.androidBanner);
      expect(config.removeAdsProductIds, contains('remove_ads'));
    });
  });
}
