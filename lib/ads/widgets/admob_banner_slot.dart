// Flow: Mobile-only adaptive AdMob banner widget rendered inside SmartAdBanner.
// Public: AdMobBannerSlot
// Depends: dart:async, package:flutter/widgets.dart, package:google_mobile_ads/google_mobile_ads.dart
// CalledBy: admob_mobile_service.dart

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart' as gma;

/// Internal adaptive BannerAd loader isolated to `dart.library.io`.
class AdMobBannerSlot extends StatefulWidget {
  const AdMobBannerSlot({super.key, required this.adUnitId});

  final String adUnitId;

  @override
  State<AdMobBannerSlot> createState() => _AdMobBannerSlotState();
}

class _AdMobBannerSlotState extends State<AdMobBannerSlot> {
  gma.BannerAd? _banner;
  bool _loaded = false;
  bool _loading = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_loading && _banner == null) {
      _loading = true;
      unawaited(_loadBanner());
    }
  }

  Future<void> _loadBanner() async {
    final width = MediaQuery.sizeOf(context).width.truncate();
    final adaptiveSize = width > 0
        ? await gma.AdSize.getLargeAnchoredAdaptiveBannerAdSize(width)
        : null;
    if (!mounted) return;

    final banner = gma.BannerAd(
      size: adaptiveSize ?? gma.AdSize.banner,
      adUnitId: widget.adUnitId,
      request: const gma.AdRequest(),
      listener: gma.BannerAdListener(
        onAdLoaded: (_) {
          if (mounted) setState(() => _loaded = true);
        },
        onAdFailedToLoad: (ad, _) {
          unawaited(ad.dispose());
          if (mounted) {
            setState(() {
              _banner = null;
              _loaded = false;
            });
          }
        },
      ),
    );
    _banner = banner;
    await banner.load();
  }

  @override
  void dispose() {
    unawaited(_banner?.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final banner = _banner;
    if (!_loaded || banner == null) {
      return const SizedBox.shrink();
    }
    return SizedBox(
      width: banner.size.width.toDouble(),
      height: banner.size.height.toDouble(),
      child: gma.AdWidget(ad: banner),
    );
  }
}
