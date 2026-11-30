// Flow: Native Google Play & App Store IAP via `in_app_purchase` with mandatory completePurchase().
// Public: DirectStoreIapMobile, createPlatformDirectStoreIap
// Depends: dart:async, dart:io, package:flutter/foundation.dart, package:in_app_purchase/in_app_purchase.dart, iap_service.dart
// CalledBy: direct_store_iap.dart

import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

import '../config/monetization_config.dart';
import 'iap_mock_service.dart';
import 'iap_service.dart';

/// Direct Store IAP implementation for non-consumable Remove Ads / Pro and consumables.
class DirectStoreIapMobile extends IapProvider {
  DirectStoreIapMobile({
    required this.config,
    required this._cache,
    this._onModalVisibilityChanged,
    this._verifyPurchase,
    @visibleForTesting InAppPurchase? inAppPurchase,
  }) : _injectedIap = inAppPurchase,
       _entitlements = ValueNotifier(const EntitlementState.empty()),
       _products = ValueNotifier(
         config.products.map(IapProduct.fromSpec).toList(growable: false),
       );

  @override
  final MonetizationConfig config;
  final EntitlementCache _cache;
  final ValueChanged<bool>? _onModalVisibilityChanged;
  final Future<bool> Function(PurchaseDetails details)? _verifyPurchase;
  final InAppPurchase? _injectedIap;
  final ValueNotifier<EntitlementState> _entitlements;
  final ValueNotifier<List<IapProduct>> _products;
  final Map<String, ProductDetails> _storeProducts = {};

  InAppPurchase? _iap;
  StreamSubscription<List<PurchaseDetails>>? _purchaseSub;
  Completer<IapPurchaseResult>? _pendingCompleter;
  String? _pendingProductId;
  bool _storeAvailable = false;
  bool _restoring = false;

  @override
  ValueListenable<EntitlementState> get entitlements => _entitlements;
  @override
  ValueListenable<List<IapProduct>> get products => _products;

  @override
  Future<void> initialize() async {
    _entitlements.value = await _cache.load();
    final iap = _iap ??= (_injectedIap ?? InAppPurchase.instance);
    await _purchaseSub?.cancel();
    _purchaseSub = iap.purchaseStream.listen(
      _onPurchaseUpdates,
      onError: (Object error) => _failPending(_pendingProductId, error.toString()),
    );
    try {
      _storeAvailable = await iap.isAvailable();
      if (_storeAvailable) await refreshProducts();
    } catch (error) {
      _storeAvailable = false;
      _entitlements.value = _entitlements.value.copyWith(lastError: error.toString());
    }
  }

  @override
  Future<List<IapProduct>> refreshProducts() async {
    final iap = _iap;
    if (iap == null || !_storeAvailable || config.productIds.isEmpty) {
      return _products.value;
    }
    try {
      final response = await iap.queryProductDetails(config.productIds);
      _storeProducts
        ..clear()
        ..addEntries(response.productDetails.map((d) => MapEntry(d.id, d)));
      final merged = config.products.map((spec) {
        final store = _storeProducts[spec.id];
        return IapProduct.fromSpec(
          spec,
          livePrice: store?.price,
          liveTitle: store?.title,
          liveDescription: store?.description,
          isAvailableInStore: store != null,
        );
      }).toList(growable: false);
      _products.value = merged;
      return merged;
    } catch (_) {
      return _products.value;
    }
  }

  @override
  Future<IapPurchaseResult> purchase(String productId) async {
    final iap = _iap;
    if (iap == null || !_storeAvailable) {
      return _errorResult(productId, 'Store billing is unavailable.');
    }
    var details = _storeProducts[productId];
    if (details == null) {
      await refreshProducts();
      details = _storeProducts[productId];
    }
    if (details == null) {
      return _errorResult(productId, 'Product "$productId" not found in store.');
    }

    final completer = Completer<IapPurchaseResult>();
    _pendingCompleter = completer;
    _pendingProductId = productId;
    _entitlements.value = _entitlements.value.copyWith(isLoading: true, clearError: true);
    _onModalVisibilityChanged?.call(true);

    try {
      final param = PurchaseParam(productDetails: details);
      final isConsumable = config.findProduct(productId)?.type == IapProductType.consumable;
      final started = isConsumable
          ? await iap.buyConsumable(purchaseParam: param)
          : await iap.buyNonConsumable(purchaseParam: param);
      if (!started) {
        _resolvePending(
          IapPurchaseResult(
            status: IapPurchaseStatus.canceled,
            productId: productId,
            message: 'Purchase could not be initiated.',
          ),
        );
      }
      return await completer.future.timeout(
        const Duration(minutes: 2),
        onTimeout: () => IapPurchaseResult(
          status: IapPurchaseStatus.pending,
          productId: productId,
          message: 'Purchase timed out awaiting store confirmation.',
        ),
      );
    } catch (error) {
      return _errorResult(productId, error.toString());
    } finally {
      if (identical(_pendingCompleter, completer)) {
        _pendingCompleter = null;
        _pendingProductId = null;
      }
      _entitlements.value = _entitlements.value.copyWith(isLoading: false);
      _onModalVisibilityChanged?.call(false);
    }
  }

  @override
  Future<IapPurchaseResult> restorePurchases() async {
    final iap = _iap;
    if (iap == null || !_storeAvailable) {
      return _errorResult(null, 'Store billing is unavailable.');
    }
    final completer = Completer<IapPurchaseResult>();
    _pendingCompleter = completer;
    _restoring = true;
    _entitlements.value = _entitlements.value.copyWith(isLoading: true, clearError: true);

    try {
      await iap.restorePurchases();
      return await completer.future.timeout(
        const Duration(seconds: 4),
        onTimeout: () {
          final current = _entitlements.value;
          final unlocked = current.isAdsRemoved || current.isPro;
          return IapPurchaseResult(
            status: unlocked ? IapPurchaseStatus.restored : IapPurchaseStatus.canceled,
            didUnlock: unlocked,
            message: unlocked ? null : 'No previous purchases found.',
          );
        },
      );
    } catch (error) {
      return _errorResult(null, error.toString());
    } finally {
      _restoring = false;
      if (identical(_pendingCompleter, completer)) _pendingCompleter = null;
      _entitlements.value = _entitlements.value.copyWith(isLoading: false);
    }
  }

  Future<void> _onPurchaseUpdates(List<PurchaseDetails> purchases) async {
    for (final purchase in purchases) {
      await _handleSinglePurchase(purchase);
    }
  }

  Future<void> _handleSinglePurchase(PurchaseDetails purchase) async {
    final iap = _iap;
    if (purchase.status == PurchaseStatus.pending) {
      _entitlements.value = _entitlements.value.copyWith(isLoading: true);
      return;
    }
    if (purchase.status == PurchaseStatus.canceled) {
      _entitlements.value = _entitlements.value.copyWith(isLoading: false);
      _resolvePending(
        IapPurchaseResult(status: IapPurchaseStatus.canceled, productId: purchase.productID),
      );
      return;
    }
    if (purchase.status == PurchaseStatus.error) {
      try {
        _failPending(purchase.productID, purchase.error?.message ?? 'Store purchase failed.');
      } finally {
        if (iap != null && purchase.pendingCompletePurchase) {
          await iap.completePurchase(purchase);
        }
      }
      return;
    }

    // Purchased or Restored: ALWAYS call completePurchase() to prevent 3-day Google Play refund.
    try {
      final isValid = await (_verifyPurchase?.call(purchase) ?? Future.value(true));
      if (!isValid) {
        _failPending(purchase.productID, 'Purchase verification failed.');
        return;
      }
      final unlocked = await _grantEntitlement(purchase.productID);
      final status = purchase.status == PurchaseStatus.restored
          ? IapPurchaseStatus.restored
          : IapPurchaseStatus.purchased;
      if (_restoring || _pendingProductId == null || _pendingProductId == purchase.productID) {
        _resolvePending(
          IapPurchaseResult(status: status, productId: purchase.productID, didUnlock: unlocked),
        );
      }
    } finally {
      if (iap != null && purchase.pendingCompletePurchase) {
        await iap.completePurchase(purchase);
      }
    }
  }

  Future<bool> _grantEntitlement(String productId) async {
    final spec = config.findProduct(productId);
    final current = _entitlements.value;
    final adsRemoved = current.isAdsRemoved || (spec?.grantsRemoveAds ?? true);
    final isPro = current.isPro || (spec?.grantsPro ?? true);
    final next = EntitlementState(
      isAdsRemoved: adsRemoved,
      isPro: isPro,
      activeProductIds: Set<String>.unmodifiable({...current.activeProductIds, productId}),
      updatedAt: DateTime.now().toUtc(),
    );
    _entitlements.value = next;
    await _cache.save(next);
    return adsRemoved || isPro;
  }

  void _failPending(String? productId, String message) {
    _entitlements.value = _entitlements.value.copyWith(isLoading: false, lastError: message);
    _resolvePending(_errorResult(productId, message));
  }

  IapPurchaseResult _errorResult(String? productId, String message) =>
      IapPurchaseResult(status: IapPurchaseStatus.error, productId: productId, message: message);

  void _resolvePending(IapPurchaseResult result) {
    final completer = _pendingCompleter;
    if (completer != null && !completer.isCompleted) completer.complete(result);
  }

  @override
  void dispose() {
    unawaited(_purchaseSub?.cancel());
    _entitlements.dispose();
    _products.dispose();
  }
}

IapProvider createPlatformDirectStoreIap({
  required MonetizationConfig config,
  required EntitlementCache cache,
  ValueChanged<bool>? onModalVisibilityChanged,
}) {
  final isSupported =
      !kIsWeb && (Platform.isAndroid || Platform.isIOS || Platform.isMacOS);
  if (config.useMockServices || !isSupported) {
    return IapMockService(
      config: config,
      cache: cache,
      onModalVisibilityChanged: onModalVisibilityChanged,
    );
  }
  return DirectStoreIapMobile(
    config: config,
    cache: cache,
    onModalVisibilityChanged: onModalVisibilityChanged,
  );
}
