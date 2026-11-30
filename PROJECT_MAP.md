# flutter_monetization_kit — Project Map

One-way Flow-First package for AdMob + UMP + IAP (`DirectStore` & optional `RevenueCat`), Web/offline safe.

## 1-Way Flow
`config` -> `storage` -> `consent` / `iap` / `ads` -> `widgets` -> `flutter_monetization_kit.dart`

## Quick Integration (5 lines)
```dart
await MonetizationKit.init(MonetizationConfig.fromEnvironment());
const SmartAdBanner(); // bottom banner (auto-hides on Remove Ads)
await MonetizationKit.ads.showInterstitialIfReady();
await MonetizationKit.iap.showPaywall(context);
```

## Directory & Files
- `lib/flutter_monetization_kit.dart` — Single public export + `MonetizationKit` facade
- `lib/config/monetization_config.dart` — Safe Test IDs in debug, `--dart-define` in release
- `lib/storage/entitlement_cache.dart` — `EntitlementState` + offline `SharedPreferences` cache
- `lib/consent/ump_consent_manager.dart` — UMP GDPR/EEA interface + conditional factory
- `lib/consent/ump_consent_mobile.dart` — Mobile `ConsentInformation` / `ConsentForm`
- `lib/consent/ump_consent_stub.dart` — Web & offline test no-op stub
- `lib/ads/ads_service.dart` — `AdsService` interface + conditional import factory
- `lib/ads/admob_mobile_service.dart` — Mobile Banner/Interstitial(cooldown)/Rewarded/AppOpen
- `lib/ads/ads_mock_service.dart` — Web & offline test mock with cooldown tracking
- `lib/ads/widgets/smart_ad_banner.dart` — Collapses to 0px when `isAdsRemoved == true`
- `lib/ads/widgets/admob_banner_slot.dart` — Adaptive AdMob `BannerAd` widget (mobile only)
- `lib/iap/iap_service.dart` — `IapProvider`, `IapProduct`, `IapPurchaseResult`, factory
- `lib/iap/direct_store_iap.dart` — Conditional Direct Store IAP factory
- `lib/iap/direct_store_iap_mobile.dart` — `in_app_purchase` + mandatory `completePurchase()`
- `lib/iap/direct_store_iap_stub.dart` — Web fallback to `IapMockService`
- `lib/iap/iap_mock_service.dart` — Web & offline mock with real cache persistence
- `lib/iap/revenuecat_iap.dart` — `RevenueCatIapService` + `RevenueCatBridge`
- `lib/iap/widgets/paywall_sheet.dart` — Modal paywall (prices, Restore, Terms/Privacy)
- `lib/iap/widgets/paywall_product_card.dart` — Selectable SKU card inside paywall
- `lib/cli/native_patcher.dart` — Idempotent AndroidManifest / Gradle / Info.plist patcher
- `bin/setup_monetization.dart` — CLI entrypoint (`setup_monetization`)
- `packages/flutter_monetization_kit_revenuecat/` — Optional `PurchasesFlutterBridge`
- `templates/` & `example/` — Config templates + minimal demo app
