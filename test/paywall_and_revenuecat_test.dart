// Flow: Widget & unit tests for PaywallSheet UI and RevenueCatIapService adapter.
// Public: main
// Depends: dart:async, package:material_ui/material_ui.dart, package:flutter_test/flutter_test.dart, shared_preferences, flutter_monetization_kit
// CalledBy: flutter test

import 'dart:async';

import 'package:flutter_monetization_kit/flutter_monetization_kit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeRevenueCatBridge implements RevenueCatBridge {
  final StreamController<RevenueCatCustomerSnapshot> updates =
      StreamController<RevenueCatCustomerSnapshot>.broadcast();
  String? configuredApiKey;
  bool cancelNextPurchase = false;
  RevenueCatCustomerSnapshot snapshot = const RevenueCatCustomerSnapshot();

  @override
  Stream<RevenueCatCustomerSnapshot> get customerUpdates => updates.stream;

  @override
  Future<void> configure(String apiKey) async {
    configuredApiKey = apiKey;
  }

  @override
  Future<List<RevenueCatOfferingPackage>> fetchPackages() async {
    return const [
      RevenueCatOfferingPackage(
        productId: 'vip_monthly',
        title: 'VIP Monthly Live',
        description: 'Unlock all pro features',
        priceString: r'$4.99 / mo',
      ),
    ];
  }

  @override
  Future<RevenueCatCustomerSnapshot> getCustomerSnapshot() async => snapshot;

  @override
  Future<RevenueCatCustomerSnapshot> purchasePackage(String productId) async {
    if (cancelNextPurchase) {
      cancelNextPurchase = false;
      throw const RevenueCatPurchaseCancelledException();
    }
    snapshot = RevenueCatCustomerSnapshot(
      activeEntitlementIds: const {'pro'},
      activeProductIds: {productId},
    );
    return snapshot;
  }

  @override
  Future<RevenueCatCustomerSnapshot> restorePurchases() async {
    snapshot = const RevenueCatCustomerSnapshot(
      activeEntitlementIds: {'pro'},
      activeProductIds: {'vip_monthly'},
    );
    return snapshot;
  }

  @override
  Future<void> dispose() async => updates.close();
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  tearDown(() async {
    await MonetizationKit.reset();
  });

  testWidgets('PaywallSheet shows prices, restore, legal actions, and unlocks VIP', (
    tester,
  ) async {
    await MonetizationKit.init(
      const MonetizationConfig(
        useMockServices: true,
        products: [
          IapProductSpec(
            id: 'remove_ads',
            title: 'Remove Ads',
            fallbackPrice: r'$2.99',
          ),
          IapProductSpec(
            id: 'vip_monthly',
            type: IapProductType.subscription,
            title: 'VIP Monthly',
            fallbackPrice: r'$4.99 / mo',
            badge: 'Popular',
          ),
        ],
      ),
    );

    var termsTapped = false;
    var privacyTapped = false;
    bool? modalResult;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () async {
                modalResult = await MonetizationKit.iap.showPaywall(
                  context,
                  onTermsTap: () => termsTapped = true,
                  onPrivacyTap: () => privacyTapped = true,
                );
              },
              child: const Text('Open Paywall'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open Paywall'));
    await tester.pumpAndSettle();

    expect(find.text(r'$2.99'), findsOneWidget);
    expect(find.text(r'$4.99 / mo'), findsOneWidget);
    expect(find.byKey(const Key('paywall_restore_button')), findsOneWidget);

    // App Open ads must stay suppressed while paywall is open.
    expect(await MonetizationKit.ads.showAppOpenIfReady(), isFalse);

    await tester.tap(find.byKey(const Key('paywall_terms_button')));
    await tester.tap(find.byKey(const Key('paywall_privacy_button')));
    expect(termsTapped, isTrue);
    expect(privacyTapped, isTrue);

    await tester.tap(find.byKey(const Key('paywall_product_vip_monthly')));
    await tester.tap(find.byKey(const Key('paywall_purchase_button')));
    await tester.pumpAndSettle();

    expect(modalResult, isTrue);
    expect(MonetizationKit.entitlements.value.isPro, isTrue);
    expect(MonetizationKit.entitlements.value.isAdsRemoved, isTrue);
  });

  test('RevenueCatIapService configures bridge, handles cancel, purchase, and cache', () async {
    final bridge = _FakeRevenueCatBridge();
    final cache = EntitlementCache();
    final service = RevenueCatIapService(
      config: const MonetizationConfig(
        iapBackend: IapBackend.revenueCat,
        revenueCatAndroidApiKey: 'goog_test_rc_key',
        products: [
          IapProductSpec(
            id: 'vip_monthly',
            type: IapProductType.subscription,
            title: 'VIP',
            fallbackPrice: r'$9.99',
          ),
        ],
      ),
      bridge: bridge,
      cache: cache,
    );
    addTearDown(service.dispose);

    await service.initialize();
    expect(bridge.configuredApiKey, 'goog_test_rc_key');
    expect(service.products.value.single.price, r'$4.99 / mo');

    bridge.cancelNextPurchase = true;
    final canceled = await service.purchase('vip_monthly');
    expect(canceled.status, IapPurchaseStatus.canceled);
    expect(service.entitlements.value.isPro, isFalse);

    final purchased = await service.purchase('vip_monthly');
    expect(purchased.status, IapPurchaseStatus.purchased);
    expect(purchased.didUnlock, isTrue);
    expect(service.entitlements.value.isPro, isTrue);
    expect((await cache.load()).isPro, isTrue);
  });
}
