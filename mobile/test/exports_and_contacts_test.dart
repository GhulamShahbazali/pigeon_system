import 'package:excel/excel.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pigeon_system/core/notifications/notification_route.dart';
import 'package:pigeon_system/core/utils/contact_launcher.dart';
import 'package:pigeon_system/features/records/data/records_repository.dart';
import 'package:pigeon_system/features/tournaments/data/record_exporter.dart';

void main() {
  test('a notification opens what it is about', () {
    expect(notificationRoute('post', '7'), '/posts/detail/7');
    expect(notificationRoute('record', '7'), '/records/live/7');
    expect(notificationRoute('post', ''), isNull);
    expect(notificationRoute('conversation', '7'), isNull);
  });

  test('numbers reach WhatsApp in international form', () {
    expect(internationalDigits('0300 1234567'), '923001234567');
    expect(internationalDigits('+92 300-1234567'), '923001234567');
    expect(internationalDigits('0092 300 1234567'), '923001234567');
    expect(internationalDigits('+971 50 123 4567'), '971501234567');
  });

  test('WhatsApp opens in its app, and on the web only without the app', () async {
    final messenger = TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
    const channel = MethodChannel('plugins.flutter.io/url_launcher');
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    var installed = true;
    final opened = <String>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      final url = (call.arguments as Map)['url'] as String;
      if (url.startsWith('whatsapp:') && !installed) throw PlatformException(code: 'ACTIVITY_NOT_FOUND');
      opened.add(url);
      return true;
    });
    expect(await openWhatsApp('0300 5550102'), isTrue);
    installed = false;
    expect(await openWhatsApp('0300 5550102'), isTrue);
    expect(opened, ['whatsapp://send?phone=923005550102', 'https://wa.me/923005550102']);
  });

  test('a landing before the release belongs to the next morning', () {
    final record = RecordDetailModel.fromJson({
      'id': 'r',
      'record_date': '2026-10-15',
      'fly_time': '06:00',
      'release_at': DateTime(2026, 10, 15, 6).toUtc().toIso8601String(),
    });
    expect(record.landingAt(12, 30), DateTime(2026, 10, 15, 12, 30));
    expect(record.landingAt(1, 15), DateTime(2026, 10, 16, 1, 15));
  });

  group('standings export', () {
    final data = StandingsExportData(
      tournamentTitle: 'Azadi cup — 2026',
      organizerName: 'شہباز',
      rows: [
        (name: 'Ali', loftNumber: 2, returnedCount: 3, totalSeconds: 48060),
        (name: 'احمد', loftNumber: 1, returnedCount: 0, totalSeconds: null),
      ],
    );

    test('text lists everyone in order', () {
      expect(
        RecordExporter.buildStandingsText(data),
        allOf(contains('1. Ali (loft no. 2) — 13h 21m 0s (3 landed)'), contains('2. احمد (loft no. 1) — — (0 landed)')),
      );
    });

    test('Excel holds the names and totals', () {
      final sheet = Excel.decodeBytes(RecordExporter.buildStandingsExcel(data)!).tables.values.first;
      final cells = sheet.rows.map((r) => r.map((c) => c?.value.toString()).toList()).toList();
      expect(cells, contains(equals(['1', '2', 'Ali', '3', '13h 21m 0s'])));
      expect(cells.last[2], 'احمد');
    });

    test('PDF is created', () async {
      final bytes = await RecordExporter.buildStandingsPdf(data);
      expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    });
  });
}
