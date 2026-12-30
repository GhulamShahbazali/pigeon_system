import 'package:flutter_test/flutter_test.dart';
import 'package:pigeon_system/features/tournaments/data/models/tournament_detail_model.dart';

ParticipantRowModel _row(String name, int total, int landed, [List<Map<String, dynamic>>? days]) =>
    ParticipantRowModel.fromJson({
      'id': name,
      'name': name,
      'overall_avg_seconds': total,
      'overall_returned_count': landed,
      if (days != null) 'days': days,
    });

Map<String, dynamic> _day(String id, int total, int landed) =>
    {'day_id': id, 'total_seconds': total, 'returned_count': landed};

void main() {
  final people = [
    _row('Fahad', 9000, 3, [_day('d1', 6000, 2), _day('d2', 3000, 1)]),
    _row('Nasser', 8000, 1, [_day('d2', 8000, 1)]),
  ];
  List<(String, int?, int)> ranked({String? dayId}) =>
      [for (final r in rankStandings(people, dayId: dayId)) (r.participant.name, r.rank, r.totalSeconds)];

  test('each day is ranked by its own landings', () {
    expect(ranked(dayId: 'd2'), [('Nasser', 1, 8000), ('Fahad', 2, 3000)]);
  });

  test('nobody is ranked before a pigeon lands', () {
    expect(ranked(dayId: 'd1'), [('Fahad', 1, 6000), ('Nasser', null, 0)]);
    expect(ranked(dayId: 'd3'), [('Fahad', null, 0), ('Nasser', null, 0)]);
  });

  test('overall ranks the whole tournament', () {
    expect(ranked(), [('Fahad', 1, 9000), ('Nasser', 2, 8000)]);
  });

  test('lofts are listed as they joined, whatever their place', () {
    final lofts = [
      for (final (name, number, place) in [('Third', 3, 1), ('First', 1, 3), ('Second', 2, 2)])
        ParticipantRowModel.fromJson({'id': name, 'name': name, 'loft_number': number, 'position': place}),
    ];
    expect([for (final p in byLoftNumber(lofts)) p.name], ['First', 'Second', 'Third']);
  });

  test('a day is in the future only after today', () {
    TournamentDayModel on(DateTime d) =>
        TournamentDayModel(id: '', dayNumber: 1, date: d.toIso8601String().substring(0, 10));
    final now = DateTime.now();
    expect((on(now).isToday, on(now).isFuture), (true, false));
    expect(on(DateTime(now.year, now.month, now.day + 1)).isFuture, isTrue);
    expect(on(DateTime(now.year, now.month, now.day - 1)).isFuture, isFalse);
  });
}
