// Flow: Mobile AdMob service implementing Banner, Interstitial cooldown, Rewarded, and App Open ads.
// Public: AdMobMobileService, createPlatformAdsService
// Depends: dart:async, dart:io, package:flutter/widgets.dart, package:google_mobile_ads/google_mobile_ads.dart, ads_service.dart
// CalledBy: ads_service.dart

import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart' as gma;

import '../config/monetization_config.dart';
import '../iap/iap_service.dart';
import 'ads_mock_service.dart';
import 'ads_service.dart';
import 'widgets/admob_banner_slot.dart';

/// Production Google AdMob implementation for Android and iOS.
class AdMobMobileService implements AdsService {
  AdMobMobileService({
    required this.config,
    required this.entitlements,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final MonetizationConfig config;
  final ValueListenable<EntitlementState> entitlements;
  final DateTime Function() _now;

  bool _initialized = false;
  bool _disposed = false;
  bool _showingFullscreen = false;
  bool _appOpenSuppressed = false;
  int _actionCounter = 0;
  DateTime? _lastInterstitialShownAt;

  gma.InterstitialAd? _interstitialAd;
  gma.RewardedAd? _rewardedAd;
  gma.AppOpenAd? _appOpenAd;

  int _interstitialRetries = 0;
  int _rewardedRetries = 0;
  int _appOpenRetries = 0;
  final List<Timer> _retryTimers = [];

  @override
  bool get isInitialized => _initialized;
  @override
  bool get isInterstitialReady => _interstitialAd != null;
  @override
  bool get isRewardedReady => _rewardedAd != null;
  @override
  bool get isAppOpenReady => _appOpenAd != null;

  @override
  Future<void> initialize() async {
    if (_initialized || _disposed) return;
    await gma.MobileAds.instance.initialize();
    _initialized = true;
    _loadInterstitial();
    _loadRewarded();
    if (config.preloadAppOpen) _loadAppOpen();
  }

  @override
  Widget buildBannerWidget(BuildContext context) {
    return AdMobBannerSlot(adUnitId: config.bannerAdUnitId);
  }

  @override
  Future<bool> showInterstitialIfReady({bool ignoreActionCount = false}) async {
    if (!_initialized || entitlements.value.isAdsRemoved || _showingFullscreen) {
      return false;
    }
    if (!ignoreActionCount) {
      _actionCounter += 1;
      if (_actionCounter < config.interstitialMinActions) return false;
    }
    final now = _now();
    final last = _lastInterstitialShownAt;
    if (last != null && now.difference(last) < config.interstitialCooldown) {
      return false;
    }
    final ad = _interstitialAd;
    if (ad == null) {
      _loadInterstitial();
      return false;
    }

    _interstitialAd = null;
    _showingFullscreen = true;
    _lastInterstitialShownAt = now;
    _actionCounter = 0;

    final completer = Completer<bool>();
    ad.fullScreenContentCallback = _fullscreenCallback(completer, _loadInterstitial);
    await ad.show();
    return completer.future;
  }

  @override
  Future<bool> showRewarded({
    required ValueChanged<RewardItem> onRewardEarned,
  }) async {
    if (!_initialized || _showingFullscreen) return false;
    if (entitlements.value.isAdsRemoved && !config.allowRewardedWhenAdsRemoved) {
      return false;
    }
    final ad = _rewardedAd;
    if (ad == null) {
      _loadRewarded();
      return false;
    }

    _rewardedAd = null;
    _showingFullscreen = true;
    final completer = Completer<bool>();
    ad.fullScreenContentCallback = _fullscreenCallback(completer, _loadRewarded);
    await ad.show(
      onUserEarnedReward: (_, reward) {
        onRewardEarned(RewardItem(amount: reward.amount, type: reward.type));
      },
    );
    return completer.future;
  }

  @override
  Future<bool> showAppOpenIfReady() async {
    if (!_initialized ||
        _appOpenSuppressed ||
        _showingFullscreen ||
        entitlements.value.isAdsRemoved) {
      return false;
    }
    final ad = _appOpenAd;
    if (ad == null) {
      _loadAppOpen();
      return false;
    }

    _appOpenAd = null;
    _showingFullscreen = true;
    final completer = Completer<bool>();
    ad.fullScreenContentCallback = _fullscreenCallback(completer, _loadAppOpen);
    await ad.show();
    return completer.future;
  }

  @override
  void setAppOpenSuppressed(bool suppressed) => _appOpenSuppressed = suppressed;

  gma.FullScreenContentCallback<T> _fullscreenCallback<T extends gma.Ad>(
    Completer<bool> completer,
    VoidCallback reload,
  ) {
    return gma.FullScreenContentCallback<T>(
      onAdDismissedFullScreenContent: (shown) {
        _showingFullscreen = false;
        unawaited(shown.dispose());
        reload();
        if (!completer.isCompleted) completer.complete(true);
      },
      onAdFailedToShowFullScreenContent: (shown, _) {
        _showingFullscreen = false;
        unawaited(shown.dispose());
        reload();
        if (!completer.isCompleted) completer.complete(false);
      },
    );
  }

  void _loadInterstitial() {
    if (_disposed || entitlements.value.isAdsRemoved || _interstitialAd != null) {
      return;
    }
    unawaited(
      gma.InterstitialAd.load(
        adUnitId: config.interstitialAdUnitId,
        request: const gma.AdRequest(),
        adLoadCallback: gma.InterstitialAdLoadCallback(
          onAdLoaded: (ad) {
            if (_disposed) {
              unawaited(ad.dispose());
              return;
            }
            _interstitialRetries = 0;
            _interstitialAd = ad;
          },
          onAdFailedToLoad: (_) {
            if (_interstitialRetries < 3) {
              _scheduleRetry(++_interstitialRetries, _loadInterstitial);
            }
          },
        ),
      ),
    );
  }

  void _loadRewarded() {
    if (_disposed || _rewardedAd != null) return;
    unawaited(
      gma.RewardedAd.load(
        adUnitId: config.rewardedAdUnitId,
        request: const gma.AdRequest(),
        rewardedAdLoadCallback: gma.RewardedAdLoadCallback(
          onAdLoaded: (ad) {
            if (_disposed) {
              unawaited(ad.dispose());
              return;
            }
            _rewardedRetries = 0;
            _rewardedAd = ad;
          },
          onAdFailedToLoad: (_) {
            if (_rewardedRetries < 3) {
              _scheduleRetry(++_rewardedRetries, _loadRewarded);
            }
          },
        ),
      ),
    );
  }

  void _loadAppOpen() {
    if (_disposed || entitlements.value.isAdsRemoved || _appOpenAd != null) {
      return;
    }
    unawaited(
      gma.AppOpenAd.load(
        adUnitId: config.appOpenAdUnitId,
        request: const gma.AdRequest(),
        adLoadCallback: gma.AppOpenAdLoadCallback(
          onAdLoaded: (ad) {
            if (_disposed) {
              unawaited(ad.dispose());
              return;
            }
            _appOpenRetries = 0;
            _appOpenAd = ad;
          },
          onAdFailedToLoad: (_) {
            if (_appOpenRetries < 3) {
              _scheduleRetry(++_appOpenRetries, _loadAppOpen);
            }
          },
        ),
      ),
    );
  }

  void _scheduleRetry(int attempt, VoidCallback loader) {
    if (_disposed) return;
    late final Timer timer;
    timer = Timer(Duration(seconds: 1 << attempt), () {
      _retryTimers.remove(timer);
      if (!_disposed) loader();
    });
    _retryTimers.add(timer);
  }

  @override
  void dispose() {
    _disposed = true;
    for (final timer in _retryTimers) {
      timer.cancel();
    }
    _retryTimers.clear();
    unawaited(_interstitialAd?.dispose());
    unawaited(_rewardedAd?.dispose());
    unawaited(_appOpenAd?.dispose());
    _interstitialAd = null;
    _rewardedAd = null;
    _appOpenAd = null;
  }
}

AdsService createPlatformAdsService({
  required MonetizationConfig config,
  required ValueListenable<EntitlementState> entitlements,
  DateTime Function()? now,
}) {
  final isMobile = !kIsWeb && (Platform.isAndroid || Platform.isIOS);
  if (config.useMockServices || !isMobile) {
    return AdsMockService(config: config, entitlements: entitlements, now: now);
  }
  return AdMobMobileService(
    config: config,
    entitlements: entitlements,
    now: now,
  );
}
