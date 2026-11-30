// Flow: Smoke widget test verifying demo app renders SmartAdBanner and removes ads on VIP.
// Public: main
// Depends: package:flutter_test/flutter_test.dart, package:shared_preferences/shared_preferences.dart, flutter_monetization_kit, main.dart
// CalledBy: flutter test inside example/

import 'package:flutter/widgets.dart';
import 'package:flutter_monetization_kit/flutter_monetization_kit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monetization_example/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('Demo renders banner and hides it after purchasing remove_ads', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await MonetizationKit.init(
      const MonetizationConfig(useMockServices: true),
    );
    addTearDown(MonetizationKit.reset);

    await tester.pumpWidget(const MonetizationDemoApp());
    expect(find.byKey(const Key('smart_ad_banner_mock')), findsOneWidget);

    await tester.tap(find.text('Remove Ads / VIP'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('paywall_purchase_button')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('smart_ad_banner_mock')), findsNothing);
    expect(find.byKey(const Key('smart_ad_banner_hidden')), findsOneWidget);
  });
}
