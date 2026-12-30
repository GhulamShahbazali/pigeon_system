import 'dart:async';
import 'package:flutter/material.dart';
import '../di/injection_container.dart';
import '../localization/app_strings.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../widgets/app_button.dart';
import 'ad_widgets.dart';
import 'ads_service.dart';
import 'google_ad_network.dart';
import 'google_ads.dart';

/// Loads one ad for a place in a page, and again when the panel changes it.
abstract class _PlacedAdState<T extends StatefulWidget> extends State<T> {
  final ads = sl<GoogleAds>();
  AdView? view;
  String? _unit;

  String? unitNow();
  Future<AdView?> load(String unit);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_unit != null) return;
    ads.removeListener(_follow);
    ads.addListener(_follow);
    _follow();
  }

  Future<void> _follow() async {
    final unit = unitNow();
    if (unit == _unit) return;
    _unit = unit;
    final old = view;
    if (old != null) {
      setState(() => view = null);
      // The page must have let go of it first.
      WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
    }
    if (unit == null) return;
    final loaded = await load(unit);
    if (loaded == null) return;
    if (!mounted || _unit != unit) return loaded.dispose();
    setState(() => view = loaded);
  }

  @override
  void dispose() {
    ads.removeListener(_follow);
    _unit = null;
    view?.dispose();
    super.dispose();
  }
}

/// A page with a banner under it, never over it. It makes way for the keyboard,
/// so that nobody taps it while typing.
class WithBanner extends StatefulWidget {
  /// The name the panel knows this screen by.
  final String screen;
  final Widget child;

  const WithBanner({super.key, required this.screen, required this.child});

  @override
  State<WithBanner> createState() => _WithBannerState();
}

class _WithBannerState extends _PlacedAdState<WithBanner> {
  @override
  String? unitNow() => ads.bannerFor(widget.screen);

  @override
  Future<AdView?> load(String unit) => ads.network.loadBanner(unit, MediaQuery.sizeOf(context).width);

  @override
  Widget build(BuildContext context) {
    final banner = MediaQuery.viewInsetsOf(context).bottom > 0 ? null : view;
    return ColoredBox(
      color: AppColors.card,
      child: Column(
        children: [
          Expanded(
            child: MediaQuery.removePadding(context: context, removeBottom: banner != null, child: widget.child),
          ),
          if (banner != null)
            DecoratedBox(
              decoration: const BoxDecoration(border: Border(top: BorderSide(color: AppColors.line))),
              child: SafeArea(top: false, child: Center(heightFactor: 1, child: banner.widget)),
            ),
        ],
      ),
    );
  }
}

/// The ad at one place of a list: an own one while any is running, else Google's.
class ListAd extends StatelessWidget {
  final AdsService ads;

  /// The how-manieth ad of the list this is.
  final int turn;

  /// The size of a post, or one line high.
  final bool big;

  const ListAd({super.key, required this.ads, required this.turn, required this.big});

  @override
  Widget build(BuildContext context) {
    final own = ads.pick(turn);
    if (own == null) return _GoogleNative(big: big);
    return big ? AdCard(ads: ads, ad: own) : AdBanner(ads: ads, ad: own);
  }
}

class _GoogleNative extends StatefulWidget {
  final bool big;
  const _GoogleNative({required this.big});

  @override
  State<_GoogleNative> createState() => _GoogleNativeState();
}

class _GoogleNativeState extends _PlacedAdState<_GoogleNative> with AutomaticKeepAliveClientMixin {
  /// Scrolling back shows the same ad instead of asking for another.
  @override
  bool get wantKeepAlive => true;

  @override
  String? unitNow() => ads.nativeUnit;

  @override
  Future<AdView?> load(String unit) => ads.network.loadNative(unit, big: widget.big);

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final ad = view;
    if (ad == null) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 7),
      padding: const EdgeInsets.all(4),
      decoration: adBox,
      clipBehavior: Clip.antiAlias,
      // Google's layout has a grey line around it; our card already has one.
      child: ClipRect(clipper: const _WithoutEdge(), child: ad.widget),
    );
  }
}

class _WithoutEdge extends CustomClipper<Rect> {
  const _WithoutEdge();

  @override
  Rect getClip(Size size) => (Offset.zero & size).deflate(2);

  @override
  bool shouldReclip(_WithoutEdge old) => false;
}

/// Asks before a rewarded ad on the way through the app. It starts by itself
/// after some seconds, unless they say no.
class RewardOfferHost extends StatefulWidget {
  final GoogleAds ads;
  final Widget child;

  const RewardOfferHost({super.key, required this.ads, required this.child});

  @override
  State<RewardOfferHost> createState() => _RewardOfferHostState();
}

class _RewardOfferHostState extends State<RewardOfferHost> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// The phone's back button is a no.
  @override
  Future<bool> didPopRoute() async {
    if (!widget.ads.offering) return false;
    widget.ads.answerOffer(false);
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final ads = widget.ads;
    return ListenableBuilder(
      listenable: ads,
      builder: (context, _) => Stack(
        fit: StackFit.expand,
        children: [
          ExcludeFocus(
            excluding: ads.offering,
            child: ExcludeSemantics(excluding: ads.offering, child: widget.child),
          ),
          if (ads.offering) _Offer(ads: ads),
        ],
      ),
    );
  }
}

class _Offer extends StatefulWidget {
  final GoogleAds ads;
  const _Offer({required this.ads});

  @override
  State<_Offer> createState() => _OfferState();
}

class _OfferState extends State<_Offer> {
  int _seconds = 5;
  late final Timer _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_seconds == 1) return widget.ads.answerOffer(true);
      setState(() => _seconds--);
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return ColoredBox(
      color: const Color(0x8C0B1020),
      child: SafeArea(
        child: Center(
          child: Container(
            constraints: const BoxConstraints(maxWidth: 380),
            margin: const EdgeInsets.all(24),
            child: Material(
              color: AppColors.card,
              borderRadius: BorderRadius.circular(22),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(22, 26, 22, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(s.noAdsFor(widget.ads.reward), style: AppTextStyles.h3, textAlign: TextAlign.center),
                    const SizedBox(height: 8),
                    Text(s.watchOneAd, style: AppTextStyles.body, textAlign: TextAlign.center),
                    const SizedBox(height: 20),
                    AppButton(text: s.watchAd(_seconds), onPressed: () => widget.ads.answerOffer(true)),
                    const SizedBox(height: 10),
                    AppButton(
                      text: s.noThanks,
                      variant: AppButtonVariant.ghost,
                      onPressed: () => widget.ads.answerOffer(false),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
