// Flow: Widget & persistence tests verifying Remove Ads purchase/restore hides SmartAdBanner offline.
// Public: main
// Depends: package:material_ui/material_ui.dart, package:flutter_test/flutter_test.dart, shared_preferences, flutter_monetization_kit
// CalledBy: flutter test

import 'package:flutter_monetization_kit/flutter_monetization_kit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  tearDown(() async {
    await MonetizationKit.reset();
  });

  testWidgets(
    'Purchasing remove_ads hides SmartAdBanner immediately and persists offline across restart',
    (tester) async {
      await MonetizationKit.init(
        const MonetizationConfig(useMockServices: true),
      );

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(child: Text('Body')),
            bottomNavigationBar: SmartAdBanner(),
          ),
        ),
      );

      expect(find.byKey(const Key('smart_ad_banner_mock')), findsOneWidget);
      expect(find.byKey(const Key('smart_ad_banner_hidden')), findsNothing);
      final initialSize = tester.getSize(find.byType(SmartAdBanner));
      expect(initialSize.height, greaterThan(0));

      final purchase = await MonetizationKit.iap.purchase('remove_ads');
      expect(purchase.status, IapPurchaseStatus.purchased);
      expect(purchase.didUnlock, isTrue);
      expect(MonetizationKit.entitlements.value.isAdsRemoved, isTrue);

      await tester.pump();
      expect(find.byKey(const Key('smart_ad_banner_mock')), findsNothing);
      expect(find.byKey(const Key('smart_ad_banner_hidden')), findsOneWidget);
      expect(tester.getSize(find.byType(SmartAdBanner)).height, 0);

      // Verify offline SharedPreferences persistence across cold restart.
      await MonetizationKit.reset();
      await MonetizationKit.init(
        const MonetizationConfig(useMockServices: true),
      );
      expect(MonetizationKit.entitlements.value.isAdsRemoved, isTrue);

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(bottomNavigationBar: SmartAdBanner()),
        ),
      );
      expect(find.byKey(const Key('smart_ad_banner_mock')), findsNothing);
      expect(find.byKey(const Key('smart_ad_banner_hidden')), findsOneWidget);
    },
  );

  testWidgets('restorePurchases unlocks entitlement and hides SmartAdBanner', (
    tester,
  ) async {
    await MonetizationKit.init(
      const MonetizationConfig(useMockServices: true),
    );

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(bottomNavigationBar: SmartAdBanner()),
      ),
    );
    expect(find.byKey(const Key('smart_ad_banner_mock')), findsOneWidget);

    final restore = await MonetizationKit.iap.restorePurchases();
    expect(restore.status, IapPurchaseStatus.restored);
    expect(restore.didUnlock, isTrue);

    await tester.pump();
    expect(find.byKey(const Key('smart_ad_banner_mock')), findsNothing);
    expect(find.byKey(const Key('smart_ad_banner_hidden')), findsOneWidget);
  });
}
