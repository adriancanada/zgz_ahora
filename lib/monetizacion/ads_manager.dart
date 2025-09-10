import 'dart:io';
import 'package:flutter/material.dart'; // <--- ESTE IMPORT FALTABA
import 'package:google_mobile_ads/google_mobile_ads.dart';

/// Gestor simple para inicializar AdMob y crear banners/interstitials.
/// Usa IDs de PRUEBA. Sustituye por los tuyos cuando publiques.
class AdsManager {
  static bool _initialized = false;

  static Future<void> init() async {
    if (_initialized) return;
    await MobileAds.instance.initialize();
    _initialized = true;
  }

  /// Ad unit de Banner (PRUEBA)
  static String get bannerUnitId {
    if (Platform.isAndroid) {
      return 'ca-app-pub-3940256099942544/6300978111';
    } else if (Platform.isIOS) {
      return 'ca-app-pub-3940256099942544/2934735716';
    }
    throw UnsupportedError('Plataforma no soportada');
  }

  /// Ad unit de Interstitial (PRUEBA)
  static String get interstitialUnitId {
    if (Platform.isAndroid) {
      return 'ca-app-pub-3940256099942544/1033173712';
    } else if (Platform.isIOS) {
      return 'ca-app-pub-3940256099942544/4411468910';
    }
    throw UnsupportedError('Plataforma no soportada');
  }
}

/// Widget sencillo para mostrar un Banner en la parte inferior de una pantalla.
class AdBanner extends StatefulWidget {
  final AdSize size;
  const AdBanner({super.key, this.size = AdSize.banner});

  @override
  State<AdBanner> createState() => _AdBannerState();
}

class _AdBannerState extends State<AdBanner> {
  BannerAd? _ad;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _ad = BannerAd(
      size: widget.size,
      adUnitId: AdsManager.bannerUnitId,
      listener: BannerAdListener(
        onAdLoaded: (ad) => setState(() => _loaded = true),
        onAdFailedToLoad: (ad, err) {
          ad.dispose();
          // print('Banner error: $err');
        },
      ),
      request: const AdRequest(),
    )..load();
  }

  @override
  void dispose() {
    _ad?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded || _ad == null) return const SizedBox.shrink();
    return SizedBox(
      width: _ad!.size.width.toDouble(),
      height: _ad!.size.height.toDouble(),
      child: AdWidget(ad: _ad!),
    );
  }
}

/// Cargador sencillo de Interstitial.
class InterstitialLoader {
  InterstitialAd? _ad;

  Future<void> load() async {
    await InterstitialAd.load(
      adUnitId: AdsManager.interstitialUnitId,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) => _ad = ad,
        onAdFailedToLoad: (err) => _ad = null,
      ),
    );
  }

  Future<bool> showIfAvailable() async {
    if (_ad == null) return false;
    _ad!.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) => ad.dispose(),
      onAdFailedToShowFullScreenContent: (ad, err) => ad.dispose(),
    );
    await _ad!.show();
    _ad = null;
    return true;
  }
}
