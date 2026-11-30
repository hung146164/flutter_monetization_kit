// Flow: Web stub for PurchasesFlutterBridge when dart.library.io is unavailable.
// Public: PurchasesFlutterBridge
// Depends: dart:async, package:flutter_monetization_kit/flutter_monetization_kit.dart
// CalledBy: purchases_flutter_bridge.dart

import 'dart:async';

import 'package:flutter_monetization_kit/flutter_monetization_kit.dart';

/// Web/non-IO stub matching the [RevenueCatBridge] interface cleanly.
class PurchasesFlutterBridge implements RevenueCatBridge {
  PurchasesFlutterBridge({this.appUserId});

  final String? appUserId;

  final StreamController<RevenueCatCustomerSnapshot> _updates =
      StreamController<RevenueCatCustomerSnapshot>.broadcast();

  RevenueCatCustomerSnapshot _snapshot = const RevenueCatCustomerSnapshot();

  @override
  Stream<RevenueCatCustomerSnapshot> get customerUpdates => _updates.stream;

  @override
  Future<void> configure(String apiKey) async {}

  @override
  Future<List<RevenueCatOfferingPackage>> fetchPackages() async => const [];

  @override
  Future<RevenueCatCustomerSnapshot> getCustomerSnapshot() async => _snapshot;

  @override
  Future<RevenueCatCustomerSnapshot> purchasePackage(String productId) async {
    _snapshot = RevenueCatCustomerSnapshot(
      activeProductIds: {..._snapshot.activeProductIds, productId},
    );
    _updates.add(_snapshot);
    return _snapshot;
  }

  @override
  Future<RevenueCatCustomerSnapshot> restorePurchases() async => _snapshot;

  @override
  Future<void> dispose() async {
    await _updates.close();
  }
}
