// Flow: Web stub returning IapMockService when dart.library.io is unavailable.
// Public: createPlatformDirectStoreIap
// Depends: package:flutter/foundation.dart, ../config/monetization_config.dart, iap_mock_service.dart, iap_service.dart
// CalledBy: direct_store_iap.dart

import 'package:flutter/foundation.dart';

import '../config/monetization_config.dart';
import 'iap_mock_service.dart';
import 'iap_service.dart';

IapProvider createPlatformDirectStoreIap({
  required MonetizationConfig config,
  required EntitlementCache cache,
  ValueChanged<bool>? onModalVisibilityChanged,
}) {
  return IapMockService(
    config: config,
    cache: cache,
    onModalVisibilityChanged: onModalVisibilityChanged,
  );
}
