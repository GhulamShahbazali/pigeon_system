import 'package:excel/excel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pigeon_system/core/result/result.dart';
import 'package:pigeon_system/core/utils/store_link.dart';
import 'package:pigeon_system/features/tournaments/data/models/tournament_detail_model.dart';
import 'package:pigeon_system/features/tournaments/data/record_exporter.dart';
import 'package:pigeon_system/features/tournaments/data/report/report_excel.dart';
import 'package:pigeon_system/features/tournaments/data/report/report_image.dart';
import 'package:pigeon_system/features/tournaments/data/report/report_pdf.dart';
import 'package:pigeon_system/features/tournaments/data/report/report_text.dart';
import 'package:pigeon_system/features/tournaments/data/report/tournament_report.dart';
import 'package:pigeon_system/features/tournaments/data/tournaments_repository.dart';

/// A finished two-day race: Ali landed on both days, احمد not at all.
class _Server implements TournamentsRepository {
  final asked = <String>[];
  int refusals = 0;
  bool detailFails = false;

  @override
  Future<Result<TournamentDetailModel>> getTournamentDetail(String id) async => Success(TournamentDetailModel.fromJson({
        'id': id,
        'title': 'Azadi cup — 2026',
        'status': 'completed',
        'num_days': 2,
        'pigeon_count': 3,
        'fly_time': '05:00',
        'organizer': {'id': 'o', 'display_name': 'شہباز'},
        'days': [
          {'id': 'd1', 'day_number': 1, 'date': '2026-10-15'},
          {'id': 'd2', 'day_number': 2, 'date': '2026-10-17'},
        ],
      }));

  @override
  Future<Result<List<ParticipantRowModel>>> getStandings(String id) async => Success([
        ParticipantRowModel.fromJson({'id': 'b', 'name': 'احمد', 'loft_number': 1, 'overall_returned_count': 0, 'days': []}),
        ParticipantRowModel.fromJson({
          'id': 'a',
          'name': 'Ali',
          'loft_number': 2,
          'overall_avg_seconds': 48060,
          'overall_returned_count': 2,
          'days': [
            {'day_id': 'd1', 'total_seconds': 27000, 'returned_count': 1},
            {'day_id': 'd2', 'total_seconds': 21060, 'returned_count': 1},
          ],
        }),
      ]);

  @override
  Future<Result<Map<String, dynamic>>> getParticipantDetail(String id, String participantId) async {
    asked.add(participantId);
    if (detailFails) return const FailureResult(message: 'down', statusCode: 500);
    if (refusals-- > 0) return const FailureResult(message: 'slow down', statusCode: 429);
    Map<String, dynamic> day(int n, String pigeon, DateTime at, int seconds) => {
          'day_number': n,
          'flights': [
            {'pigeon_name': pigeon, 'landing_time': at.toUtc().toIso8601String(), 'duration_seconds': seconds},
          ],
        };
    return Success({
      'days': [
        day(1, 'Golden', DateTime(2026, 10, 15, 12, 30), 27000),
        day(2, 'ٹیڈی', DateTime(2026, 10, 18, 0, 5), 21060),
      ],
    });
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _Server server;
  Future<TournamentReport> load({String? participantId, bool flights = true}) => loadTournamentReport(server, 't',
      participantId: participantId, flights: flights, retryAfter: Duration.zero);
  setUp(() => server = _Server());

  test('holds everyone with every landing, and asks only for who has landed', () async {
    final report = await load();
    expect(report.lofts.map((l) => (l.rank, l.name)), [(1, 'Ali'), (null, 'احمد')]);
    expect(report.lofts.first.daySeconds, {1: 27000, 2: 21060});
    expect(report.lofts.first.flights[2]!.single.pigeon, 'ٹیڈی');
    expect(server.asked, ['a']);
    expect((await load(participantId: 'b')).lofts.single.name, 'احمد');
  });

  test('waits when the server asks to slow down, and never makes half a result', () async {
    server.refusals = 2;
    expect((await load()).lofts.first.flights, hasLength(2));
    server.detailFails = true;
    await expectLater(load(), throwsStateError);
  });

  test('times read as in the app; a landing on the next morning has its date', () {
    expect(reportDuration(48060), '13h 21m');
    expect(reportDuration(27005), '7h 30m 05s');
    expect(reportDuration(null), '-');
    expect(reportTime('05:00'), '5:00 AM');
    expect(reportTime('00:15'), '12:15 AM');
    const day = (number: 1, date: '2026-10-15');
    expect(reportLanding(DateTime(2026, 10, 15, 12, 30), day), '12:30 PM');
    expect(reportLanding(DateTime(2026, 10, 16, 1, 5), day), '1:05 AM, 16 Oct');
  });

  test('text has day totals, single landings for one participant, and the store link', () async {
    final all = buildReportText(await load(flights: false));
    expect(all, allOf(contains('🥇 Ali (loft no. 2)'), contains('Total 13h 21m, 2 landed'), contains('Day 1 (15 Oct): 7h 30m')));
    expect(all, allOf(contains('احمد'), contains('No pigeon landed yet'), endsWith(playStoreUrl)));
    expect(buildReportText(await load(participantId: 'a')), contains('ٹیڈی: 12:05 AM, 18 Oct, 5h 51m'));
  });

  test('Excel has the standings and a row for every landing', () async {
    final book = Excel.decodeBytes(buildReportExcel(await load())!);
    List<List<String?>> cells(String sheet) =>
        [for (final row in book[sheet].rows) [for (final c in row) c?.value.toString()]];
    expect(book.tables.keys, ['Standings', 'Landings']);
    expect(cells('Standings'), contains(equals(['1', 'Ali', '2', '7h 30m', '5h 51m', '2', '13h 21m'])));
    expect(cells('Standings').expand((r) => r), contains(playStoreUrl));
    expect(cells('Landings').skip(1), [
      ['Ali', '2', '1', '15 Oct 2026', 'Golden', '12:30 PM', '7h 30m'],
      ['Ali', '2', '2', '17 Oct 2026', 'ٹیڈی', '12:05 AM, 18 Oct', '5h 51m'],
    ]);
  });

  test('PDF and picture are made for a tournament, one participant and an empty tournament', () async {
    final empty = TournamentReport(
      title: 'New', organizer: '', completed: false, pigeonCount: 1, days: const [], lofts: const [], createdAt: DateTime(2026));
    for (final report in [await load(), await load(participantId: 'a'), await load(participantId: 'b'), empty]) {
      expect(String.fromCharCodes((await buildReportPdf(report)).take(5)), '%PDF-');
      expect((await buildReportImage(report)).skip(1).take(3), 'PNG'.codeUnits);
    }
  });

  test('a PDF of a very large tournament is made', () async {
    final days = [for (var d = 1; d <= 31; d++) (number: d, date: '2026-10-${'$d'.padLeft(2, '0')}')];
    final flights = {
      for (final d in days)
        d.number: [for (var p = 0; p < 7; p++) (pigeon: 'Pigeon $p', landedAt: DateTime(2026, 10, d.number, 12), seconds: 25200)],
    };
    final report = TournamentReport(
      title: 'Big',
      organizer: 'Ali',
      completed: true,
      pigeonCount: 7,
      days: days,
      createdAt: DateTime(2026, 12),
      lofts: [
        for (var i = 1; i <= 40; i++)
          ReportLoft(
            rank: i,
            loftNumber: i,
            name: 'Loft $i',
            landed: 217,
            totalSeconds: 217 * 25200,
            daySeconds: {for (final d in days) d.number: 7 * 25200},
            flights: flights,
          ),
      ],
    );
    expect(await buildReportPdf(report), isNotEmpty);
  });

  test('file names keep any script', () {
    expect(reportFileName('Azadi cup — 2026'), 'PigeonFly_Azadi_cup_2026');
    expect(reportFileName('آزادی کپ'), 'PigeonFly_آزادی_کپ');
    expect(reportFileName('🕊️ /'), 'PigeonFly_result');
  });
}
