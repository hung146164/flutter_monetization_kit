// Flow: Unit tests verifying PurchasesFlutterBridge on non-mobile host and RevenueCat wiring.
// Public: main
// Depends: package:flutter_test/flutter_test.dart, flutter_monetization_kit, flutter_monetization_kit_revenuecat
// CalledBy: flutter test inside packages/flutter_monetization_kit_revenuecat

import 'package:flutter_monetization_kit/flutter_monetization_kit.dart';
import 'package:flutter_monetization_kit_revenuecat/flutter_monetization_kit_revenuecat.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('PurchasesFlutterBridge wires cleanly into MonetizationKit on non-mobile', () async {
    SharedPreferences.setMockInitialValues({});
    final bridge = PurchasesFlutterBridge(appUserId: 'user_123');
    final config = MonetizationConfig(
      iapBackend: IapBackend.revenueCat,
      revenueCatAndroidApiKey: 'goog_test_key',
      revenueCatBridge: bridge,
    );

    await MonetizationKit.init(config);
    addTearDown(MonetizationKit.reset);

    expect(MonetizationKit.isInitialized, isTrue);
    expect(MonetizationKit.iap, isA<RevenueCatIapService>());
    expect(await bridge.fetchPackages(), isEmpty);
  });
}
