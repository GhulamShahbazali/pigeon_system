import 'package:flutter/foundation.dart';

enum GoogleAdKind {
  banner('9214589741'),
  native('2247696110'),
  interstitial('1033173712'),
  rewarded('5224354917'),
  rewardedInterstitial('5354046379'),
  appOpen('9257395921');

  /// Google's sample ad unit of this kind. Looking at real ads while testing
  /// can get the AdMob account closed.
  final String _sample;
  const GoogleAdKind(this._sample);

  String get sampleUnit => 'ca-app-pub-3940256099942544/$_sample';
}

/// Google's ads (AdMob) as set in the panel.
class GoogleAdsInfo {
  final Map<String, dynamic> json;
  final Map<GoogleAdKind, String> _units;

  GoogleAdsInfo.fromJson(this.json) : _units = _readUnits(json);

  /// Sample ads for everyone: whoever tries them out wants to see them.
  bool get test => json['test'] == true;

  /// The ad unit to ask for, or null when this kind is off.
  String? unit(GoogleAdKind kind) => _units[kind];

  /// One after this many posts; 0 is none.
  int get postsGap => unit(GoogleAdKind.native) == null ? 0 : _int('posts_gap', 0);
  bool get tournamentList => unit(GoogleAdKind.native) != null && json['tournament_list'] == true;

  /// An ad over the screen after this many opened screens...
  int get everyScreens => _int('every_screens', 6);

  /// ...and never sooner than this after the last one.
  Duration get between => Duration(minutes: _int('minutes_between', 3));
  Duration get reward => Duration(minutes: _int('reward_minutes', 30));
  Duration get appOpenEvery => Duration(hours: _int('app_open_hours', 4));

  bool bannerOn(String screen) => !(json['banner_off'] as List? ?? const []).contains(screen);

  int _int(String key, int other) => (json[key] as num?)?.toInt() ?? other;

  static Map<GoogleAdKind, String> _readUnits(Map<String, dynamic> json) {
    final sample = kDebugMode || json['test'] == true;
    final units = json['units'] as Map? ?? const {};
    const names = {
      GoogleAdKind.banner: 'banner',
      GoogleAdKind.native: 'native',
      GoogleAdKind.interstitial: 'interstitial',
      GoogleAdKind.rewarded: 'rewarded',
      GoogleAdKind.rewardedInterstitial: 'rewarded_interstitial',
      GoogleAdKind.appOpen: 'app_open',
    };
    return {
      for (final MapEntry(key: kind, value: name) in names.entries)
        if (units[name] case final String id) kind: sample ? kind.sampleUnit : id,
    };
  }
}
