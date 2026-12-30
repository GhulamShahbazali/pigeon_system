import 'package:excel/excel.dart';
import '../../../../core/utils/store_link.dart';
import 'tournament_report.dart';

final _title = CellStyle(bold: true, fontSize: 16);
final _bold = CellStyle(bold: true);
final _head = CellStyle(
  bold: true,
  fontColorHex: ExcelColor.white,
  backgroundColorHex: ExcelColor.fromHexString('FF2F6BFF'),
);

/// The report as a workbook: one sheet with the standings of every day and one
/// with every landing, a row each so it can be sorted and filtered.
List<int>? buildReportExcel(TournamentReport r) {
  final book = Excel.createExcel();
  book.rename(book.getDefaultSheet()!, 'Standings');
  final standings = book['Standings'];
  _row(standings, [r.title], _title);
  _row(standings, ['Organizer', r.organizer]);
  _row(standings, ['Dates', r.dates]);
  if (r.flyTime case final time?) _row(standings, ['Release time', reportTime(time)]);
  if (r.endTime case final time?) _row(standings, ['Closing time', reportTime(time)]);
  _row(standings, ['Pigeons per loft', r.pigeonCount]);
  _row(standings, ['Made with PigeonFly', playStoreUrl]);
  _row(standings, ['']);
  _row(standings, [
    'Rank',
    'Participant',
    'Loft no.',
    for (final d in r.days) 'Day ${d.number}, ${reportDate(d.date, short: true)}',
    'Landed',
    'Total time',
  ], _head);
  for (final l in r.lofts) {
    _row(standings, [
      l.rank ?? '-',
      l.name,
      l.loftNumber ?? '-',
      for (final d in r.days) r.isFuture(d) ? '' : reportDuration(l.daySeconds[d.number]),
      l.landed,
      reportDuration(l.totalSeconds),
    ], l.rank == 1 ? _bold : null);
  }
  _widths(standings, [20, 28, 10, for (final _ in r.days) 15, 10, 16]);

  final landings = book['Landings'];
  _row(landings, ['Participant', 'Loft no.', 'Day', 'Date', 'Pigeon', 'Landed at', 'Flight time'], _head);
  for (final l in r.lofts) {
    for (final d in r.days) {
      for (final f in l.flights[d.number] ?? const <ReportFlight>[]) {
        _row(landings, [
          l.name,
          l.loftNumber ?? '-',
          d.number,
          reportDate(d.date),
          f.pigeon,
          reportLanding(f.landedAt, d),
          reportDuration(f.seconds),
        ]);
      }
    }
  }
  _widths(landings, [28, 10, 8, 16, 24, 20, 16]);
  return book.encode();
}

void _row(Sheet sheet, List<Object> cells, [CellStyle? style]) {
  final row = sheet.maxRows;
  for (final (column, value) in cells.indexed) {
    sheet.updateCell(
      CellIndex.indexByColumnRow(columnIndex: column, rowIndex: row),
      value is int ? IntCellValue(value) : TextCellValue('$value'),
      cellStyle: style,
    );
  }
}

void _widths(Sheet sheet, List<double> widths) {
  for (final (column, width) in widths.indexed) {
    sheet.setColumnWidth(column, width);
  }
}
