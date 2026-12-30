import '../../../../core/localization/app_strings.dart';

class TournamentOrganizerModel {
  final String id;
  final String displayName;
  final String username;
  final String? photoUrl;

  TournamentOrganizerModel({
    required this.id,
    required this.displayName,
    required this.username,
    this.photoUrl,
  });

  factory TournamentOrganizerModel.fromJson(Map<String, dynamic> json) {
    return TournamentOrganizerModel(
      id: json['id']?.toString() ?? '',
      displayName: json['display_name']?.toString() ?? '',
      username: json['username']?.toString() ?? '',
      photoUrl: json['photo_url']?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'display_name': displayName,
        'username': username,
        'photo_url': photoUrl,
      };
}

/// Where a tournament stands today; the server derives it from the flying days.
enum TournamentPhase {
  upcoming,
  live,

  /// Under way, but nobody flies today (alternate-days schedule).
  dayBreak,
  completed;

  static TournamentPhase? fromJson(Map<String, dynamic> json) => switch (json['phase']) {
        'upcoming' => upcoming,
        'live' => live,
        'day_break' => dayBreak,
        'completed' => completed,
        // Cached cards from before the server sent a phase.
        _ => json['is_live'] == true ? live : (json['status'] == 'completed' ? completed : null),
      };
}

class TournamentCardModel {
  final String id;
  final String title;
  final String? coverUrl;
  final String scheduleType;
  final int numDays;
  final int pigeonCount;
  final String status;
  final TournamentPhase? phase;
  final int likeCount;
  final int viewCount;
  final int followerCount;
  final String linkSlug;
  final TournamentOrganizerModel? organizer;
  final String createdAt;

  TournamentCardModel({
    required this.id,
    required this.title,
    this.coverUrl,
    required this.scheduleType,
    required this.numDays,
    required this.pigeonCount,
    required this.status,
    this.phase,
    required this.likeCount,
    required this.viewCount,
    required this.followerCount,
    required this.linkSlug,
    this.organizer,
    required this.createdAt,
  });

  factory TournamentCardModel.fromJson(Map<String, dynamic> json) {
    return TournamentCardModel(
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      coverUrl: json['cover_url']?.toString(),
      scheduleType: json['schedule_type']?.toString() ?? 'every_day',
      numDays: (json['num_days'] as num?)?.toInt() ?? 1,
      pigeonCount: (json['pigeon_count'] as num?)?.toInt() ?? 0,
      status: json['status']?.toString() ?? 'active',
      phase: TournamentPhase.fromJson(json),
      likeCount: (json['like_count'] as num?)?.toInt() ?? 0,
      viewCount: (json['view_count'] as num?)?.toInt() ?? 0,
      followerCount: (json['follower_count'] as num?)?.toInt() ?? 0,
      linkSlug: json['link_slug']?.toString() ?? '',
      organizer: json['organizer'] != null
          ? TournamentOrganizerModel.fromJson(json['organizer'] as Map<String, dynamic>)
          : null,
      createdAt: json['created_at']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'cover_url': coverUrl,
        'schedule_type': scheduleType,
        'num_days': numDays,
        'pigeon_count': pigeonCount,
        'status': status,
        'phase': switch (phase) {
          TournamentPhase.dayBreak => 'day_break',
          final p => p?.name,
        },
        'like_count': likeCount,
        'view_count': viewCount,
        'follower_count': followerCount,
        'link_slug': linkSlug,
        'organizer': organizer?.toJson(),
        'created_at': createdAt,
      };

  bool get isLive => phase == TournamentPhase.live;

  String get scheduleDisplay => scheduleType == 'alternate_days'
      ? AppStrings.current.alternateDays
      : AppStrings.current.everyDay;
  String get daysDisplay => AppStrings.current.daysCount(numDays);
}
