# AI Agent 5-Minute Integration Guide

Integrate AdMob + UMP + IAP into any Flutter app in one turn without touching native SDK quirks.

## 1. Add Dependency (`pubspec.yaml`)
```yaml
dependencies:
  flutter_monetization_kit:
    path: ../flutter_monetization_kit # or git URL
```
*(For recurring subscriptions via RevenueCat, also add `flutter_monetization_kit_revenuecat`.)*

## 2. Patch Native Android & iOS Files (Idempotent)
Run once (defaults safely to Google Test App IDs):
```bash
dart run flutter_monetization_kit:setup_monetization --app-dir .
```
Or pass `--config templates/monetization.example.json` / `--dry-run`.

## 3. Wire the 4 Core Calls in Dart
1. Before `runApp(...)` in `main.dart`:
```dart
WidgetsFlutterBinding.ensureInitialized();
await MonetizationKit.init(MonetizationConfig.fromEnvironment());
```
2. Bottom banner on screens (auto-hides on purchase/restore):
```dart
const SmartAdBanner()
```
3. Interstitial at natural breakpoints (built-in cooldown prevents spam):
```dart
await MonetizationKit.ads.showInterstitialIfReady();
```
4. Remove Ads / VIP Paywall button (includes Restore Purchases + legal actions):
```dart
await MonetizationKit.iap.showPaywall(context);
```
Optional Rewarded Ad:
```dart
await MonetizationKit.ads.showRewarded(onRewardEarned: (reward) {});
```

## 4. Production Release Secrets (CI Only)
Never commit real AdMob/RevenueCat keys. Pass them at release build time:
```bash
flutter build appbundle --release \
  --dart-define=ADMOB_ANDROID_BANNER_ID=ca-app-pub-xxx/yyy \
  --dart-define=ADMOB_ANDROID_INTERSTITIAL_ID=ca-app-pub-xxx/zzz \
  --dart-define=ADMOB_ANDROID_REWARDED_ID=ca-app-pub-xxx/www \
  --dart-define=ADMOB_ANDROID_APP_OPEN_ID=ca-app-pub-xxx/vvv
```
Debug builds ALWAYS enforce Google Test Ad IDs automatically.

## 5. Verify Web & Offline Safety
```bash
flutter analyze && flutter test && flutter build web --no-wasm-dry-run
```
