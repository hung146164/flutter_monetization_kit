// Flow: Web and offline test stub for UMP consent (never pulls native AdMob SDK).
// Public: UmpConsentStub, createPlatformConsentManager
// Depends: ../config/monetization_config.dart, ump_consent_manager.dart
// CalledBy: ump_consent_manager.dart

import '../config/monetization_config.dart';
import 'ump_consent_manager.dart';

/// No-op consent manager for Web previews, desktop, and `--network none` tests.
class UmpConsentStub implements UmpConsentManager {
  const UmpConsentStub();

  @override
  Future<ConsentResult> gatherConsent({
    bool debugGeographyEea = false,
    List<String> testDeviceIdentifiers = const [],
  }) async {
    return const ConsentResult(
      canRequestAds: true,
      status: 'stub_skipped',
    );
  }

  @override
  Future<void> showPrivacyOptionsForm() async {}
}

UmpConsentManager createPlatformConsentManager(MonetizationConfig config) {
  return const UmpConsentStub();
}
