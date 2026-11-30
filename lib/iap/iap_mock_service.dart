// Flow: Web and offline test IAP provider with real SharedPreferences cache persistence.
// Public: IapMockService
// Depends: package:flutter/foundation.dart, ../config/monetization_config.dart, iap_service.dart
// CalledBy: iap_service.dart, direct_store_iap.dart, tests

import 'package:flutter/foundation.dart';

import '../config/monetization_config.dart';
import 'iap_service.dart';

/// Pure-Dart mock IAP service for Web previews, desktop, and `--network none` tests.
class IapMockService extends IapProvider {
  IapMockService({
    required this.config,
    required this._cache,
    this._onModalVisibilityChanged,
    Set<String>? restorableProductIds,
  }) : _restorableProductIds = restorableProductIds ?? config.removeAdsProductIds,
       _entitlements = ValueNotifier<EntitlementState>(
         const EntitlementState.empty(),
       ),
       _products = ValueNotifier<List<IapProduct>>(
         config.products.map(IapProduct.fromSpec).toList(growable: false),
       );

  @override
  final MonetizationConfig config;
  final EntitlementCache _cache;
  final ValueChanged<bool>? _onModalVisibilityChanged;
  final Set<String> _restorableProductIds;
  final ValueNotifier<EntitlementState> _entitlements;
  final ValueNotifier<List<IapProduct>> _products;

  @override
  ValueListenable<EntitlementState> get entitlements => _entitlements;

  @override
  ValueListenable<List<IapProduct>> get products => _products;

  @override
  Future<void> initialize() async {
    _entitlements.value = await _cache.load();
    await refreshProducts();
  }

  @override
  Future<List<IapProduct>> refreshProducts() async {
    final mapped = config.products
        .map(IapProduct.fromSpec)
        .toList(growable: false);
    _products.value = mapped;
    return mapped;
  }

  @override
  Future<IapPurchaseResult> purchase(String productId) async {
    final spec = config.findProduct(productId);
    if (spec == null) {
      return IapPurchaseResult(
        status: IapPurchaseStatus.error,
        productId: productId,
        message: 'Unknown product ID "$productId".',
      );
    }

    _onModalVisibilityChanged?.call(true);
    try {
      final current = _entitlements.value;
      final nextIds = {...current.activeProductIds, productId};
      final next = current.copyWith(
        isAdsRemoved: current.isAdsRemoved || spec.grantsRemoveAds,
        isPro: current.isPro || spec.grantsPro,
        activeProductIds: Set<String>.unmodifiable(nextIds),
        updatedAt: DateTime.now().toUtc(),
        isLoading: false,
        clearError: true,
      );
      _entitlements.value = next;
      await _cache.save(next);
      return IapPurchaseResult(
        status: IapPurchaseStatus.purchased,
        productId: productId,
        didUnlock: spec.grantsRemoveAds || spec.grantsPro,
      );
    } finally {
      _onModalVisibilityChanged?.call(false);
    }
  }

  @override
  Future<IapPurchaseResult> restorePurchases() async {
    if (_restorableProductIds.isEmpty) {
      return const IapPurchaseResult(
        status: IapPurchaseStatus.canceled,
        message: 'No previous purchases found.',
      );
    }

    final current = _entitlements.value;
    final nextIds = {...current.activeProductIds, ..._restorableProductIds};
    var adsRemoved = current.isAdsRemoved;
    var isPro = current.isPro;
    for (final id in _restorableProductIds) {
      final spec = config.findProduct(id);
      if (spec != null) {
        adsRemoved = adsRemoved || spec.grantsRemoveAds;
        isPro = isPro || spec.grantsPro;
      } else {
        adsRemoved = true;
        isPro = true;
      }
    }

    final next = current.copyWith(
      isAdsRemoved: adsRemoved,
      isPro: isPro,
      activeProductIds: Set<String>.unmodifiable(nextIds),
      updatedAt: DateTime.now().toUtc(),
      isLoading: false,
      clearError: true,
    );
    _entitlements.value = next;
    await _cache.save(next);
    return IapPurchaseResult(
      status: IapPurchaseStatus.restored,
      productId: _restorableProductIds.first,
      didUnlock: adsRemoved || isPro,
    );
  }

  @override
  void dispose() {
    _entitlements.dispose();
    _products.dispose();
  }
}
