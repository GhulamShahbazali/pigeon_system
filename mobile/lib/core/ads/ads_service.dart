import 'package:flutter/foundation.dart';
import '../local_storage/json_cache_service.dart';
import '../network/api_client.dart';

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

  const AdsInfo({
    this.postsGap = 0,
    this.tournamentList = false,
    this.tournamentPage = false,
    this.fullScreenPerDay = 0,
    this.appOpen = false,
    this.items = const [],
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
      );
}

/// A list with an ad after every [gap] of its own items.
class AdSlots {
  final int length;
  final int gap;

  const AdSlots(this.length, this.gap);

  int get count => gap <= 0 ? length : length + length ~/ gap;

  /// The how-manieth ad sits at [index], or null when it is one of the list's own.
  int? adAt(int index) => gap > 0 && (index + 1) % (gap + 1) == 0 ? index ~/ (gap + 1) : null;

  /// The list's own item at [index].
  int itemAt(int index) => gap <= 0 ? index : index - index ~/ (gap + 1);
}

/// Picks the ads to show and reports how often they were seen and tapped.
class AdsService extends ChangeNotifier {
  static const tournamentGap = 5;
  static const _shownKey = 'full_screen_ads';
  static const _countAgain = Duration(hours: 1);

  final ApiClient _api;
  final JsonCacheService _cache;

  AdsService(this._api, this._cache);

  AdsInfo info = const AdsInfo();

  /// Over the whole screen now, or null.
  Ad? fullScreen;
  bool _started = false;
  int _nextFullScreen = 0;
  final Map<String, DateTime> _seen = {};

  int get postsGap => info.postsGap;
  int get listGap => info.tournamentList ? tournamentGap : 0;

  /// [next] is null for someone who is not signed in: they see no ads.
  void update(AdsInfo? next) {
    info = next ?? const AdsInfo();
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

  void _showFullScreen() => fullScreen = pick(_nextFullScreen++);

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
}
