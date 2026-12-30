import 'dart:async';
import 'package:flutter/foundation.dart';
import '../local_storage/json_cache_service.dart';
import '../network/api_client.dart';
import 'google_ads_info.dart';

/// One of the SuperAdmin's own ads.
class Ad {
  final String id;
  final String title;
  final String? body;
  final String? imageUrl;
  final String? linkUrl;
  final String? buttonText;

  const Ad({required this.id, required this.title, this.body, this.imageUrl, this.linkUrl, this.buttonText});

  factory Ad.fromJson(Map<String, dynamic> json) => Ad(
        id: json['id'] as String,
        title: json['title'] as String? ?? '',
        body: json['body'] as String?,
        imageUrl: json['image_url'] as String?,
        linkUrl: json['link_url'] as String?,
        buttonText: json['button_text'] as String?,
      );
}

/// Where ads show, as set in the panel. Everything is off when no ad is running.
class AdsInfo {
  /// One ad after this many posts; 0 is none.
  final int postsGap;
  final bool tournamentList;
  final bool tournamentPage;
  final int fullScreenPerDay;
  final bool appOpen;
  final List<Ad> items;

  /// Google's ads; null when they are off.
  final GoogleAdsInfo? google;

  const AdsInfo({
    this.postsGap = 0,
    this.tournamentList = false,
    this.tournamentPage = false,
    this.fullScreenPerDay = 0,
    this.appOpen = false,
    this.items = const [],
    this.google,
  });

  factory AdsInfo.fromJson(Map<String, dynamic> json) => AdsInfo(
        postsGap: (json['posts_gap'] as num?)?.toInt() ?? 0,
        tournamentList: json['tournament_list'] == true,
        tournamentPage: json['tournament_page'] == true,
        fullScreenPerDay: (json['full_screen_per_day'] as num?)?.toInt() ?? 0,
        appOpen: json['app_open'] == true,
        items: [
          for (final a in json['items'] as List? ?? const []) Ad.fromJson((a as Map).cast<String, dynamic>()),
        ],
        google: json['google'] is Map ? GoogleAdsInfo.fromJson((json['google'] as Map).cast<String, dynamic>()) : null,
      );
}

/// A list with an ad after every [gap] of its own items.
class AdSlots {
  final int length;
  final int gap;

  /// One after every [every] items. A shorter list has one at its end, a very
  /// short one has none.
  const AdSlots(this.length, int every) : gap = every > length && length >= _short ? length : every;

  static const _short = 3;

  int get count => gap <= 0 ? length : length + length ~/ gap;

  /// The how-manieth ad sits at [index], or null when it is one of the list's own.
  int? adAt(int index) => gap > 0 && (index + 1) % (gap + 1) == 0 ? index ~/ (gap + 1) : null;

  /// The list's own item at [index].
  int itemAt(int index) => gap <= 0 ? index : index - index ~/ (gap + 1);
}

/// Picks the own ads to show and reports how often they were seen and tapped.
class AdsService extends ChangeNotifier {
  static const tournamentGap = 5;
  static const _shownKey = 'full_screen_ads';
  static const _googleKey = 'google_ads';
  static const _adFreeKey = 'ad_free';
  static const _openingKey = 'google_opening_ad';
  static const _countAgain = Duration(hours: 1);

  final ApiClient _api;
  final JsonCacheService _cache;

  AdsService(this._api, this._cache);

  AdsInfo _info = const AdsInfo();
  DateTime? _adFreeUntil;
  Timer? _adFreeEnd;

  /// Nothing at all during the time without ads someone earned.
  AdsInfo get info => adFreeUntil == null ? _info : const AdsInfo();

  /// When Google's opening ad showed last, also before a restart.
  DateTime? get lastOpening => _lastOpening;
  DateTime? _lastOpening;
  set lastOpening(DateTime? time) {
    _lastOpening = time;
    _cache.writeList(_openingKey, [if (time != null) time.toIso8601String()]);
  }

  DateTime? get adFreeUntil => (_adFreeUntil?.isAfter(DateTime.now()) ?? false) ? _adFreeUntil : null;

  /// Over the whole screen now, or null.
  Ad? fullScreen;
  DateTime? lastFullScreen;
  bool _started = false;
  int _nextFullScreen = 0;
  final Map<String, DateTime> _seen = {};

  /// In a list Google's ads fill the places while no own ad is running.
  int get postsGap => info.items.isNotEmpty ? info.postsGap : info.google?.postsGap ?? 0;
  int get listGap => (info.items.isNotEmpty ? info.tournamentList : info.google?.tournamentList ?? false) ? tournamentGap : 0;

  /// What was known last time, so that an ad can be ready while the app opens.
  Future<void> restore() async {
    final google = await _cache.readList(_googleKey);
    final free = await _cache.readList(_adFreeKey);
    final opening = await _cache.readList(_openingKey);
    if (opening?.firstOrNull case final String time) _lastOpening = DateTime.tryParse(time);
    if (free?.firstOrNull case final String until) _setAdFree(DateTime.tryParse(until));
    if (_started || google?.firstOrNull is! Map) return;
    _info = AdsInfo(google: GoogleAdsInfo.fromJson((google!.first as Map).cast<String, dynamic>()));
    notifyListeners();
  }

  void giveAdFree(Duration time) {
    final until = DateTime.now().add(time);
    _cache.writeList(_adFreeKey, [until.toIso8601String()]);
    _setAdFree(until);
    notifyListeners();
  }

  void _setAdFree(DateTime? until) {
    _adFreeEnd?.cancel();
    _adFreeUntil = until;
    if (adFreeUntil != null) _adFreeEnd = Timer(until!.difference(DateTime.now()), notifyListeners);
  }

  /// [next] is null for someone who is not signed in: they see no ads.
  void update(AdsInfo? next) {
    _info = next ?? const AdsInfo();
    if (next == null) {
      _setAdFree(null);
    } else {
      _cache.writeList(_googleKey, [if (next.google case final google?) google.json]);
    }
    if (info.items.isEmpty) fullScreen = null;
    if (next != null && !_started) {
      _started = true;
      if (info.appOpen) _showFullScreen();
    }
    notifyListeners();
  }

  Ad? pick(int turn) => info.items.isEmpty ? null : info.items[turn % info.items.length];

  /// A good moment for a full screen ad, if today's are not used up.
  Future<void> leftTournament() async {
    final perDay = info.fullScreenPerDay;
    if (perDay <= 0 || fullScreen != null) return;
    final now = DateTime.now();
    final today = '${now.year}-${now.month}-${now.day}';
    final saved = await _cache.readList(_shownKey);
    final shown = saved != null && saved.length == 2 && saved[0] == today ? saved[1] as int : 0;
    if (shown >= perDay || fullScreen != null || info.items.isEmpty) return;
    await _cache.writeList(_shownKey, [today, shown + 1]);
    _showFullScreen();
    notifyListeners();
  }

  void _showFullScreen() {
    fullScreen = pick(_nextFullScreen++);
    lastFullScreen = DateTime.now();
  }

  void closeFullScreen() {
    fullScreen = null;
    notifyListeners();
  }

  /// Not received: that look is simply not counted.
  void seen(Ad ad) {
    final last = _seen[ad.id];
    if (last != null && DateTime.now().difference(last) < _countAgain) return;
    _seen[ad.id] = DateTime.now();
    _api.post<dynamic>('/ads/${ad.id}/view');
  }

  void tapped(Ad ad) => _api.post<dynamic>('/ads/${ad.id}/click');

  @override
  void dispose() {
    _adFreeEnd?.cancel();
    super.dispose();
  }
}
