import '../record_exporter.dart';
import 'tournament_card_model.dart';

class TournamentDayModel {
  final String id;
  final int dayNumber;
  final String date;

  TournamentDayModel({
    required this.id,
    required this.dayNumber,
    required this.date,
  });

  factory TournamentDayModel.fromJson(Map<String, dynamic> json) {
    return TournamentDayModel(
      id: json['id']?.toString() ?? '',
      dayNumber: (json['day_number'] as num?)?.toInt() ?? 1,
      date: json['date']?.toString() ?? '',
    );
  }

  bool get isToday => date == _today();
  bool get isFuture => date.compareTo(_today()) > 0;

  static String _today() => DateTime.now().toIso8601String().substring(0, 10);
}

/// One line of a results table. [rank] is null until a pigeon has landed.
typedef StandingRow = ({ParticipantRowModel participant, int? rank, int totalSeconds, int returnedCount});

class ParticipantRowModel {
  final String id;
  final String name;
  final String? photoUrl;

  /// 1 for the first who joined; [position] is the ranking. Null when the
  /// server is too old to send it.
  final int? loftNumber;
  final int? position;
  final int? overallAvgSeconds;
  final int overallReturnedCount;
  final String? contactNo;
  final String? phone;

  /// Result per day id, holding only the days with a landing. Null when the
  /// server is too old to send it.
  final Map<String, ({int totalSeconds, int returnedCount})>? days;

  ParticipantRowModel({
    required this.id,
    required this.name,
    this.photoUrl,
    this.loftNumber,
    this.position,
    this.overallAvgSeconds,
    required this.overallReturnedCount,
    this.contactNo,
    this.phone,
    this.days,
  });

  factory ParticipantRowModel.fromJson(Map<String, dynamic> json) {
    return ParticipantRowModel(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      photoUrl: json['photo_url']?.toString(),
      loftNumber: (json['loft_number'] as num?)?.toInt(),
      position: (json['position'] as num?)?.toInt(),
      overallAvgSeconds: (json['overall_avg_seconds'] as num?)?.toInt(),
      overallReturnedCount: (json['overall_returned_count'] as num?)?.toInt() ?? 0,
      contactNo: json['contact_no']?.toString(),
      phone: json['phone']?.toString(),
      days: json['days'] is! List
          ? null
          : {
              for (final d in json['days'] as List)
                d['day_id'].toString(): (
                  totalSeconds: (d['total_seconds'] as num).toInt(),
                  returnedCount: (d['returned_count'] as num).toInt(),
                ),
            },
    );
  }

  String get formattedAverage => formatHours(overallAvgSeconds);
}

String formatHours(int? seconds) {
  final total = seconds ?? 0;
  return '${total ~/ 3600}h ${(total % 3600 ~/ 60).toString().padLeft(2, '0')}m';
}

/// The first who joined first.
List<ParticipantRowModel> byLoftNumber(List<ParticipantRowModel> participants) =>
    [...participants]..sort((a, b) => (a.loftNumber ?? 0).compareTo(b.loftNumber ?? 0));

/// Results of one day, or of the whole tournament when [dayId] is null: most
/// flight time first, then those with nothing landed yet.
List<StandingRow> rankStandings(List<ParticipantRowModel> participants, {String? dayId}) {
  final results = [
    for (final p in participants)
      if (dayId == null || p.days == null)
        (p: p, total: p.overallAvgSeconds ?? 0, landed: p.overallReturnedCount)
      else
        (p: p, total: p.days![dayId]?.totalSeconds ?? 0, landed: p.days![dayId]?.returnedCount ?? 0),
  ];
  final landed = results.where((r) => r.landed > 0).toList()..sort((a, b) => b.total.compareTo(a.total));
  final waiting = results.where((r) => r.landed == 0);
  return [
    for (final (i, r) in landed.indexed)
      (participant: r.p, rank: i + 1, totalSeconds: r.total, returnedCount: r.landed),
    for (final r in waiting) (participant: r.p, rank: null, totalSeconds: 0, returnedCount: 0),
  ];
}

class TournamentDetailModel {
  final String id;
  final String title;
  final String? rules;
  final String? description;
  final String? coverUrl;
  final String scheduleType;
  final int numDays;
  final int pigeonCount;
  final String status;
  final String? flyTime; // HH:MM
  final String? endTime; // HH:MM
  final String? startDate; // YYYY-MM-DD
  final String? organizerContact;
  final int? overallAvgSeconds;
  final int likeCount;
  final int viewCount;
  final int followerCount;
  final bool isFollowing;
  final bool isLiked;
  final bool isOrganizer;
  final String linkSlug;
  final TournamentOrganizerModel? organizer;
  final List<TournamentDayModel> days;

  TournamentDetailModel({
    required this.id,
    required this.title,
    this.rules,
    this.description,
    this.coverUrl,
    required this.scheduleType,
    required this.numDays,
    required this.pigeonCount,
    required this.status,
    this.flyTime,
    this.endTime,
    this.startDate,
    this.organizerContact,
    this.overallAvgSeconds,
    required this.likeCount,
    required this.viewCount,
    required this.followerCount,
    this.isFollowing = false,
    this.isLiked = false,
    this.isOrganizer = false,
    required this.linkSlug,
    this.organizer,
    required this.days,
  });

  factory TournamentDetailModel.fromJson(Map<String, dynamic> json) {
    return TournamentDetailModel(
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      rules: json['rules']?.toString(),
      description: json['description']?.toString(),
      coverUrl: json['cover_url']?.toString(),
      scheduleType: json['schedule_type']?.toString() ?? 'every_day',
      numDays: (json['num_days'] as num?)?.toInt() ?? 1,
      pigeonCount: (json['pigeon_count'] as num?)?.toInt() ?? 0,
      status: json['status']?.toString() ?? 'active',
      flyTime: json['fly_time']?.toString(),
      endTime: json['end_time']?.toString(),
      startDate: json['start_date']?.toString(),
      organizerContact: json['organizer_contact']?.toString(),
      overallAvgSeconds: (json['overall_avg_seconds'] as num?)?.toInt(),
      likeCount: (json['like_count'] as num?)?.toInt() ?? 0,
      viewCount: (json['view_count'] as num?)?.toInt() ?? 0,
      followerCount: (json['follower_count'] as num?)?.toInt() ?? 0,
      isFollowing: json['is_following'] == true,
      isLiked: json['is_liked'] == true,
      isOrganizer: json['is_organizer'] == true,
      linkSlug: json['link_slug']?.toString() ?? '',
      organizer: json['organizer'] != null
          ? TournamentOrganizerModel.fromJson(json['organizer'] as Map<String, dynamic>)
          : null,
      days: (json['days'] as List?)
              ?.map((e) => TournamentDayModel.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
    );
  }

  StandingsExportData exportStandings(List<ParticipantRowModel> standings) => StandingsExportData(
        tournamentTitle: title,
        organizerName: organizer?.displayName ?? '',
        rows: [
          for (final p in standings)
            (name: p.name, loftNumber: p.loftNumber, returnedCount: p.overallReturnedCount, totalSeconds: p.overallAvgSeconds),
        ],
      );

  String get formattedOverallAverage => formatHours(overallAvgSeconds);
}
