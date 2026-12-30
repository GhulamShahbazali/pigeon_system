import 'package:flutter/material.dart';
import '../../config/env/app_env.dart';
import '../localization/app_strings.dart';
import '../logging/app_logger.dart';
import '../theme/app_colors.dart';
import '../theme/app_shadows.dart';
import '../theme/app_text_styles.dart';
import '../utils/contact_launcher.dart';
import '../widgets/app_button.dart';
import 'ads_service.dart';

/// Tells the server once that the ad was on screen, and opens its link.
class _AdFrame extends StatefulWidget {
  final AdsService ads;
  final Ad ad;
  final Widget Function(BuildContext context, VoidCallback? open) builder;

  const _AdFrame({required this.ads, required this.ad, required this.builder});

  @override
  State<_AdFrame> createState() => _AdFrameState();
}

class _AdFrameState extends State<_AdFrame> {
  @override
  void initState() {
    super.initState();
    widget.ads.seen(widget.ad);
  }

  @override
  void didUpdateWidget(_AdFrame old) {
    super.didUpdateWidget(old);
    if (old.ad.id != widget.ad.id) widget.ads.seen(widget.ad);
  }

  @override
  Widget build(BuildContext context) {
    final link = widget.ad.linkUrl;
    return widget.builder(
      context,
      link == null
          ? null
          : () {
              widget.ads.tapped(widget.ad);
              openLink(link);
            },
    );
  }
}

class _AdLabel extends StatelessWidget {
  const _AdLabel();

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(color: AppColors.brand50, borderRadius: BorderRadius.circular(6)),
        child: Text(
          AppStrings.of(context).adLabel,
          style: AppTextStyles.caption.copyWith(color: AppColors.brand, fontWeight: FontWeight.w700),
        ),
      );
}

/// The ad's photo; nothing at all when it cannot be loaded.
class _AdPhoto extends StatelessWidget {
  final String url;
  final double? width;
  final double? height;

  const _AdPhoto(this.url, {this.width, this.height});

  @override
  Widget build(BuildContext context) => Image.network(
        url,
        width: width,
        height: height,
        fit: BoxFit.cover,
        errorBuilder: (_, e, __) {
          AppLogger.image(url, e);
          return const SizedBox.shrink();
        },
      );
}

BoxDecoration get adBox => BoxDecoration(
      color: AppColors.card,
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: AppColors.line),
      boxShadow: AppShadows.sm,
    );

/// The size of a post, for the feed.
class AdCard extends StatelessWidget {
  final AdsService ads;
  final Ad ad;

  const AdCard({super.key, required this.ads, required this.ad});

  @override
  Widget build(BuildContext context) {
    final url = AppEnv.resolveMediaUrl(ad.imageUrl);
    return _AdFrame(
      ads: ads,
      ad: ad,
      builder: (context, open) => Container(
        margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 7),
        decoration: adBox,
        clipBehavior: Clip.antiAlias,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: open,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (url != null) _AdPhoto(url, height: 170),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(child: Text(ad.title, style: AppTextStyles.bodyBold)),
                          const SizedBox(width: 10),
                          const _AdLabel(),
                        ],
                      ),
                      if (ad.body != null) ...[
                        const SizedBox(height: 4),
                        Text(ad.body!, style: AppTextStyles.body),
                      ],
                      if (open != null) ...[
                        const SizedBox(height: 10),
                        Text(
                          ad.buttonText ?? AppStrings.of(context).seeMore,
                          style: AppTextStyles.bodyBold.copyWith(color: AppColors.brand),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// One line high, for lists and the bottom of a page.
class AdBanner extends StatelessWidget {
  final AdsService ads;
  final Ad ad;
  final EdgeInsetsGeometry margin;

  const AdBanner({
    super.key,
    required this.ads,
    required this.ad,
    this.margin = const EdgeInsets.symmetric(horizontal: 20, vertical: 7),
  });

  @override
  Widget build(BuildContext context) {
    final url = AppEnv.resolveMediaUrl(ad.imageUrl);
    return _AdFrame(
      ads: ads,
      ad: ad,
      builder: (context, open) => Container(
        margin: margin,
        decoration: adBox,
        clipBehavior: Clip.antiAlias,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: open,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  if (url != null) ...[
                    ClipRRect(borderRadius: BorderRadius.circular(12), child: _AdPhoto(url, width: 56, height: 56)),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(ad.title, style: AppTextStyles.bodyBold, maxLines: 1, overflow: TextOverflow.ellipsis),
                        if (ad.body != null)
                          Text(ad.body!, style: AppTextStyles.caption, maxLines: 2, overflow: TextOverflow.ellipsis),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  const _AdLabel(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Puts a full screen ad over the app. The close button is there from the start.
class FullScreenAdHost extends StatefulWidget {
  final AdsService ads;
  final Widget child;

  const FullScreenAdHost({super.key, required this.ads, required this.child});

  @override
  State<FullScreenAdHost> createState() => _FullScreenAdHostState();
}

class _FullScreenAdHostState extends State<FullScreenAdHost> with WidgetsBindingObserver {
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

  /// The phone's back button closes the ad, not the page under it.
  @override
  Future<bool> didPopRoute() async {
    if (widget.ads.fullScreen == null) return false;
    widget.ads.closeFullScreen();
    return true;
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.ads,
      builder: (context, _) {
        final ad = widget.ads.fullScreen;
        return Stack(
          fit: StackFit.expand,
          children: [
            ExcludeFocus(
              excluding: ad != null,
              child: ExcludeSemantics(excluding: ad != null, child: widget.child),
            ),
            if (ad != null) _FullScreenAd(ads: widget.ads, ad: ad),
          ],
        );
      },
    );
  }
}

class _FullScreenAd extends StatelessWidget {
  final AdsService ads;
  final Ad ad;

  const _FullScreenAd({required this.ads, required this.ad});

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final url = AppEnv.resolveMediaUrl(ad.imageUrl);
    return _AdFrame(
      ads: ads,
      ad: ad,
      builder: (context, open) => Material(
        color: AppColors.card,
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 8, 8),
                child: Row(
                  children: [
                    const _AdLabel(),
                    const Spacer(),
                    // No tooltip: this sits above the app's overlay.
                    Semantics(
                      label: s.close,
                      button: true,
                      child:
                          IconButton(onPressed: ads.closeFullScreen, icon: const Icon(Icons.close_rounded, size: 28)),
                    ),
                  ],
                ),
              ),
              Expanded(
                  child: url == null
                      ? const SizedBox.shrink()
                      : _AdPhoto(url, width: double.infinity, height: double.infinity)),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 22, 24, 20),
                child: Column(
                  children: [
                    Text(ad.title, style: AppTextStyles.h3, textAlign: TextAlign.center),
                    if (ad.body != null) ...[
                      const SizedBox(height: 8),
                      Text(ad.body!, style: AppTextStyles.body, textAlign: TextAlign.center),
                    ],
                    if (open != null) ...[
                      const SizedBox(height: 18),
                      AppButton(
                        text: ad.buttonText ?? s.seeMore,
                        onPressed: () {
                          open();
                          ads.closeFullScreen();
                        },
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
