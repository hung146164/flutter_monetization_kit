// Flow: Entitlement-aware banner widget that collapses to zero height when Remove Ads is active.
// Public: SmartAdBanner
// Depends: package:flutter/foundation.dart, package:flutter/widgets.dart, ../ads_service.dart, ../../iap/iap_service.dart
// CalledBy: flutter_monetization_kit.dart, app screens, tests

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../../iap/iap_service.dart';
import '../ads_service.dart';

/// Displays a platform banner ad and hides completely (0px height) once `isAdsRemoved` is true.
class SmartAdBanner extends StatelessWidget {
  const SmartAdBanner({
    super.key,
    this.adsService,
    this.entitlements,
    this.padding = EdgeInsets.zero,
    this.useSafeArea = true,
  });

  static AdsService Function()? defaultAdsServiceProvider;
  static ValueListenable<EntitlementState> Function()?
      defaultEntitlementsProvider;

  final AdsService? adsService;
  final ValueListenable<EntitlementState>? entitlements;
  final EdgeInsetsGeometry padding;
  final bool useSafeArea;

  @override
  Widget build(BuildContext context) {
    final resolvedEntitlements =
        entitlements ?? defaultEntitlementsProvider?.call();
    final resolvedAds = adsService ?? defaultAdsServiceProvider?.call();

    if (resolvedEntitlements == null || resolvedAds == null) {
      throw StateError(
        'MonetizationKit.init() must be called before rendering SmartAdBanner, '
        'or pass adsService and entitlements explicitly.',
      );
    }

    return ValueListenableBuilder<EntitlementState>(
      valueListenable: resolvedEntitlements,
      builder: (context, state, _) {
        if (state.isAdsRemoved) {
          return const SizedBox.shrink(key: Key('smart_ad_banner_hidden'));
        }
        Widget banner = resolvedAds.buildBannerWidget(context);
        if (padding != EdgeInsets.zero) {
          banner = Padding(padding: padding, child: banner);
        }
        if (useSafeArea) {
          banner = SafeArea(top: false, child: banner);
        }
        return banner;
      },
    );
  }
}
