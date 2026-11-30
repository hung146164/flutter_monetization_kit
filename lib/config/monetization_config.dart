// Flow: Central monetization configuration and safe debug/release ID resolution.
// Public: MonetizationConfig, GoogleTestAdIds, PlatformAdUnits, IapBackend, IapProductSpec, IapProductType
// Depends: package:flutter/foundation.dart
// CalledBy: flutter_monetization_kit.dart, ump_consent_manager.dart, ads_service.dart, iap_service.dart

import 'package:flutter/foundation.dart';

/// Official Google AdMob test App IDs and Ad Unit IDs used safely in debug builds.
abstract final class GoogleTestAdIds {
  static const String androidAppId = 'ca-app-pub-3940256099942544~3347511713';
  static const String iosAppId = 'ca-app-pub-3940256099942544~1458002511';

  static const String androidBanner = 'ca-app-pub-3940256099942544/6300978111';
  static const String androidInterstitial = 'ca-app-pub-3940256099942544/1033173712';
  static const String androidRewarded = 'ca-app-pub-3940256099942544/5224354917';
  static const String androidAppOpen = 'ca-app-pub-3940256099942544/9257395921';

  static const String iosBanner = 'ca-app-pub-3940256099942544/2934735716';
  static const String iosInterstitial = 'ca-app-pub-3940256099942544/4411468910';
  static const String iosRewarded = 'ca-app-pub-3940256099942544/1712485313';
  static const String iosAppOpen = 'ca-app-pub-3940256099942544/5575463023';
}

/// Billing backend selection for IAP operations.
enum IapBackend { directStore, revenueCat, mock }

/// Store product lifecycle category.
enum IapProductType { nonConsumable, subscription, consumable }

/// Per-platform production AdMob unit identifiers.
@immutable
class PlatformAdUnits {
  const PlatformAdUnits({
    this.banner,
    this.interstitial,
    this.rewarded,
    this.appOpen,
  });

  final String? banner;
  final String? interstitial;
  final String? rewarded;
  final String? appOpen;
}

/// Declarative SKU specification shared across Direct Store, RevenueCat, and Paywall UI.
@immutable
class IapProductSpec {
  const IapProductSpec({
    required this.id,
    required this.title,
    this.type = IapProductType.nonConsumable,
    this.description = '',
    this.fallbackPrice = r'$2.99',
    this.grantsRemoveAds = true,
    this.grantsPro = true,
    this.badge,
  });

  final String id;
  final IapProductType type;
  final String title;
  final String description;
  final String fallbackPrice;
  final bool grantsRemoveAds;
  final bool grantsPro;
  final String? badge;
}

/// Immutable configuration passed to `MonetizationKit.init`.
@immutable
class MonetizationConfig {
  const MonetizationConfig({
    this.androidAdUnits = const PlatformAdUnits(),
    this.iosAdUnits = const PlatformAdUnits(),
    this.products = const [
      IapProductSpec(
        id: 'remove_ads',
        title: 'Remove Ads',
        description: 'Remove all banner, interstitial, and app open ads.',
        fallbackPrice: r'$2.99',
      ),
    ],
    this.iapBackend = IapBackend.directStore,
    this.interstitialCooldown = const Duration(seconds: 60),
    this.interstitialMinActions = 1,
    this.allowRewardedWhenAdsRemoved = true,
    this.preloadAppOpen = true,
    this.revenueCatAndroidApiKey = '',
    this.revenueCatIosApiKey = '',
    this.revenueCatEntitlementId = 'pro',
    this.revenueCatBridge,
    this.termsUrl,
    this.privacyUrl,
    this.useMockServices = false,
    this.strictReleaseIds = false,
    @visibleForTesting this.isDebugOverride,
    @visibleForTesting this.platformOverride,
  });

  /// Reads real production AdMob IDs and RevenueCat keys from `--dart-define`.
  factory MonetizationConfig.fromEnvironment({
    List<IapProductSpec> products = const [
      IapProductSpec(
        id: 'remove_ads',
        title: 'Remove Ads',
        description: 'Remove all banner, interstitial, and app open ads.',
        fallbackPrice: r'$2.99',
      ),
    ],
    IapBackend iapBackend = IapBackend.directStore,
    Duration interstitialCooldown = const Duration(seconds: 60),
    int interstitialMinActions = 1,
    bool allowRewardedWhenAdsRemoved = true,
    bool preloadAppOpen = true,
    String revenueCatEntitlementId = 'pro',
    Object? revenueCatBridge,
    String? termsUrl,
    String? privacyUrl,
    bool strictReleaseIds = false,
    bool? useMockServices,
    @visibleForTesting bool? isDebugOverride,
    @visibleForTesting TargetPlatform? platformOverride,
  }) {
    const envMock = bool.fromEnvironment('MONETIZATION_USE_MOCK');
    return MonetizationConfig(
      androidAdUnits: const PlatformAdUnits(
        banner: String.fromEnvironment('ADMOB_ANDROID_BANNER_ID'),
        interstitial: String.fromEnvironment('ADMOB_ANDROID_INTERSTITIAL_ID'),
        rewarded: String.fromEnvironment('ADMOB_ANDROID_REWARDED_ID'),
        appOpen: String.fromEnvironment('ADMOB_ANDROID_APP_OPEN_ID'),
      ),
      iosAdUnits: const PlatformAdUnits(
        banner: String.fromEnvironment('ADMOB_IOS_BANNER_ID'),
        interstitial: String.fromEnvironment('ADMOB_IOS_INTERSTITIAL_ID'),
        rewarded: String.fromEnvironment('ADMOB_IOS_REWARDED_ID'),
        appOpen: String.fromEnvironment('ADMOB_IOS_APP_OPEN_ID'),
      ),
      products: products,
      iapBackend: iapBackend,
      interstitialCooldown: interstitialCooldown,
      interstitialMinActions: interstitialMinActions,
      allowRewardedWhenAdsRemoved: allowRewardedWhenAdsRemoved,
      preloadAppOpen: preloadAppOpen,
      revenueCatAndroidApiKey: const String.fromEnvironment(
        'REVENUECAT_ANDROID_API_KEY',
      ),
      revenueCatIosApiKey: const String.fromEnvironment(
        'REVENUECAT_IOS_API_KEY',
      ),
      revenueCatEntitlementId: revenueCatEntitlementId,
      revenueCatBridge: revenueCatBridge,
      termsUrl: termsUrl,
      privacyUrl: privacyUrl,
      useMockServices: useMockServices ?? envMock,
      strictReleaseIds: strictReleaseIds,
      isDebugOverride: isDebugOverride,
      platformOverride: platformOverride,
    );
  }

  final PlatformAdUnits androidAdUnits;
  final PlatformAdUnits iosAdUnits;
  final List<IapProductSpec> products;
  final IapBackend iapBackend;
  final Duration interstitialCooldown;
  final int interstitialMinActions;
  final bool allowRewardedWhenAdsRemoved;
  final bool preloadAppOpen;
  final String revenueCatAndroidApiKey;
  final String revenueCatIosApiKey;
  final String revenueCatEntitlementId;

  /// Optional `RevenueCatBridge` instance (kept as Object? to preserve 1-way config layer).
  final Object? revenueCatBridge;
  final String? termsUrl;
  final String? privacyUrl;
  final bool useMockServices;
  final bool strictReleaseIds;

  @visibleForTesting
  final bool? isDebugOverride;

  @visibleForTesting
  final TargetPlatform? platformOverride;

  bool get isEffectiveDebugMode => isDebugOverride ?? kDebugMode;

  bool get _isIos => (platformOverride ?? defaultTargetPlatform) == TargetPlatform.iOS;

  PlatformAdUnits get _activeUnits => _isIos ? iosAdUnits : androidAdUnits;

  String get bannerAdUnitId => _resolveAdUnit(
    _activeUnits.banner,
    _isIos ? GoogleTestAdIds.iosBanner : GoogleTestAdIds.androidBanner,
    'banner',
  );

  String get interstitialAdUnitId => _resolveAdUnit(
    _activeUnits.interstitial,
    _isIos
        ? GoogleTestAdIds.iosInterstitial
        : GoogleTestAdIds.androidInterstitial,
    'interstitial',
  );

  String get rewardedAdUnitId => _resolveAdUnit(
    _activeUnits.rewarded,
    _isIos ? GoogleTestAdIds.iosRewarded : GoogleTestAdIds.androidRewarded,
    'rewarded',
  );

  String get appOpenAdUnitId => _resolveAdUnit(
    _activeUnits.appOpen,
    _isIos ? GoogleTestAdIds.iosAppOpen : GoogleTestAdIds.androidAppOpen,
    'appOpen',
  );

  bool get isUsingTestAdIds =>
      isEffectiveDebugMode ||
      bannerAdUnitId.startsWith('ca-app-pub-3940256099942544/');

  String get revenueCatApiKey =>
      _isIos ? revenueCatIosApiKey.trim() : revenueCatAndroidApiKey.trim();

  Set<String> get productIds => products.map((p) => p.id).toSet();

  Set<String> get removeAdsProductIds =>
      products.where((p) => p.grantsRemoveAds).map((p) => p.id).toSet();

  Set<String> get proProductIds =>
      products.where((p) => p.grantsPro).map((p) => p.id).toSet();

  IapProductSpec? findProduct(String id) {
    for (final product in products) {
      if (product.id == id) return product;
    }
    return null;
  }

  String _resolveAdUnit(String? realId, String testId, String label) {
    if (isEffectiveDebugMode) return testId;
    final trimmed = realId?.trim() ?? '';
    if (trimmed.isNotEmpty) return trimmed;
    if (strictReleaseIds) {
      throw StateError(
        'Missing production AdMob unit ID for "$label" in release mode.',
      );
    }
    return testId;
  }
}
