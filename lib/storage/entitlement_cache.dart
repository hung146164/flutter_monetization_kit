// Flow: Offline entitlement cache persisted via SharedPreferences across cold app starts.
// Public: EntitlementCache
// Depends: package:flutter/foundation.dart, package:shared_preferences/shared_preferences.dart
// CalledBy: iap_service.dart, iap_mock_service.dart, direct_store_iap_mobile.dart, revenuecat_iap.dart

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Immutable entitlement snapshot shared across Ads, Paywall, and app widgets.
@immutable
class EntitlementState {
  const EntitlementState({
    required this.isAdsRemoved,
    required this.isPro,
    this.activeProductIds = const <String>{},
    this.updatedAt,
    this.isLoading = false,
    this.lastError,
  });

  const EntitlementState.empty({this.isLoading = false})
    : isAdsRemoved = false,
      isPro = false,
      activeProductIds = const <String>{},
      updatedAt = null,
      lastError = null;

  final bool isAdsRemoved;
  final bool isPro;
  final Set<String> activeProductIds;
  final DateTime? updatedAt;
  final bool isLoading;
  final String? lastError;

  EntitlementState copyWith({
    bool? isAdsRemoved,
    bool? isPro,
    Set<String>? activeProductIds,
    DateTime? updatedAt,
    bool? isLoading,
    String? lastError,
    bool clearError = false,
  }) {
    return EntitlementState(
      isAdsRemoved: isAdsRemoved ?? this.isAdsRemoved,
      isPro: isPro ?? this.isPro,
      activeProductIds: activeProductIds ?? this.activeProductIds,
      updatedAt: updatedAt ?? this.updatedAt,
      isLoading: isLoading ?? this.isLoading,
      lastError: clearError ? null : (lastError ?? this.lastError),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is EntitlementState &&
        other.isAdsRemoved == isAdsRemoved &&
        other.isPro == isPro &&
        setEquals(other.activeProductIds, activeProductIds) &&
        other.updatedAt == updatedAt &&
        other.isLoading == isLoading &&
        other.lastError == lastError;
  }

  @override
  int get hashCode => Object.hash(
    isAdsRemoved,
    isPro,
    Object.hashAllUnordered(activeProductIds),
    updatedAt,
    isLoading,
    lastError,
  );
}

/// Offline persistence for VIP / Remove Ads state so offline launches keep ads hidden.
class EntitlementCache {
  EntitlementCache({this._preferences});

  static const String _keyAdsRemoved = 'fmk_entitlement_ads_removed';
  static const String _keyIsPro = 'fmk_entitlement_is_pro';
  static const String _keyProductIds = 'fmk_entitlement_product_ids';
  static const String _keyUpdatedAt = 'fmk_entitlement_updated_at';

  SharedPreferences? _preferences;

  Future<SharedPreferences> _prefs() async {
    return _preferences ??= await SharedPreferences.getInstance();
  }

  Future<EntitlementState> load() async {
    try {
      final prefs = await _prefs();
      final isAdsRemoved = prefs.getBool(_keyAdsRemoved) ?? false;
      final isPro = prefs.getBool(_keyIsPro) ?? false;
      final ids = (prefs.getStringList(_keyProductIds) ?? const <String>[])
          .toSet();
      final updatedRaw = prefs.getString(_keyUpdatedAt);
      return EntitlementState(
        isAdsRemoved: isAdsRemoved,
        isPro: isPro,
        activeProductIds: Set<String>.unmodifiable(ids),
        updatedAt: updatedRaw == null ? null : DateTime.tryParse(updatedRaw),
      );
    } catch (_) {
      return const EntitlementState.empty();
    }
  }

  Future<void> save(EntitlementState state) async {
    final prefs = await _prefs();
    await prefs.setBool(_keyAdsRemoved, state.isAdsRemoved);
    await prefs.setBool(_keyIsPro, state.isPro);
    await prefs.setStringList(
      _keyProductIds,
      state.activeProductIds.toList(growable: false),
    );
    if (state.updatedAt != null) {
      await prefs.setString(_keyUpdatedAt, state.updatedAt!.toIso8601String());
    }
  }

  Future<void> clear() async {
    final prefs = await _prefs();
    await prefs.remove(_keyAdsRemoved);
    await prefs.remove(_keyIsPro);
    await prefs.remove(_keyProductIds);
    await prefs.remove(_keyUpdatedAt);
  }
}
