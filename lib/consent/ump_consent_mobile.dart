// Flow: Mobile Google UMP (GDPR/EEA) consent flow with safe fallback on non-mobile IO.
// Public: UmpConsentMobile, createPlatformConsentManager
// Depends: dart:io, package:flutter/foundation.dart, package:google_mobile_ads/google_mobile_ads.dart, ump_consent_manager.dart
// CalledBy: ump_consent_manager.dart

import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart' as gma;

import '../config/monetization_config.dart';
import 'ump_consent_manager.dart';
import 'ump_consent_stub.dart';

/// Runs Google User Messaging Platform (UMP) consent update and form presentation.
class UmpConsentMobile implements UmpConsentManager {
  const UmpConsentMobile();

  @override
  Future<ConsentResult> gatherConsent({
    bool debugGeographyEea = false,
    List<String> testDeviceIdentifiers = const [],
  }) async {
    final completer = Completer<ConsentResult>();
    final debugSettings = (debugGeographyEea || testDeviceIdentifiers.isNotEmpty)
        ? gma.ConsentDebugSettings(
            debugGeography: debugGeographyEea
                ? gma.DebugGeography.debugGeographyEea
                : gma.DebugGeography.debugGeographyDisabled,
            testIdentifiers: testDeviceIdentifiers,
          )
        : null;

    final params = gma.ConsentRequestParameters(
      consentDebugSettings: debugSettings,
    );

    try {
      gma.ConsentInformation.instance.requestConsentInfoUpdate(
        params,
        () async {
          try {
            await gma.ConsentForm.loadAndShowConsentFormIfRequired((formError) async {
              final result = await _readCurrentConsentState(
                status: formError == null ? 'completed' : 'form_error',
                errorMessage: formError?.message,
              );
              if (!completer.isCompleted) {
                completer.complete(result);
              }
            });
          } catch (error) {
            if (!completer.isCompleted) {
              completer.complete(
                ConsentResult(
                  canRequestAds: true,
                  status: 'fallback_after_form_exception',
                  errorMessage: error.toString(),
                ),
              );
            }
          }
        },
        (formError) async {
          final result = await _readCurrentConsentState(
            status: 'update_failed_fallback',
            errorMessage: formError.message,
            fallbackCanRequest: true,
          );
          if (!completer.isCompleted) {
            completer.complete(result);
          }
        },
      );
    } catch (error) {
      if (!completer.isCompleted) {
        completer.complete(
          ConsentResult(
            canRequestAds: true,
            status: 'exception_fallback',
            errorMessage: error.toString(),
          ),
        );
      }
    }

    return completer.future.timeout(
      const Duration(seconds: 12),
      onTimeout: () => const ConsentResult(
        canRequestAds: true,
        status: 'timeout_fallback',
      ),
    );
  }

  @override
  Future<void> showPrivacyOptionsForm() async {
    final completer = Completer<void>();
    try {
      await gma.ConsentForm.showPrivacyOptionsForm((_) {
        if (!completer.isCompleted) completer.complete();
      });
    } catch (_) {
      if (!completer.isCompleted) completer.complete();
    }
    return completer.future;
  }

  Future<ConsentResult> _readCurrentConsentState({
    required String status,
    String? errorMessage,
    bool fallbackCanRequest = false,
  }) async {
    try {
      final canRequest = await gma.ConsentInformation.instance.canRequestAds();
      final privacyStatus = await gma.ConsentInformation.instance
          .getPrivacyOptionsRequirementStatus();
      return ConsentResult(
        canRequestAds: canRequest || fallbackCanRequest,
        status: status,
        isPrivacyOptionsRequired:
            privacyStatus == gma.PrivacyOptionsRequirementStatus.required,
        errorMessage: errorMessage,
      );
    } catch (error) {
      return ConsentResult(
        canRequestAds: true,
        status: 'state_read_fallback',
        errorMessage: errorMessage ?? error.toString(),
      );
    }
  }
}

UmpConsentManager createPlatformConsentManager(MonetizationConfig config) {
  final isMobile = !kIsWeb && (Platform.isAndroid || Platform.isIOS);
  if (config.useMockServices || !isMobile) {
    return const UmpConsentStub();
  }
  return const UmpConsentMobile();
}
