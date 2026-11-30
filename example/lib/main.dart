// Flow: Minimal host app demonstrating 4-call monetization integration.
// Public: main, MonetizationDemoApp, DemoHomePage
// Depends: package:material_ui/material_ui.dart, package:flutter_monetization_kit/flutter_monetization_kit.dart
// CalledBy: Flutter entrypoint, example/test/widget_test.dart

import 'package:flutter_monetization_kit/flutter_monetization_kit.dart';
import 'package:material_ui/material_ui.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await MonetizationKit.init(
    MonetizationConfig.fromEnvironment(
      interstitialCooldown: const Duration(seconds: 30),
    ),
  );
  runApp(const MonetizationDemoApp());
}

class MonetizationDemoApp extends StatelessWidget {
  const MonetizationDemoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Monetization Kit Demo',
      theme: ThemeData(colorSchemeSeed: Colors.indigo, useMaterial3: true),
      home: const DemoHomePage(),
    );
  }
}

class DemoHomePage extends StatefulWidget {
  const DemoHomePage({super.key});

  @override
  State<DemoHomePage> createState() => _DemoHomePageState();
}

class _DemoHomePageState extends State<DemoHomePage> {
  String _status = 'Ready';
  int _coins = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Flutter Monetization Kit')),
      body: ValueListenableBuilder<EntitlementState>(
        valueListenable: MonetizationKit.entitlements,
        builder: (context, entitlement, _) {
          return Column(
            children: [
              Expanded(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('Pro / Ads Removed: ${entitlement.isAdsRemoved}'),
                        Text('Coins: $_coins | Status: $_status'),
                        const SizedBox(height: 20),
                        FilledButton(
                          onPressed: () async {
                            final shown = await MonetizationKit.ads
                                .showInterstitialIfReady();
                            if (!mounted) return;
                            setState(
                              () => _status =
                                  shown ? 'Interstitial shown' : 'On cooldown',
                            );
                          },
                          child: const Text('Finish Level (Interstitial)'),
                        ),
                        const SizedBox(height: 8),
                        OutlinedButton(
                          onPressed: () => MonetizationKit.ads.showRewarded(
                            onRewardEarned: (reward) {
                              if (mounted) {
                                setState(() {
                                  _coins += reward.amount.toInt();
                                  _status = 'Reward earned';
                                });
                              }
                            },
                          ),
                          child: const Text('Watch Rewarded Ad'),
                        ),
                        const SizedBox(height: 8),
                        TextButton(
                          onPressed: () => MonetizationKit.iap.showPaywall(
                            context,
                          ),
                          child: const Text('Remove Ads / VIP'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SmartAdBanner(),
            ],
          );
        },
      ),
    );
  }
}
