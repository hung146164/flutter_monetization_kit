// Flow: Web and offline test Ads implementation enforcing real cooldown and entitlement rules.
// Public: AdsMockService, createPlatformAdsService
// Depends: package:material_ui/material_ui.dart, ../config/monetization_config.dart, ../iap/iap_service.dart, ads_service.dart
// CalledBy: ads_service.dart, admob_mobile_service.dart, tests

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../config/monetization_config.dart';
import '../iap/iap_service.dart';
import 'ads_service.dart';

/// Pure-Dart mock Ads service for Web Preview, Desktop, and `--network none` testing.
class AdsMockService implements AdsService {
  AdsMockService({
    required this.config,
    required this.entitlements,
    DateTime Function()? now,
    this.autoLoadAds = true,
    this.mockReward = const RewardItem(amount: 1, type: 'reward'),
  }) : _now = now ?? DateTime.now;

  final MonetizationConfig config;
  final ValueListenable<EntitlementState> entitlements;
  final DateTime Function() _now;
  final bool autoLoadAds;
  final RewardItem mockReward;

  bool _initialized = false;
  bool _interstitialReady = false;
  bool _rewardedReady = false;
  bool _appOpenReady = false;
  bool _appOpenSuppressed = false;
  int _actionCounter = 0;
  DateTime? _lastInterstitialShownAt;

  int interstitialShownCount = 0;
  int rewardedShownCount = 0;
  int appOpenShownCount = 0;

  @override
  bool get isInitialized => _initialized;

  @override
  bool get isInterstitialReady => _interstitialReady;

  @override
  bool get isRewardedReady => _rewardedReady;

  @override
  bool get isAppOpenReady => _appOpenReady;

  @override
  Future<void> initialize() async {
    _initialized = true;
    if (autoLoadAds) {
      _interstitialReady = !entitlements.value.isAdsRemoved;
      _rewardedReady = true;
      _appOpenReady = config.preloadAppOpen && !entitlements.value.isAdsRemoved;
    }
  }

  @override
  Widget buildBannerWidget(BuildContext context) {
    return Container(
      key: const Key('smart_ad_banner_mock'),
      height: 50,
      width: double.infinity,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        border: Border(
          top: BorderSide(color: Theme.of(context).dividerColor),
        ),
      ),
      child: Text(
        'Test Banner (${config.bannerAdUnitId.split('/').last})',
        style: Theme.of(context).textTheme.labelMedium,
      ),
    );
  }

  @override
  Future<bool> showInterstitialIfReady({bool ignoreActionCount = false}) async {
    if (!_initialized || entitlements.value.isAdsRemoved) {
      return false;
    }
    if (!ignoreActionCount) {
      _actionCounter += 1;
      if (_actionCounter < config.interstitialMinActions) {
        return false;
      }
    }
    final currentTime = _now();
    final lastShown = _lastInterstitialShownAt;
    if (lastShown != null &&
        currentTime.difference(lastShown) < config.interstitialCooldown) {
      return false;
    }
    if (!_interstitialReady) {
      return false;
    }

    _lastInterstitialShownAt = currentTime;
    _actionCounter = 0;
    interstitialShownCount += 1;
    _interstitialReady = autoLoadAds;
    return true;
  }

  @override
  Future<bool> showRewarded({
    required ValueChanged<RewardItem> onRewardEarned,
  }) async {
    if (!_initialized) return false;
    if (entitlements.value.isAdsRemoved && !config.allowRewardedWhenAdsRemoved) {
      return false;
    }
    if (!_rewardedReady) return false;

    rewardedShownCount += 1;
    onRewardEarned(mockReward);
    _rewardedReady = autoLoadAds;
    return true;
  }

  @override
  Future<bool> showAppOpenIfReady() async {
    if (!_initialized ||
        _appOpenSuppressed ||
        entitlements.value.isAdsRemoved ||
        !_appOpenReady) {
      return false;
    }
    appOpenShownCount += 1;
    _appOpenReady = autoLoadAds;
    return true;
  }

  @override
  void setAppOpenSuppressed(bool suppressed) {
    _appOpenSuppressed = suppressed;
  }

  @override
  void dispose() {
    _initialized = false;
  }
}

AdsService createPlatformAdsService({
  required MonetizationConfig config,
  required ValueListenable<EntitlementState> entitlements,
  DateTime Function()? now,
}) {
  return AdsMockService(
    config: config,
    entitlements: entitlements,
    now: now,
  );
}
