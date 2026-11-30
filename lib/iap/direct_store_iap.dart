// Flow: Conditional factory routing Direct Store IAP to mobile plugin on IO or mock on Web.
// Public: createDirectStoreIap
// Depends: package:flutter/foundation.dart, ../config/monetization_config.dart, iap_service.dart, direct_store_iap_stub.dart / direct_store_iap_mobile.dart
// CalledBy: iap_service.dart

import 'package:flutter/foundation.dart';

import '../config/monetization_config.dart';
import 'direct_store_iap_stub.dart'
    if (dart.library.io) 'direct_store_iap_mobile.dart' as impl;
import 'iap_service.dart';

/// Creates a store-backed IAP provider on supported mobile OSes and a mock on Web/tests.
IapProvider createDirectStoreIap({
  required MonetizationConfig config,
  required EntitlementCache cache,
  ValueChanged<bool>? onModalVisibilityChanged,
}) {
  return impl.createPlatformDirectStoreIap(
    config: config,
    cache: cache,
    onModalVisibilityChanged: onModalVisibilityChanged,
  );
}
