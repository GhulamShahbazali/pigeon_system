import '../../../../core/result/result.dart';
import '../models/tournament_detail_model.dart';
import '../tournaments_repository.dart';

typedef ReportFlight = ({String pigeon, DateTime landedAt, int seconds});

typedef ReportDay = ({int number, String date});

class ReportLoft {
  /// Null until a pigeon has landed.
  final int? rank;
  final int? loftNumber;
  final String name;
  final int landed;
  final int totalSeconds;

  /// Flight time by day number, holding only the days with a landing.
  final Map<int, int> daySeconds;

  /// Every landing by day number, earliest first.
  final Map<int, List<ReportFlight>> flights;

  const ReportLoft({
    required this.rank,
    required this.loftNumber,
    required this.name,
    required this.landed,
    required this.totalSeconds,
    required this.daySeconds,
    this.flights = const {},
  });
}

/// Everything a shared result holds: a whole tournament, or one participant of
/// it when [single].
class TournamentReport {
  final String title;
  final String organizer;
  final bool completed;
  final int pigeonCount;
  final String? flyTime; // HH:MM
  final String? endTime; // HH:MM
  final List<ReportDay> days;

  /// Best first, then those with nothing landed.
  final List<ReportLoft> lofts;
  final bool single;
  final DateTime createdAt;

  const TournamentReport({
    required this.title,
    required this.organizer,
    required this.completed,
    required this.pigeonCount,
    this.flyTime,
    this.endTime,
    required this.days,
    required this.lofts,
    this.single = false,
    required this.createdAt,
  });

  int get landed => lofts.fold(0, (sum, l) => sum + l.landed);
  ReportLoft? get leader => lofts.isEmpty || lofts.first.rank == null ? null : lofts.first;
  String get dates => days.isEmpty
      ? ''
      : days.length == 1
          ? reportDate(days.first.date)
          : '${reportDate(days.first.date)} to ${reportDate(days.last.date)}';
  bool isFuture(ReportDay day) => day.date.compareTo(_isoDate(createdAt)) > 0;

  /// Best flight time of [day] among all lofts, 0 with nothing landed.
  int bestOf(ReportDay day) =>
      lofts.fold(0, (best, l) => (l.daySeconds[day.number] ?? 0) > best ? l.daySeconds[day.number]! : best);
  bool isBest(ReportLoft loft, ReportDay day) {
    final seconds = loft.daySeconds[day.number];
    return seconds != null && seconds == bestOf(day);
  }

  /// What the tournament was, as label and value.
  List<(String, String)> get facts => [
        if (dates.isNotEmpty) ('Dates', dates),
        ('Race days', '${days.length}'),
        if (flyTime case final time?) ('Release time', reportTime(time)),
        if (endTime case final time?) ('Closing time', reportTime(time)),
        ('Pigeons per loft', '$pigeonCount'),
        if (!single) ('Participants', '${lofts.length}'),
        if (!single) ('Pigeons landed', '$landed'),
        ('Status', completed ? 'Completed' : 'In progress'),
        ('Report made', reportDate(createdAt.toIso8601String())),
      ];
}

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

String _isoDate(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// "2026-10-15" as "15 Oct 2026", or "15 Oct" when [short].
String reportDate(String iso, {bool short = false}) {
  final d = DateTime.tryParse(iso);
  if (d == null) return iso;
  return '${d.day} ${_months[d.month - 1]}${short ? '' : ' ${d.year}'}';
}

/// "7h 30m", with the seconds only when there are any. "-" for nothing.
String reportDuration(int? seconds) {
  final v = seconds ?? 0;
  if (v <= 0) return '-';
  final s = v % 60;
  return '${v ~/ 3600}h ${(v % 3600 ~/ 60).toString().padLeft(2, '0')}m${s == 0 ? '' : ' ${s.toString().padLeft(2, '0')}s'}';
}

String _clock(int hour, int minute) =>
    '${hour % 12 == 0 ? 12 : hour % 12}:${minute.toString().padLeft(2, '0')} ${hour < 12 ? 'AM' : 'PM'}';

/// "05:00" as "5:00 AM".
String reportTime(String hhmm) {
  final parts = hhmm.split(':').map(int.tryParse).toList();
  return parts.length < 2 || parts[0] == null || parts[1] == null ? hhmm : _clock(parts[0]!, parts[1]!);
}

/// The landing time on this phone's clock, with the date when the pigeon came
/// home after the race [day].
String reportLanding(DateTime landedAt, ReportDay day) {
  final t = landedAt.toLocal();
  final iso = _isoDate(t);
  return '${_clock(t.hour, t.minute)}${iso == day.date ? '' : ', ${reportDate(iso, short: true)}'}';
}

/// Loads what a shared result needs. With [participantId] the report is about
/// that participant only. Throws when anything is missing: half a result is a
/// wrong result.
Future<TournamentReport> loadTournamentReport(
  TournamentsRepository repository,
  String tournamentId, {
  String? participantId,
  Duration retryAfter = const Duration(seconds: 20),
}) async {
  final (detail, standings) = await (
    _need(() => repository.getTournamentDetail(tournamentId), retryAfter),
    _need(() => repository.getStandings(tournamentId), retryAfter),
  ).wait;
  final rows = [
    for (final r in rankStandings(standings))
      if (participantId == null || r.participant.id == participantId) r,
  ];
  if (participantId != null && rows.isEmpty) throw StateError('the participant is gone');

  // A few at a time: the server limits how many requests one phone may send.
  final landings = <String, Map<int, List<ReportFlight>>>{};
  final waiting = [for (final r in rows) if (r.returnedCount > 0) r.participant.id];
  Future<void> worker() async {
    while (waiting.isNotEmpty) {
      final id = waiting.removeAt(0);
      landings[id] = _flights(await _need(() => repository.getParticipantDetail(tournamentId, id), retryAfter));
    }
  }

  await Future.wait([for (var i = 0; i < 5; i++) worker()], eagerError: true);

  return TournamentReport(
    title: detail.title,
    organizer: detail.organizer?.displayName ?? '',
    completed: detail.status == 'completed',
    pigeonCount: detail.pigeonCount,
    flyTime: detail.flyTime,
    endTime: detail.endTime,
    days: [for (final d in detail.days) (number: d.dayNumber, date: d.date)],
    single: participantId != null,
    createdAt: DateTime.now(),
    lofts: [
      for (final r in rows)
        ReportLoft(
          rank: r.rank,
          loftNumber: r.participant.loftNumber,
          name: r.participant.name,
          landed: r.returnedCount,
          totalSeconds: r.totalSeconds,
          daySeconds: {
            for (final d in detail.days)
              if (r.participant.days?[d.id] case final result?) d.dayNumber: result.totalSeconds,
          },
          flights: landings[r.participant.id] ?? const {},
        ),
    ],
  );
}

Map<int, List<ReportFlight>> _flights(Map<String, dynamic> detail) => {
      for (final day in detail['days'] as List)
        if ((day['flights'] as List).isNotEmpty)
          (day['day_number'] as num).toInt(): [
            for (final f in day['flights'] as List)
              (
                pigeon: f['pigeon_name']?.toString() ?? '',
                landedAt: DateTime.parse(f['landing_time'] as String),
                seconds: (f['duration_seconds'] as num?)?.toInt() ?? 0,
              ),
          ]..sort((a, b) => a.landedAt.compareTo(b.landedAt)),
    };

Future<T> _need<T>(Future<Result<T>> Function() load, Duration retryAfter) async {
  for (var attempt = 0;; attempt++) {
    switch (await load()) {
      case Success<T>(:final data):
        return data;
      // Too many requests: the server counts by the minute.
      case FailureResult<T>(statusCode: 429) when attempt < 4:
        await Future<void>.delayed(retryAfter);
      case FailureResult<T>(:final message):
        throw StateError(message);
    }
  }
}
