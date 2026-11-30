// Flow: Consent gate interface and conditional factory executed before MobileAds init.
// Public: UmpConsentManager, ConsentResult, createUmpConsentManager
// Depends: ../config/monetization_config.dart, ump_consent_stub.dart / ump_consent_mobile.dart
// CalledBy: flutter_monetization_kit.dart

import 'package:flutter/foundation.dart';

import '../config/monetization_config.dart';
import 'ump_consent_stub.dart'
    if (dart.library.io) 'ump_consent_mobile.dart' as impl;

/// Outcome of the UMP / privacy consent check before initializing Ads.
@immutable
class ConsentResult {
  const ConsentResult({
    required this.canRequestAds,
    required this.status,
    this.isPrivacyOptionsRequired = false,
    this.errorMessage,
  });

  final bool canRequestAds;
  final String status;
  final bool isPrivacyOptionsRequired;
  final String? errorMessage;
}

/// Platform-agnostic privacy consent coordinator (Google UMP on mobile, no-op on Web/tests).
abstract class UmpConsentManager {
  Future<ConsentResult> gatherConsent({
    bool debugGeographyEea = false,
    List<String> testDeviceIdentifiers = const [],
  });

  Future<void> showPrivacyOptionsForm();
}

/// Creates the platform-safe [UmpConsentManager] without pulling mobile plugins onto Web.
UmpConsentManager createUmpConsentManager(MonetizationConfig config) {
  return impl.createPlatformConsentManager(config);
}
