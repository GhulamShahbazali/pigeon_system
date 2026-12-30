import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import '../logging/app_logger.dart';
import '../theme/app_colors.dart';
import 'google_ads_info.dart';

/// An ad over the whole screen, loaded and waiting.
abstract interface class ReadyAd {
  /// Shows it and ends when it is closed. True when the reward was earned.
  Future<bool> show();
  void dispose();
}

/// An ad inside a page.
typedef AdView = ({Widget widget, double height, VoidCallback dispose});

/// The only place that talks to Google's ads library.
class GoogleAdNetwork {
  const GoogleAdNetwork();

  static bool _personal = true;
  static AdRequest get _request => AdRequest(nonPersonalizedAds: !_personal);

  /// Asks for consent where the law wants it, then starts. False: no ads.
  Future<bool> start() async {
    if (defaultTargetPlatform != TargetPlatform.android) return false;
    var unknown = false;
    final asked = Completer<void>();
    ConsentInformation.instance.requestConsentInfoUpdate(
      ConsentRequestParameters(),
      () => ConsentForm.loadAndShowConsentFormIfRequired((error) {
        if (error != null) AppLogger.warn('ADS', 'consent form not shown', error.message);
        asked.complete();
      }),
      (error) {
        // Also when no privacy message was made in AdMob yet.
        AppLogger.warn('ADS', 'consent not known', error.message);
        unknown = true;
        asked.complete();
      },
    );
    await asked.future;
    _personal = await ConsentInformation.instance.canRequestAds();
    if (!_personal && !unknown) return false;
    await MobileAds.instance.initialize();
    return true;
  }

  /// Where the law wants it, people can change their mind about their data.
  Future<bool> hasPrivacyChoices() async =>
      await ConsentInformation.instance.getPrivacyOptionsRequirementStatus() == PrivacyOptionsRequirementStatus.required;

  void showPrivacyChoices() => ConsentForm.showPrivacyOptionsForm((error) {
        if (error != null) AppLogger.warn('ADS', 'privacy choices not shown', error.message);
      });

  Future<ReadyAd?> load(GoogleAdKind kind, String unit) {
    final result = Completer<ReadyAd?>();
    void failed(LoadAdError error) {
      _notLoaded(kind, error);
      result.complete(null);
    }

    switch (kind) {
      case GoogleAdKind.interstitial:
        InterstitialAd.load(
          adUnitId: unit,
          request: _request,
          adLoadCallback: InterstitialAdLoadCallback(
            onAdLoaded: (ad) => result.complete(_Ready(
                ad, (callback, _) => (ad..fullScreenContentCallback = callback).show())),
            onAdFailedToLoad: failed,
          ),
        );
      case GoogleAdKind.rewarded:
        RewardedAd.load(
          adUnitId: unit,
          request: _request,
          rewardedAdLoadCallback: RewardedAdLoadCallback(
            onAdLoaded: (ad) => result.complete(_Ready(ad,
                (callback, earned) => (ad..fullScreenContentCallback = callback).show(onUserEarnedReward: (_, __) => earned()))),
            onAdFailedToLoad: failed,
          ),
        );
      case GoogleAdKind.rewardedInterstitial:
        RewardedInterstitialAd.load(
          adUnitId: unit,
          request: _request,
          rewardedInterstitialAdLoadCallback: RewardedInterstitialAdLoadCallback(
            onAdLoaded: (ad) => result.complete(_Ready(ad,
                (callback, earned) => (ad..fullScreenContentCallback = callback).show(onUserEarnedReward: (_, __) => earned()))),
            onAdFailedToLoad: failed,
          ),
        );
      case GoogleAdKind.appOpen:
        AppOpenAd.load(
          adUnitId: unit,
          request: _request,
          adLoadCallback: AppOpenAdLoadCallback(
            onAdLoaded: (ad) => result.complete(_Ready(
                ad, (callback, _) => (ad..fullScreenContentCallback = callback).show())),
            onAdFailedToLoad: failed,
          ),
        );
      case GoogleAdKind.banner || GoogleAdKind.native:
        throw ArgumentError('$kind sits inside a page');
    }
    return result.future;
  }

  Future<AdView?> loadBanner(String unit, double width) async {
    final size = await AdSize.getCurrentOrientationAnchoredAdaptiveBannerAdSize(width.truncate());
    if (size == null) return null;
    final loaded = Completer<bool>();
    final ad = BannerAd(
      adUnitId: unit,
      size: size,
      request: _request,
      listener: BannerAdListener(
        // It comes again each time Google changes the banner.
        onAdLoaded: (_) => loaded.isCompleted ? null : loaded.complete(true),
        onAdFailedToLoad: (_, error) {
          _notLoaded(GoogleAdKind.banner, error);
          if (!loaded.isCompleted) loaded.complete(false);
        },
      ),
    );
    return _view(GoogleAdKind.banner, ad, loaded.future, size.height.toDouble(), width: size.width.toDouble());
  }

  /// Google's own layout in the app's colours: [big] with a photo or video.
  Future<AdView?> loadNative(String unit, {required bool big}) {
    final loaded = Completer<bool>();
    final ad = NativeAd(
      adUnitId: unit,
      request: _request,
      listener: NativeAdListener(
        onAdLoaded: (_) => loaded.complete(true),
        onAdFailedToLoad: (_, error) {
          _notLoaded(GoogleAdKind.native, error);
          loaded.complete(false);
        },
      ),
      nativeTemplateStyle: NativeTemplateStyle(
        templateType: big ? TemplateType.medium : TemplateType.small,
        mainBackgroundColor: AppColors.card,
        cornerRadius: 12,
        callToActionTextStyle: NativeTemplateTextStyle(textColor: AppColors.card, backgroundColor: AppColors.brand, size: 15),
        primaryTextStyle: NativeTemplateTextStyle(textColor: AppColors.ink, size: 15),
        secondaryTextStyle: NativeTemplateTextStyle(textColor: AppColors.sub, size: 13),
        tertiaryTextStyle: NativeTemplateTextStyle(textColor: AppColors.ink2, size: 13),
      ),
    );
    return _view(GoogleAdKind.native, ad, loaded.future, big ? 350 : 92);
  }

  Future<AdView?> _view(GoogleAdKind kind, AdWithView ad, Future<bool> loaded, double height, {double? width}) async {
    await ad.load();
    if (await loaded) {
      AppLogger.info('ADS', '${kind.name} shown');
      return (widget: SizedBox(width: width, height: height, child: AdWidget(ad: ad)), height: height, dispose: ad.dispose);
    }
    await ad.dispose();
    return null;
  }

  static void _notLoaded(GoogleAdKind kind, LoadAdError error) =>
      AppLogger.warn('ADS', 'no ${kind.name} ad (${error.code})', error.message);
}

class _Ready<T extends AdWithoutView> implements ReadyAd {
  final T _ad;
  final Future<void> Function(FullScreenContentCallback<T> callback, VoidCallback earned) _show;

  _Ready(this._ad, this._show);

  @override
  Future<bool> show() {
    final closed = Completer<bool>();
    var earned = false;
    void end(T ad) {
      ad.dispose();
      if (!closed.isCompleted) closed.complete(earned);
    }

    _show(
      FullScreenContentCallback<T>(
        onAdDismissedFullScreenContent: end,
        onAdFailedToShowFullScreenContent: (ad, error) {
          AppLogger.warn('ADS', 'ad not shown', error.message);
          end(ad);
        },
      ),
      () => earned = true,
    );
    return closed.future;
  }

  @override
  void dispose() => _ad.dispose();
}
