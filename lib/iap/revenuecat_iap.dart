// Flow: Optional RevenueCat subscription IAP service decoupled via RevenueCatBridge.
// Public: RevenueCatIapService, RevenueCatBridge, RevenueCatCustomerSnapshot, RevenueCatOfferingPackage, RevenueCatPurchaseCancelledException
// Depends: dart:async, package:flutter/foundation.dart, ../config/monetization_config.dart, iap_service.dart
// CalledBy: iap_service.dart, packages/flutter_monetization_kit_revenuecat

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../config/monetization_config.dart';
import 'iap_service.dart';

/// Snapshot returned by a [RevenueCatBridge] implementation.
@immutable
class RevenueCatCustomerSnapshot {
  const RevenueCatCustomerSnapshot({
    this.activeEntitlementIds = const <String>{},
    this.activeProductIds = const <String>{},
  });

  final Set<String> activeEntitlementIds;
  final Set<String> activeProductIds;
}

/// Store package metadata mapped from RevenueCat Offerings.
@immutable
class RevenueCatOfferingPackage {
  const RevenueCatOfferingPackage({
    required this.productId,
    required this.title,
    required this.description,
    required this.priceString,
  });

  final String productId;
  final String title;
  final String description;
  final String priceString;
}

/// Thrown by a [RevenueCatBridge] when the user explicitly cancels checkout.
class RevenueCatPurchaseCancelledException implements Exception {
  const RevenueCatPurchaseCancelledException();
}

/// Bridge contract implemented by `flutter_monetization_kit_revenuecat` or test fakes.
abstract class RevenueCatBridge {
  Future<void> configure(String apiKey);
  Future<List<RevenueCatOfferingPackage>> fetchPackages();
  Future<RevenueCatCustomerSnapshot> purchasePackage(String productId);
  Future<RevenueCatCustomerSnapshot> restorePurchases();
  Future<RevenueCatCustomerSnapshot> getCustomerSnapshot();
  Stream<RevenueCatCustomerSnapshot> get customerUpdates;
  Future<void> dispose() async {}
}

/// RevenueCat-backed [IapProvider] for recurring VIP subscriptions + cross-platform sync.
class RevenueCatIapService extends IapProvider {
  RevenueCatIapService({
    required this.config,
    required this._bridge,
    required this._cache,
    this._onModalVisibilityChanged,
  }) : _entitlements = ValueNotifier<EntitlementState>(
         const EntitlementState.empty(),
       ),
       _products = ValueNotifier<List<IapProduct>>(
         config.products.map(IapProduct.fromSpec).toList(growable: false),
       );

  @override
  final MonetizationConfig config;
  final RevenueCatBridge _bridge;
  final EntitlementCache _cache;
  final ValueChanged<bool>? _onModalVisibilityChanged;
  final ValueNotifier<EntitlementState> _entitlements;
  final ValueNotifier<List<IapProduct>> _products;
  StreamSubscription<RevenueCatCustomerSnapshot>? _subscription;

  @override
  ValueListenable<EntitlementState> get entitlements => _entitlements;

  @override
  ValueListenable<List<IapProduct>> get products => _products;

  @override
  Future<void> initialize() async {
    _entitlements.value = await _cache.load();

    final apiKey = config.revenueCatApiKey;
    if (apiKey.isEmpty) {
      if (config.strictReleaseIds && !config.isEffectiveDebugMode) {
        throw StateError('Missing RevenueCat API key for current platform.');
      }
      _entitlements.value = _entitlements.value.copyWith(
        lastError: 'Missing RevenueCat API key.',
      );
      return;
    }

    await _subscription?.cancel();
    _subscription = _bridge.customerUpdates.listen(
      (snapshot) => unawaited(_applySnapshot(snapshot)),
    );

    try {
      await _bridge.configure(apiKey);
      await refreshProducts();
      final snapshot = await _bridge.getCustomerSnapshot();
      await _applySnapshot(snapshot);
    } catch (error) {
      _entitlements.value = _entitlements.value.copyWith(
        lastError: error.toString(),
      );
    }
  }

  @override
  Future<List<IapProduct>> refreshProducts() async {
    try {
      final packages = await _bridge.fetchPackages();
      final byId = {for (final pkg in packages) pkg.productId: pkg};
      final mapped = config.products
          .map((spec) {
            final pkg = byId[spec.id];
            return IapProduct.fromSpec(
              spec,
              livePrice: pkg?.priceString,
              liveTitle: pkg?.title,
              liveDescription: pkg?.description,
              isAvailableInStore: pkg != null,
            );
          })
          .toList(growable: false);
      _products.value = mapped;
      return mapped;
    } catch (_) {
      return _products.value;
    }
  }

  @override
  Future<IapPurchaseResult> purchase(String productId) async {
    _entitlements.value = _entitlements.value.copyWith(
      isLoading: true,
      clearError: true,
    );
    _onModalVisibilityChanged?.call(true);
    try {
      final snapshot = await _bridge.purchasePackage(productId);
      final unlocked = await _applySnapshot(snapshot);
      return IapPurchaseResult(
        status: IapPurchaseStatus.purchased,
        productId: productId,
        didUnlock: unlocked,
      );
    } on RevenueCatPurchaseCancelledException {
      _entitlements.value = _entitlements.value.copyWith(isLoading: false);
      return IapPurchaseResult(
        status: IapPurchaseStatus.canceled,
        productId: productId,
      );
    } catch (error) {
      _entitlements.value = _entitlements.value.copyWith(
        isLoading: false,
        lastError: error.toString(),
      );
      return IapPurchaseResult(
        status: IapPurchaseStatus.error,
        productId: productId,
        message: error.toString(),
      );
    } finally {
      _onModalVisibilityChanged?.call(false);
    }
  }

  @override
  Future<IapPurchaseResult> restorePurchases() async {
    _entitlements.value = _entitlements.value.copyWith(
      isLoading: true,
      clearError: true,
    );
    try {
      final snapshot = await _bridge.restorePurchases();
      final unlocked = await _applySnapshot(snapshot);
      return IapPurchaseResult(
        status: unlocked
            ? IapPurchaseStatus.restored
            : IapPurchaseStatus.canceled,
        productId: snapshot.activeProductIds.isEmpty
            ? null
            : snapshot.activeProductIds.first,
        didUnlock: unlocked,
        message: unlocked ? null : 'No active purchases found.',
      );
    } catch (error) {
      _entitlements.value = _entitlements.value.copyWith(
        isLoading: false,
        lastError: error.toString(),
      );
      return IapPurchaseResult(
        status: IapPurchaseStatus.error,
        message: error.toString(),
      );
    }
  }

  Future<bool> _applySnapshot(RevenueCatCustomerSnapshot snapshot) async {
    final hasEntitlement = snapshot.activeEntitlementIds.contains(
      config.revenueCatEntitlementId,
    );
    final activeIds = snapshot.activeProductIds;
    final adsRemoved =
        hasEntitlement || activeIds.any(config.removeAdsProductIds.contains);
    final isPro = hasEntitlement || activeIds.any(config.proProductIds.contains);

    final next = EntitlementState(
      isAdsRemoved: adsRemoved,
      isPro: isPro,
      activeProductIds: Set<String>.unmodifiable(activeIds),
      updatedAt: DateTime.now().toUtc(),
    );
    _entitlements.value = next;
    await _cache.save(next);
    return adsRemoved || isPro;
  }

  @override
  void dispose() {
    unawaited(_subscription?.cancel());
    unawaited(_bridge.dispose());
    _entitlements.dispose();
    _products.dispose();
  }
}
