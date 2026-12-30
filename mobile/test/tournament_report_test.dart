import 'dart:convert';
import 'package:archive/archive.dart';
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

/// 40 lofts with 7 pigeons on each of 31 days.
TournamentReport big() {
  final days = [for (var d = 1; d <= 31; d++) (number: d, date: '2026-10-${'$d'.padLeft(2, '0')}')];
  final flights = {
    for (final d in days)
      d.number: [
        for (var p = 0; p < 7; p++) (pigeon: 'Pigeon $p', landedAt: DateTime(2026, 10, d.number, 12), seconds: 25200),
      ],
  };
  return TournamentReport(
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
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _Server server;
  Future<TournamentReport> load({String? participantId}) =>
      loadTournamentReport(server, 't', participantId: participantId, retryAfter: Duration.zero);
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

  test('text has the standings, every landing and the store link', () async {
    final all = buildReportText(await load());
    expect(all, allOf(contains('🥇 *Ali* (loft 2): 13h 21m, 2 landed'), contains('_Day 1, 15 Oct: 7h 30m_')));
    expect(all, allOf(contains('1. Golden, 12:30 PM, 7h 30m'), contains('1. ٹیڈی, 12:05 AM, 18 Oct, 5h 51m')));
    expect(all, allOf(contains('*احمد* (loft 1): no pigeon landed yet'), endsWith(playStoreUrl)));
    expect(buildReportText(await load(participantId: 'a')), isNot(contains('STANDINGS')));
  });

  test('a text too long for one message keeps the day totals only', () {
    final text = buildReportText(big());
    expect(text.length, lessThan(65000));
    expect(text, allOf(contains('Loft 40'), contains('_Day 31, 31 Oct: 49h 00m_'), isNot(contains('Pigeon 0'))));
  });

  test('Excel has the standings and every landing on one sheet, the logo and a link that opens', () async {
    final bytes = await buildReportExcel(await load());
    final sheet = Excel.decodeBytes(bytes).tables.values.single;
    final rows = [
      for (final row in sheet.rows) [for (final c in row) if (c?.value != null) c!.value.toString()],
    ];
    expect(rows, contains(equals(['1', '2', 'Ali', '7h 30m', '5h 51m', '2', '13h 21m'])));
    expect(rows, contains(equals(['-', '1', 'احمد', '-', '-', '0', '-'])));
    expect(rows, contains(equals(['Day 1, 15 Oct 2026', '1. Golden', '12:30 PM', '7h 30m', '7h 30m'])));
    expect(rows, contains(equals(['Day 2, 17 Oct 2026', '1. ٹیڈی', '12:05 AM, 18 Oct', '5h 51m', '5h 51m'])));

    final files = ZipDecoder().decodeBytes(bytes);
    String read(String path) => utf8.decode(files.findFile(path)!.content as List<int>);
    expect((files.findFile('xl/media/logo.png')!.content as List<int>).skip(1).take(3), 'PNG'.codeUnits);
    expect(read('xl/worksheets/_rels/sheet1.xml.rels'), contains(playStoreUrl));
    final link = RegExp('hyperlink ref="A([0-9]+)"').firstMatch(read('xl/worksheets/sheet1.xml'))!.group(1)!;
    expect(sheet.rows[int.parse(link) - 1].first!.value.toString(), playStoreUrl);
  });

  test('every format is made for a tournament, one participant and an empty tournament', () async {
    final empty = TournamentReport(
        title: 'New', organizer: '', completed: false, pigeonCount: 1, days: const [], lofts: const [], createdAt: DateTime(2026));
    for (final report in [await load(), await load(participantId: 'a'), await load(participantId: 'b'), empty]) {
      expect(String.fromCharCodes((await buildReportPdf(report)).take(5)), '%PDF-');
      expect((await buildReportImages(report)).single.skip(1).take(3), 'PNG'.codeUnits);
      expect(Excel.decodeBytes(await buildReportExcel(report)).tables, hasLength(1));
      expect(buildReportText(report), endsWith(playStoreUrl));
    }
  });

  test('a very large tournament fits in a PDF, an Excel file and 30 pictures', () async {
    final report = big();
    final watch = Stopwatch()..start();
    expect(await buildReportPdf(report), isNotEmpty);
    expect(await buildReportExcel(report), isNotEmpty);
    expect(await buildReportImages(report), hasLength(30));
    expect(watch.elapsed, lessThan(const Duration(seconds: 25)));
  }, timeout: const Timeout(Duration(seconds: 60)));

  test('file names keep any script', () {
    expect(reportFileName('Azadi cup — 2026'), 'PigeonFly_Azadi_cup_2026');
    expect(reportFileName('آزادی کپ'), 'PigeonFly_آزادی_کپ');
    expect(reportFileName('🕊️ /'), 'PigeonFly_result');
  });
}
