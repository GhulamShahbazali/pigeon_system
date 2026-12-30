import 'dart:async';
import 'package:flutter/widgets.dart';
import '../logging/app_logger.dart';
import 'ads_service.dart';
import 'google_ad_network.dart';
import 'google_ads_info.dart';

/// Decides when Google's ads show; what is allowed comes from the panel.
///
/// Google's rules kept here: nothing over the screen in the middle of a task, a
/// pause between two such ads, an opening ad only before the app can be used,
/// and a reward only after the person could say no.
class GoogleAds extends ChangeNotifier with WidgetsBindingObserver {
  static const _loadAgain = Duration(minutes: 1);
  static const _openingWait = Duration(seconds: 5);
  static const _wasAway = Duration(seconds: 30);

  /// Someone is typing, choosing a photo or timing a landing there.
  static const _busyScreens = {
    '/messages/chat/:name', '/tournaments/create', '/posts/create', '/posts/edit', '/records/create',
    '/settings/edit-profile', '/tournaments/participants/add', '/messages/video', //
  };

  final AdsService own;
  final GoogleAdNetwork network;

  /// Something more important is over the app, such as a warning.
  final bool Function() covered;
  final DateTime Function() _now;

  GoogleAds(this.own, this.network, {required this.covered, DateTime Function() now = DateTime.now}) : _now = now {
    own.addListener(_follow);
    WidgetsBinding.instance.addObserver(this);
  }

  Future<bool>? _start;
  bool _ready = false;

  /// The library is running and the person may see ads.
  bool get ready => _ready;

  /// The person has to be asked before a rewarded ad on the way.
  bool offering = false;

  final Map<GoogleAdKind, ({ReadyAd ad, String unit, DateTime at})> _loaded = {};
  final Map<GoogleAdKind, Future<void>> _loading = {};
  final Map<GoogleAdKind, DateTime> _failed = {};

  /// The screen on top now, by its path.
  String? screen;
  int _opened = 0;
  bool _rewardNext = false;
  bool _showing = false;

  /// The splash waits for the opening ad: the others load after it.
  bool _openingNow = false;
  DateTime? _last;
  DateTime? _left;

  GoogleAdsInfo? get _info => own.info.google;
  String? _unit(GoogleAdKind kind) => _info?.unit(kind);

  /// The unit for the bottom of [screen], or null for no banner.
  String? bannerFor(String screen) =>
      _ready && (_info?.bannerOn(screen) ?? false) ? _unit(GoogleAdKind.banner) : null;
  String? get nativeUnit => _ready ? _unit(GoogleAdKind.native) : null;
  bool get canEarnAdFree => _ready && _unit(GoogleAdKind.rewarded) != null;
  Duration get reward => _info?.reward ?? Duration.zero;

  void _follow() {
    if (_info != null) {
      _start ??= _begin();
      _loadAll();
    }
    notifyListeners();
  }

  Future<bool> _begin() async {
    try {
      _ready = await network.start();
    } catch (e, stack) {
      AppLogger.error('ADS', 'Google ads did not start', e, stack);
    }
    // After whoever waits for this got the answer.
    scheduleMicrotask(_follow);
    return _ready;
  }

  void _loadAll() {
    _load(GoogleAdKind.appOpen);
    if (_openingNow) return;
    _load(GoogleAdKind.interstitial);
    _load(GoogleAdKind.rewardedInterstitial);
  }

  /// Has the ad ready before it is needed.
  Future<void> _load(GoogleAdKind kind) async {
    if (!_ready) return;
    await (_loading[kind] ??= _fetch(kind).whenComplete(() {
      _loading.remove(kind); // not returned: it would wait for itself
    }));
  }

  Future<void> _fetch(GoogleAdKind kind) async {
    final unit = _unit(kind);
    if (unit == null || _ad(kind) != null) return;
    final failed = _failed[kind];
    if (failed != null && _now().difference(failed) < _loadAgain) return;
    final ad = await network.load(kind, unit).catchError((Object e, StackTrace stack) {
      AppLogger.error('ADS', '${kind.name} not loaded', e, stack);
      return null;
    });
    if (ad == null) {
      _failed[kind] = _now();
    } else {
      _loaded[kind] = (ad: ad, unit: unit, at: _now());
      AppLogger.info('ADS', '${kind.name} ready');
    }
  }

  /// The loaded ad, unless it is too old or the panel changed since.
  ReadyAd? _ad(GoogleAdKind kind) {
    final loaded = _loaded[kind];
    final unit = _unit(kind);
    if (loaded == null || unit == null) return null;
    final lasts = kind == GoogleAdKind.appOpen ? const Duration(hours: 4) : const Duration(minutes: 55);
    if (loaded.unit == unit && _now().difference(loaded.at) < lasts) return loaded.ad;
    _loaded.remove(kind)!.ad.dispose();
    return null;
  }

  Future<bool> _show(GoogleAdKind kind) async {
    final ad = _ad(kind);
    if (ad == null) return false;
    _loaded.remove(kind);
    AppLogger.info('ADS', '${kind.name} shown');
    final promised = reward;
    _showing = true;
    final earned = await ad.show();
    _showing = false;
    _last = _now();
    if (earned) own.giveAdFree(promised);
    unawaited(_load(kind));
    return earned;
  }

  bool get _free => !_showing && !offering && !covered() && own.fullScreen == null;

  bool _longAgo(DateTime? time, Duration pause) => time == null || _now().difference(time) >= pause;

  bool _pauseOver(Duration pause) => _longAgo(_last, pause) && _longAgo(own.lastFullScreen, pause);

  // ---- moving through the app ----

  void screenOpened() {
    _opened++;
    if (_info != null) _loadAll();
  }

  /// Back from [name] to [screen]: a natural pause.
  void screenLeft(String? name) {
    final info = _info;
    if (info == null || _opened < info.everyScreens || !_free || !_pauseOver(info.between)) return;
    if (_busyScreens.contains(screen)) return;
    // An own ad has its turn there.
    if (name == '/tournaments/detail/:id' && own.info.fullScreenPerDay > 0) return;

    final plain = _ad(GoogleAdKind.interstitial) != null;
    final withReward = _ad(GoogleAdKind.rewardedInterstitial) != null;
    if (!plain && !withReward) return;
    _opened = 0;
    if (withReward && (_rewardNext || !plain)) {
      _rewardNext = false;
      offering = true;
      notifyListeners();
    } else {
      _rewardNext = true;
      unawaited(_show(GoogleAdKind.interstitial));
    }
  }

  /// The answer to [offering]. A no counts as a pause too.
  void answerOffer(bool yes) {
    if (!offering) return;
    offering = false;
    _last = _now();
    notifyListeners();
    if (yes) unawaited(_show(GoogleAdKind.rewardedInterstitial));
  }

  /// They asked for it in the settings. Null when there is no ad to show now.
  Future<bool?> earnAdFree() async {
    _failed.remove(GoogleAdKind.rewarded);
    await _load(GoogleAdKind.rewarded);
    if (_ad(GoogleAdKind.rewarded) == null || !_free) return null;
    return _show(GoogleAdKind.rewarded);
  }

  // ---- opening the app ----

  bool get _openingDue {
    final info = _info;
    return info != null &&
        info.unit(GoogleAdKind.appOpen) != null &&
        (info.test || _longAgo(own.lastOpening, info.appOpenEvery)) &&
        _pauseOver(info.between) &&
        _free;
  }

  /// While the splash still shows. Never keeps anyone waiting long for an ad.
  Future<void> opening() async {
    if (!_openingDue) return;
    _openingNow = true;
    var tooLate = false;
    await Future.any([
      Future(() async {
        if (!await _start!) return;
        await _load(GoogleAdKind.appOpen);
      }),
      Future<void>.delayed(_openingWait, () => tooLate = true),
    ]);
    _openingNow = false;
    _loadAll();
    if (!tooLate) await _showOpening();
  }

  Future<void> _showOpening() async {
    if (!_openingDue || _ad(GoogleAdKind.appOpen) == null) return;
    own.lastOpening = _now();
    await _show(GoogleAdKind.appOpen);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused && !_showing) {
      _left = _now();
    } else if (state == AppLifecycleState.resumed) {
      final left = _left;
      _left = null;
      if (left == null || !_longAgo(left, _wasAway) || _busyScreens.contains(screen)) return;
      unawaited(_showOpening());
    }
  }

  @override
  void dispose() {
    own.removeListener(_follow);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}

/// Tells [GoogleAds] which screens are opened and left; dialogs do not count.
class GoogleAdsObserver extends NavigatorObserver {
  final GoogleAds Function() _ads;
  final List<Route<dynamic>> _pages = [];
  GoogleAdsObserver(this._ads);

  void _changed() => _ads().screen = _pages.lastOrNull?.settings.name;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is! PageRoute) return;
    _pages.add(route);
    _changed();
    _ads().screenOpened();
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (!_pages.remove(route)) return;
    _changed();
    _ads().screenLeft(route.settings.name);
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (_pages.remove(route)) _changed();
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    _pages.remove(oldRoute);
    if (newRoute is PageRoute) _pages.add(newRoute);
    _changed();
  }
}
