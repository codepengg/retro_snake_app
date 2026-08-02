import 'package:google_mobile_ads/google_mobile_ads.dart';

class AdManager {
  // Use test ad unit IDs for development - swap with production IDs when ready to deploy
  static const String bannerAdUnitId = 'ca-app-pub-3940256099942544/6300978111';
  static const String interstitialAdUnitId = 'ca-app-pub-3940256099942544/1033173712';

  // Production ad unit IDs (uncomment when deploying to Play Store)
  // static const String bannerAdUnitId = 'ca-app-pub-6946399328028291/9663364453';
  // static const String interstitialAdUnitId = 'ca-app-pub-6946399328028291/2619443957';

  static InterstitialAd? _interstitialAd;
  static BannerAd? _bannerAd;

  static Future<void> initializeAds() async {
    await MobileAds.instance.initialize();
  }

  static BannerAd createBannerAd() {
    return BannerAd(
      adUnitId: bannerAdUnitId,
      size: AdSize.banner,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdFailedToLoad: (ad, error) {
          ad.dispose();
        },
      ),
    );
  }

  static void loadBannerAd(Function(BannerAd) onAdLoaded) {
    final bannerAd = createBannerAd();
    bannerAd.load().then((_) {
      onAdLoaded(bannerAd);
    });
  }

  static void loadInterstitialAd() {
    InterstitialAd.load(
      adUnitId: interstitialAdUnitId,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) {
          _interstitialAd = ad;
        },
        onAdFailedToLoad: (LoadAdError error) {
          _interstitialAd = null;
        },
      ),
    );
  }

  static Future<void> showInterstitialAd() async {
    if (_interstitialAd != null) {
      _interstitialAd!.fullScreenContentCallback = FullScreenContentCallback(
        onAdDismissedFullScreenContent: (ad) {
          ad.dispose();
          _interstitialAd = null;
          loadInterstitialAd();
        },
        onAdFailedToShowFullScreenContent: (ad, error) {
          ad.dispose();
          _interstitialAd = null;
          loadInterstitialAd();
        },
      );
      await _interstitialAd!.show();
    }
  }

  static void disposeBannerAd() {
    _bannerAd?.dispose();
    _bannerAd = null;
  }

  static void disposeInterstitialAd() {
    _interstitialAd?.dispose();
    _interstitialAd = null;
  }

  static void disposeAllAds() {
    disposeBannerAd();
    disposeInterstitialAd();
  }
}
