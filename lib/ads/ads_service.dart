// Flow: Ads contract and conditional factory selecting AdMob on mobile IO or mock on Web/tests.
// Public: AdsService, RewardItem, createAdsService
// Depends: package:flutter/foundation.dart, package:flutter/widgets.dart, ../config/monetization_config.dart, ../iap/iap_service.dart
// CalledBy: flutter_monetization_kit.dart, smart_ad_banner.dart, tests

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../config/monetization_config.dart';
import '../iap/iap_service.dart';
import 'ads_mock_service.dart'
    if (dart.library.io) 'admob_mobile_service.dart' as impl;

/// Reward granted after completing a Rewarded ad.
@immutable
class RewardItem {
  const RewardItem({required this.amount, required this.type});

  final num amount;
  final String type;
}

/// Platform-agnostic Ads contract supporting Banner, Interstitial, Rewarded, and App Open.
abstract class AdsService {
  bool get isInitialized;
  bool get isInterstitialReady;
  bool get isRewardedReady;
  bool get isAppOpenReady;

  Future<void> initialize();
  Widget buildBannerWidget(BuildContext context);
  Future<bool> showInterstitialIfReady({bool ignoreActionCount = false});
  Future<bool> showRewarded({required ValueChanged<RewardItem> onRewardEarned});
  Future<bool> showAppOpenIfReady();
  void setAppOpenSuppressed(bool suppressed);
  void dispose();
}

/// Creates a platform-appropriate [AdsService] without importing native SDKs on Web.
AdsService createAdsService({
  required MonetizationConfig config,
  required ValueListenable<EntitlementState> entitlements,
  DateTime Function()? now,
}) {
  return impl.createPlatformAdsService(
    config: config,
    entitlements: entitlements,
    now: now,
  );
}
