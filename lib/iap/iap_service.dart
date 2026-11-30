// Flow: IAP contract, product/result types, and backend factory routing DirectStore/RevenueCat/Mock.
// Public: EntitlementState, EntitlementCache, IapProduct, IapPurchaseStatus, IapPurchaseResult, PaywallCopy, IapProvider, createIapProvider
// Depends: package:flutter/foundation.dart, ../config/monetization_config.dart, ../storage/entitlement_cache.dart
// CalledBy: flutter_monetization_kit.dart, ads_service.dart, smart_ad_banner.dart, paywall_sheet.dart

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../config/monetization_config.dart';
import '../storage/entitlement_cache.dart';
import 'direct_store_iap.dart';
import 'iap_mock_service.dart';
import 'revenuecat_iap.dart';

export '../storage/entitlement_cache.dart'
    show EntitlementCache, EntitlementState;

/// Callback signature used to present the paywall UI without a cyclic import.
typedef PaywallPresenter = Future<bool> Function(
  BuildContext context, {
  required IapProvider iap,
  PaywallCopy? copy,
  VoidCallback? onTermsTap,
  VoidCallback? onPrivacyTap,
});

/// Displayable IAP product combining static config metadata and live store pricing.
@immutable
class IapProduct {
  const IapProduct({
    required this.id,
    required this.title,
    required this.description,
    required this.price,
    required this.type,
    required this.grantsRemoveAds,
    required this.grantsPro,
    this.badge,
    this.isAvailableInStore = true,
  });

  factory IapProduct.fromSpec(
    IapProductSpec spec, {
    String? livePrice,
    String? liveTitle,
    String? liveDescription,
    bool isAvailableInStore = true,
  }) {
    return IapProduct(
      id: spec.id,
      title: (liveTitle?.trim().isNotEmpty ?? false) ? liveTitle! : spec.title,
      description: (liveDescription?.trim().isNotEmpty ?? false)
          ? liveDescription!
          : spec.description,
      price: (livePrice?.trim().isNotEmpty ?? false)
          ? livePrice!
          : spec.fallbackPrice,
      type: spec.type,
      grantsRemoveAds: spec.grantsRemoveAds,
      grantsPro: spec.grantsPro,
      badge: spec.badge,
      isAvailableInStore: isAvailableInStore,
    );
  }

  final String id;
  final String title;
  final String description;
  final String price;
  final IapProductType type;
  final bool grantsRemoveAds;
  final bool grantsPro;
  final String? badge;
  final bool isAvailableInStore;
}

enum IapPurchaseStatus { purchased, restored, pending, canceled, error }

@immutable
class IapPurchaseResult {
  const IapPurchaseResult({
    required this.status,
    this.productId,
    this.message,
    this.didUnlock = false,
  });

  final IapPurchaseStatus status;
  final String? productId;
  final String? message;
  final bool didUnlock;
}

/// Customizable copy for the built-in paywall modal.
@immutable
class PaywallCopy {
  const PaywallCopy({
    this.title = 'Upgrade to Pro',
    this.subtitle = 'Enjoy an uninterrupted, ad-free experience.',
    this.features = const [
      'Remove all banner, interstitial & app-open ads',
      'Offline entitlement support across restarts',
      'Instant restore on any device',
    ],
    this.ctaLabel = 'Continue',
    this.restoreLabel = 'Restore Purchases',
    this.termsLabel = 'Terms of Service',
    this.privacyLabel = 'Privacy Policy',
  });

  final String title;
  final String subtitle;
  final List<String> features;
  final String ctaLabel;
  final String restoreLabel;
  final String termsLabel;
  final String privacyLabel;
}

/// Platform-agnostic IAP service contract.
abstract class IapProvider {
  static PaywallPresenter? defaultPaywallPresenter;

  ValueListenable<EntitlementState> get entitlements;
  ValueListenable<List<IapProduct>> get products;
  MonetizationConfig get config;

  Future<void> initialize();
  Future<List<IapProduct>> refreshProducts();
  Future<IapPurchaseResult> purchase(String productId);
  Future<IapPurchaseResult> restorePurchases();

  Future<bool> showPaywall(
    BuildContext context, {
    PaywallCopy? copy,
    VoidCallback? onTermsTap,
    VoidCallback? onPrivacyTap,
  }) {
    final presenter = defaultPaywallPresenter;
    if (presenter == null) {
      throw StateError(
        'No PaywallPresenter registered. Call MonetizationKit.init() or PaywallSheet.show() first.',
      );
    }
    return presenter(
      context,
      iap: this,
      copy: copy,
      onTermsTap: onTermsTap,
      onPrivacyTap: onPrivacyTap,
    );
  }

  void dispose();
}

/// Resolves the IAP provider from config without breaking Web or offline tests.
IapProvider createIapProvider({
  required MonetizationConfig config,
  EntitlementCache? cache,
  ValueChanged<bool>? onModalVisibilityChanged,
}) {
  final effectiveCache = cache ?? EntitlementCache();
  if (config.useMockServices || config.iapBackend == IapBackend.mock) {
    return IapMockService(
      config: config,
      cache: effectiveCache,
      onModalVisibilityChanged: onModalVisibilityChanged,
    );
  }
  if (config.iapBackend == IapBackend.revenueCat) {
    final bridge = config.revenueCatBridge;
    if (bridge is RevenueCatBridge) {
      return RevenueCatIapService(
        config: config,
        bridge: bridge,
        cache: effectiveCache,
        onModalVisibilityChanged: onModalVisibilityChanged,
      );
    }
    if (config.strictReleaseIds && !config.isEffectiveDebugMode) {
      throw StateError(
        'IapBackend.revenueCat requires MonetizationConfig.revenueCatBridge '
        '(e.g., PurchasesFlutterBridge() from flutter_monetization_kit_revenuecat).',
      );
    }
    return IapMockService(
      config: config,
      cache: effectiveCache,
      onModalVisibilityChanged: onModalVisibilityChanged,
    );
  }
  return createDirectStoreIap(
    config: config,
    cache: effectiveCache,
    onModalVisibilityChanged: onModalVisibilityChanged,
  );
}
