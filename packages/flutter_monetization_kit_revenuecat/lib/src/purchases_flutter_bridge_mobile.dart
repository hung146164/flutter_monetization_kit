// Flow: Native RevenueCat bridge wrapping `purchases_flutter` v12 APIs on Android/iOS.
// Public: PurchasesFlutterBridge
// Depends: dart:async, dart:io, package:flutter/services.dart, package:purchases_flutter/purchases_flutter.dart, flutter_monetization_kit
// CalledBy: purchases_flutter_bridge.dart

import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_monetization_kit/flutter_monetization_kit.dart';
import 'package:purchases_flutter/purchases_flutter.dart';

/// Production [RevenueCatBridge] powered by `purchases_flutter`.
class PurchasesFlutterBridge implements RevenueCatBridge {
  PurchasesFlutterBridge({this.appUserId});

  final String? appUserId;
  final StreamController<RevenueCatCustomerSnapshot> _updates =
      StreamController<RevenueCatCustomerSnapshot>.broadcast();
  final Map<String, Package> _packageByProductId = {};
  CustomerInfoUpdateListener? _listener;
  bool _configured = false;

  bool get _isMobilePlatform =>
      !kIsWeb && (Platform.isAndroid || Platform.isIOS || Platform.isMacOS);

  @override
  Stream<RevenueCatCustomerSnapshot> get customerUpdates => _updates.stream;

  @override
  Future<void> configure(String apiKey) async {
    if (!_isMobilePlatform || _configured) return;
    final config = PurchasesConfiguration(apiKey)..appUserID = appUserId;
    await Purchases.configure(config);
    _listener = (info) {
      if (!_updates.isClosed) _updates.add(_toSnapshot(info));
    };
    Purchases.addCustomerInfoUpdateListener(_listener!);
    _configured = true;
  }

  @override
  Future<List<RevenueCatOfferingPackage>> fetchPackages() async {
    if (!_isMobilePlatform) return const [];
    final offerings = await Purchases.getOfferings();
    final packages = offerings.current?.availablePackages ?? const <Package>[];
    _packageByProductId
      ..clear()
      ..addEntries(packages.map((p) => MapEntry(p.storeProduct.identifier, p)));
    return packages
        .map(
          (pkg) => RevenueCatOfferingPackage(
            productId: pkg.storeProduct.identifier,
            title: pkg.storeProduct.title,
            description: pkg.storeProduct.description,
            priceString: pkg.storeProduct.priceString,
          ),
        )
        .toList(growable: false);
  }

  @override
  Future<RevenueCatCustomerSnapshot> purchasePackage(String productId) async {
    if (!_isMobilePlatform) return const RevenueCatCustomerSnapshot();
    var pkg = _packageByProductId[productId];
    if (pkg == null) {
      await fetchPackages();
      pkg = _packageByProductId[productId];
    }
    if (pkg == null) {
      throw StateError('RevenueCat package not found for "$productId".');
    }

    try {
      final result = await Purchases.purchase(PurchaseParams.package(pkg));
      final snapshot = _toSnapshot(result.customerInfo);
      if (!_updates.isClosed) _updates.add(snapshot);
      return snapshot;
    } on PlatformException catch (error) {
      if (PurchasesErrorHelper.getErrorCode(error) ==
          PurchasesErrorCode.purchaseCancelledError) {
        throw const RevenueCatPurchaseCancelledException();
      }
      rethrow;
    }
  }

  @override
  Future<RevenueCatCustomerSnapshot> restorePurchases() async {
    if (!_isMobilePlatform) return const RevenueCatCustomerSnapshot();
    final info = await Purchases.restorePurchases();
    final snapshot = _toSnapshot(info);
    if (!_updates.isClosed) _updates.add(snapshot);
    return snapshot;
  }

  @override
  Future<RevenueCatCustomerSnapshot> getCustomerSnapshot() async {
    if (!_isMobilePlatform) return const RevenueCatCustomerSnapshot();
    return _toSnapshot(await Purchases.getCustomerInfo());
  }

  RevenueCatCustomerSnapshot _toSnapshot(CustomerInfo info) {
    final activeIds = <String>{
      ...info.activeSubscriptions,
      ...info.entitlements.active.values.map((e) => e.productIdentifier),
    };
    return RevenueCatCustomerSnapshot(
      activeEntitlementIds: info.entitlements.active.keys.toSet(),
      activeProductIds: activeIds,
    );
  }

  @override
  Future<void> dispose() async {
    final listener = _listener;
    if (listener != null) {
      Purchases.removeCustomerInfoUpdateListener(listener);
      _listener = null;
    }
    await _updates.close();
  }
}
