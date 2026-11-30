// Flow: Unit tests for interstitial cooldown, action cap, rewarded callback, and VIP ad gating.
// Public: main
// Depends: package:flutter/foundation.dart, package:flutter_test/flutter_test.dart, package:flutter_monetization_kit/flutter_monetization_kit.dart
// CalledBy: flutter test

import 'package:flutter/foundation.dart';
import 'package:flutter_monetization_kit/flutter_monetization_kit.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Ads cooldown and entitlement gating', () {
    test('interstitial respects cooldown duration via fake clock', () async {
      var now = DateTime.utc(2026, 1, 1, 12, 0, 0);
      final entitlements = ValueNotifier(const EntitlementState.empty());
      addTearDown(entitlements.dispose);

      final ads = AdsMockService(
        config: const MonetizationConfig(
          interstitialCooldown: Duration(seconds: 60),
          interstitialMinActions: 1,
        ),
        entitlements: entitlements,
        now: () => now,
      );
      await ads.initialize();
      addTearDown(ads.dispose);

      expect(await ads.showInterstitialIfReady(), isTrue);
      expect(ads.interstitialShownCount, 1);

      // Immediate retry blocked
      expect(await ads.showInterstitialIfReady(), isFalse);
      expect(ads.interstitialShownCount, 1);

      // 30s later still blocked
      now = now.add(const Duration(seconds: 30));
      expect(await ads.showInterstitialIfReady(), isFalse);
      expect(ads.interstitialShownCount, 1);

      // 60s elapsed -> allowed again
      now = now.add(const Duration(seconds: 30));
      expect(await ads.showInterstitialIfReady(), isTrue);
      expect(ads.interstitialShownCount, 2);
    });

    test('interstitial respects minActions frequency cap', () async {
      final entitlements = ValueNotifier(const EntitlementState.empty());
      addTearDown(entitlements.dispose);

      final ads = AdsMockService(
        config: const MonetizationConfig(
          interstitialCooldown: Duration.zero,
          interstitialMinActions: 3,
        ),
        entitlements: entitlements,
      );
      await ads.initialize();
      addTearDown(ads.dispose);

      expect(await ads.showInterstitialIfReady(), isFalse);
      expect(await ads.showInterstitialIfReady(), isFalse);
      expect(await ads.showInterstitialIfReady(), isTrue);
      expect(ads.interstitialShownCount, 1);
    });

    test('isAdsRemoved blocks interstitial & appOpen while allowing rewarded', () async {
      final entitlements = ValueNotifier(
        const EntitlementState(isAdsRemoved: true, isPro: true),
      );
      addTearDown(entitlements.dispose);

      final ads = AdsMockService(
        config: const MonetizationConfig(allowRewardedWhenAdsRemoved: true),
        entitlements: entitlements,
      );
      await ads.initialize();
      addTearDown(ads.dispose);

      expect(await ads.showInterstitialIfReady(), isFalse);
      expect(await ads.showAppOpenIfReady(), isFalse);

      RewardItem? earned;
      final shown = await ads.showRewarded(onRewardEarned: (r) => earned = r);
      expect(shown, isTrue);
      expect(earned?.amount, 1);
    });

    test('app open ad obeys suppression guard', () async {
      final entitlements = ValueNotifier(const EntitlementState.empty());
      addTearDown(entitlements.dispose);

      final ads = AdsMockService(
        config: const MonetizationConfig(preloadAppOpen: true),
        entitlements: entitlements,
      );
      await ads.initialize();
      addTearDown(ads.dispose);

      ads.setAppOpenSuppressed(true);
      expect(await ads.showAppOpenIfReady(), isFalse);

      ads.setAppOpenSuppressed(false);
      expect(await ads.showAppOpenIfReady(), isTrue);
      expect(ads.appOpenShownCount, 1);
    });
  });
}
