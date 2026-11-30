// Flow: Single public export barrel and MonetizationKit orchestration facade.
// Public: MonetizationKit, plus config, consent, ads, iap, storage, and widget exports
// Depends: config, consent, ads, iap, storage
// CalledBy: host apps, example/, tests

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'ads/ads_service.dart';
import 'ads/widgets/smart_ad_banner.dart';
import 'config/monetization_config.dart';
import 'consent/ump_consent_manager.dart';
import 'iap/iap_service.dart';
import 'iap/widgets/paywall_sheet.dart';

export 'ads/ads_mock_service.dart' show AdsMockService;
export 'ads/ads_service.dart' show AdsService, RewardItem, createAdsService;
export 'ads/widgets/smart_ad_banner.dart' show SmartAdBanner;
export 'config/monetization_config.dart';
export 'consent/ump_consent_manager.dart'
    show ConsentResult, UmpConsentManager, createUmpConsentManager;
export 'iap/iap_mock_service.dart' show IapMockService;
export 'iap/iap_service.dart'
    show
        IapProduct,
        IapProvider,
        IapPurchaseResult,
        IapPurchaseStatus,
        PaywallCopy,
        PaywallPresenter,
        createIapProvider;
export 'iap/revenuecat_iap.dart'
    show
        RevenueCatBridge,
        RevenueCatCustomerSnapshot,
        RevenueCatIapService,
        RevenueCatOfferingPackage,
        RevenueCatPurchaseCancelledException;
export 'iap/widgets/paywall_sheet.dart' show PaywallSheet;
export 'storage/entitlement_cache.dart'
    show EntitlementCache, EntitlementState;

/// Single entry point initializing IAP cache, Google UMP consent, and Ads in strict order.
abstract final class MonetizationKit {
  static MonetizationConfig? _config;
  static UmpConsentManager? _consent;
  static ConsentResult? _consentResult;
  static AdsService? _ads;
  static IapProvider? _iap;
  static bool _initialized = false;

  static bool get isInitialized => _initialized;

  static MonetizationConfig get config => _require(_config, 'config');
  static UmpConsentManager get consent => _require(_consent, 'consent');
  static ConsentResult get consentResult =>
      _require(_consentResult, 'consentResult');
  static AdsService get ads => _require(_ads, 'ads');
  static IapProvider get iap => _require(_iap, 'iap');
  static ValueListenable<EntitlementState> get entitlements => iap.entitlements;

  static T _require<T>(T? value, String name) {
    if (value == null) {
      throw StateError(
        'MonetizationKit.$name accessed before MonetizationKit.init().',
      );
    }
    return value;
  }

  /// Initializes IAP (with offline cache), UMP Consent, and Ads in deterministic order.
  static Future<void> init(
    MonetizationConfig config, {
    UmpConsentManager? consentManager,
    AdsService? adsService,
    IapProvider? iapProvider,
    EntitlementCache? entitlementCache,
    DateTime Function()? now,
  }) async {
    if (_initialized) {
      await reset();
    }

    _config = config;
    IapProvider.defaultPaywallPresenter = _presentPaywall;
    SmartAdBanner.defaultAdsServiceProvider = () => ads;
    SmartAdBanner.defaultEntitlementsProvider = () => entitlements;

    // 1. Restore cached VIP / Remove Ads state before loading any ads.
    final resolvedIap = iapProvider ??
        createIapProvider(
          config: config,
          cache: entitlementCache,
          onModalVisibilityChanged: (visible) =>
              _ads?.setAppOpenSuppressed(visible),
        );
    _iap = resolvedIap;
    await resolvedIap.initialize();

    // 2. Gather GDPR/UMP consent prior to initializing Mobile Ads SDK.
    final resolvedConsent = consentManager ?? createUmpConsentManager(config);
    _consent = resolvedConsent;
    final consentOutcome = await resolvedConsent.gatherConsent();
    _consentResult = consentOutcome;

    // 3. Initialize Ads if consent permits (or running in mock mode).
    final resolvedAds = adsService ??
        createAdsService(
          config: config,
          entitlements: resolvedIap.entitlements,
          now: now,
        );
    _ads = resolvedAds;
    if (consentOutcome.canRequestAds || config.useMockServices) {
      await resolvedAds.initialize();
    }

    _initialized = true;
  }

  static Future<bool> _presentPaywall(
    BuildContext context, {
    required IapProvider iap,
    PaywallCopy? copy,
    VoidCallback? onTermsTap,
    VoidCallback? onPrivacyTap,
  }) {
    return PaywallSheet.show(
      context,
      iap: iap,
      copy: copy,
      onTermsTap: onTermsTap,
      onPrivacyTap: onPrivacyTap,
      onVisibilityChanged: (visible) => _ads?.setAppOpenSuppressed(visible),
    );
  }

  /// Disposes services and clears static bindings (primarily for tests).
  static Future<void> reset() async {
    _ads?.dispose();
    _iap?.dispose();
    _ads = null;
    _iap = null;
    _consent = null;
    _consentResult = null;
    _config = null;
    _initialized = false;
  }
}
