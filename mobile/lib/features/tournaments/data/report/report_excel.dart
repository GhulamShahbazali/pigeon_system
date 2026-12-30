import 'dart:convert';
import 'dart:isolate';
import 'dart:typed_data';
import 'package:archive/archive.dart';
import 'package:excel/excel.dart';
import '../../../../core/utils/store_link.dart';
import 'report_logo.dart';
import 'tournament_report.dart';

/// The report as a workbook in the look of the PDF: standings with every day,
/// then each participant's landings day by day, all on one sheet.
Future<Uint8List> buildReportExcel(TournamentReport report) async {
  final logo = await toPng(await reportLogo());
  return Isolate.run(() => _Workbook(report).build(logo));
}

final _brand = ExcelColor.fromHexString('FF2F6BFF');
final _brandSoft = ExcelColor.fromHexString('FFEEF3FF');
final _ink = ExcelColor.fromHexString('FF0B1020');
final _sub = ExcelColor.fromHexString('FF6B7280');
final _best = ExcelColor.fromHexString('FFE7F8F0');
final _rule = Border(borderStyle: BorderStyle.Thin, borderColorHex: ExcelColor.fromHexString('FFECEEF2'));
final _brandRule = Border(borderStyle: BorderStyle.Medium, borderColorHex: _brand);

CellStyle _style({
  int size = 10,
  bool bold = false,
  bool right = false,
  bool center = false,
  bool underline = false,
  ExcelColor? color,
  ExcelColor? fill,
  Border? bottom,
}) =>
    CellStyle(
      fontFamily: 'Arial',
      fontSize: size,
      bold: bold,
      underline: underline ? Underline.Single : Underline.None,
      fontColorHex: color ?? _ink,
      backgroundColorHex: fill ?? ExcelColor.none,
      horizontalAlign: right
          ? HorizontalAlign.Right
          : center
              ? HorizontalAlign.Center
              : HorizontalAlign.Left,
      verticalAlign: VerticalAlign.Center,
      bottomBorder: bottom,
    );

final _head = _style(bold: true, color: ExcelColor.white, fill: _brand);
final _headRight = _style(bold: true, color: ExcelColor.white, fill: _brand, right: true);
final _headCenter = _style(bold: true, color: ExcelColor.white, fill: _brand, center: true);
final _plain = _style();
final _cell = _style(bottom: _rule);
final _cellCenter = _style(bottom: _rule, center: true);
final _cellBoldCenter = _style(bottom: _rule, bold: true, center: true);
final _cellRight = _style(bottom: _rule, right: true);
final _cellBold = _style(bottom: _rule, bold: true);
final _cellBoldRight = _style(bottom: _rule, bold: true, right: true);
final _cellBest = _style(bottom: _rule, right: true, bold: true, fill: _best);
final _cellQuiet = _style(bottom: _rule, color: _sub);
final _bandText = _style(size: 11, bold: true, fill: _brandSoft);
final _bandRight = _style(size: 11, bold: true, fill: _brandSoft, right: true);

class _Workbook {
  final TournamentReport r;
  final Excel book = Excel.createExcel();
  late final Sheet sheet;
  int row = 0;

  _Workbook(this.r);

  /// Landing, flight time and day total need the columns D to F.
  int get last => 4 + r.days.length < 5 ? 5 : 4 + r.days.length;

  Uint8List build(Uint8List logo) {
    final name = r.single ? 'Record' : 'Result';
    book.rename(book.getDefaultSheet()!, name);
    sheet = book[name];
    for (final (i, width) in [10.0, 10.0, 30.0, 18.0, for (var i = 4; i <= last; i++) 15.0].indexed) {
      sheet.setColumnWidth(i, width);
    }
    _summary();
    if (!r.single) _standings();
    _participants();
    row++;
    _put({0: 'Get PigeonFly on Google Play'}, height: 20, styles: {0: _style(size: 11, bold: true)});
    _put({0: playStoreUrl}, height: 18, styles: {0: _style(color: _brand, underline: true)});
    return _finish(Uint8List.fromList(book.encode()!), logo, linkCell: 'A$row');
  }

  /// Writes one row. A cell without a value lets the text beside it run on, so
  /// nothing has to be merged; [fill] is the look of all cells up to [upTo].
  /// Some viewers cut the text off where there is no cell at all.
  void _put(Map<int, Object> cells, {double? height, Map<int, CellStyle> styles = const {}, CellStyle? fill, int? upTo}) {
    final columns = {...cells.keys, ...styles.keys, if (fill != null) for (var i = 0; i <= (upTo ?? last); i++) i};
    for (final column in columns) {
      final value = cells[column];
      sheet.updateCell(
        CellIndex.indexByColumnRow(columnIndex: column, rowIndex: row),
        switch (value) { null => null, final int n => IntCellValue(n), _ => TextCellValue('$value') },
        cellStyle: styles[column] ?? fill,
      );
    }
    sheet.setRowHeight(row, height ?? 18);
    row++;
  }

  void _heading(String text, [String? note]) {
    row++;
    _put({
      0: text,
      if (note != null) last: note,
    }, height: 24, fill: _plain, styles: {
      0: _style(size: 14, bold: true),
      if (note != null) last: _style(size: 9, color: _sub, right: true),
    });
  }

  void _summary() {
    // The logo stands in front of the name; see [_finish].
    _put({
      0: '${'\u00A0' * 9}PigeonFly',
      last: r.single ? 'Participant record' : 'Tournament result',
    }, height: 40, fill: _style(bottom: _brandRule), styles: {
      0: _style(size: 18, bold: true, color: _brand, bottom: _brandRule),
      last: _style(size: 11, color: _sub, right: true, bottom: _brandRule),
    });
    row++;
    _put({0: r.title}, height: 30, styles: {0: _style(size: 20, bold: true)});
    if (r.organizer.isNotEmpty) _put({0: 'Organizer: ${r.organizer}'}, styles: {0: _style(size: 11, color: _sub)});
    row++;
    final facts = r.facts;
    for (var i = 0; i < facts.length; i += 3) {
      final part = facts.sublist(i, i + 3 > facts.length ? facts.length : i + 3);
      const columns = [0, 3, 5];
      _put({for (final (k, f) in part.indexed) columns[k]: f.$1},
          height: 14, fill: _plain, styles: {for (final (k, _) in part.indexed) columns[k]: _style(size: 9, color: _sub)});
      _put({for (final (k, f) in part.indexed) columns[k]: f.$2},
          height: 20, fill: _plain, styles: {for (final (k, _) in part.indexed) columns[k]: _style(size: 11, bold: true)});
    }
    if (r.leader case final leader? when !r.single) {
      row++;
      final white = _style(size: 14, bold: true, color: ExcelColor.white, fill: _brand);
      _put({
        0: r.completed ? 'Winner' : 'Leading now',
        2: leader.name,
        last: reportDuration(leader.totalSeconds),
      }, height: 32, fill: white, styles: {
        0: _style(size: 11, color: ExcelColor.white, fill: _brand),
        last: _style(size: 14, bold: true, color: ExcelColor.white, fill: _brand, right: true),
      });
    }
  }

  void _standings() {
    _heading('Standings', r.leader == null ? null : 'Green: best time of the day');
    final landed = 3 + r.days.length, total = landed + 1;
    _put({
      0: 'Rank',
      1: 'Loft',
      2: 'Participant',
      for (final (i, d) in r.days.indexed) 3 + i: 'Day ${d.number}, ${reportDate(d.date, short: true)}',
      landed: 'Landed',
      total: 'Total',
    }, height: 24, fill: _headRight, upTo: total, styles: {0: _headCenter, 1: _headCenter, 2: _head});
    for (final l in r.lofts) {
      _put({
        0: l.rank ?? '-',
        1: l.loftNumber ?? '-',
        2: l.name,
        for (final (i, d) in r.days.indexed)
          if (!r.isFuture(d)) 3 + i: reportDuration(l.daySeconds[d.number]),
        landed: l.landed,
        total: reportDuration(l.totalSeconds),
      }, height: 20, fill: _cellRight, upTo: total, styles: {
        0: _cellBoldCenter,
        1: _cellCenter,
        2: l.rank == 1 ? _cellBold : _cell,
        for (final (i, d) in r.days.indexed)
          if (r.isBest(l, d)) 3 + i: _cellBest,
        total: _cellBoldRight,
      });
    }
    if (r.lofts.isEmpty) _put({0: 'No participants yet.'}, styles: {0: _style(color: _sub)});
  }

  void _participants() {
    final flown = [for (final l in r.lofts) if (l.landed > 0 || r.single) l];
    final waiting = [for (final l in r.lofts) if (l.landed == 0 && !r.single) l];
    if (!r.single && flown.isNotEmpty) _heading('Every participant, day by day');
    for (final l in flown) {
      row++;
      _put({
        0: l.name,
        3: 'Rank ${l.rank ?? '-'}${l.loftNumber == null ? '' : ', loft ${l.loftNumber}'}',
        4: '${l.landed} landed',
        5: reportDuration(l.totalSeconds),
      }, height: 28, fill: _bandRight, upTo: 5, styles: {
        0: _style(size: 13, bold: true, fill: _brandSoft),
        1: _bandText,
        2: _bandText,
      });
      _put({0: 'Day', 2: 'Pigeon', 3: 'Landed at', 4: 'Flight time', 5: 'Day total'},
          height: 20, fill: _headRight, upTo: 5, styles: {0: _head, 1: _head, 2: _head});
      for (final day in r.days) {
        if (r.isFuture(day)) continue;
        final name = 'Day ${day.number}, ${reportDate(day.date)}';
        final flights = l.flights[day.number] ?? const <ReportFlight>[];
        if (flights.isEmpty) {
          _put({0: name, 2: 'No pigeon landed', 3: '-', 4: '-', 5: '-'},
              fill: _cellRight, upTo: 5, styles: {0: _cellBold, 1: _cell, 2: _cellQuiet});
        }
        for (final (i, f) in flights.indexed) {
          _put({
            if (i == 0) 0: name,
            2: '${i + 1}. ${f.pigeon}',
            3: reportLanding(f.landedAt, day),
            4: reportDuration(f.seconds),
            if (i == flights.length - 1) 5: reportDuration(flights.fold<int>(0, (sum, f) => sum + f.seconds)),
          }, fill: _cellRight, upTo: 5, styles: {0: _cellBold, 1: _cell, 2: _cell, 5: _cellBoldRight});
        }
      }
    }
    if (flown.isEmpty || waiting.isEmpty) return;
    _heading('No pigeon landed yet');
    for (final l in waiting) {
      _put({0: 'Loft ${l.loftNumber ?? '-'}', 2: l.name},
          fill: _cell, upTo: 5, styles: {0: _cellQuiet});
    }
  }
}

/// Adds what the Excel library cannot write: the logo, a link that opens, no
/// grid lines, and a print that fits the width of the page.
Uint8List _finish(Uint8List xlsx, Uint8List logo, {required String linkCell}) {
  const office = 'http://schemas.openxmlformats.org/officeDocument/2006/relationships';
  const package = 'http://schemas.openxmlformats.org/package/2006/relationships';
  const drawing = 'http://schemas.openxmlformats.org/drawingml/2006';
  const sheetPath = 'xl/worksheets/sheet1.xml';
  const typesPath = '[Content_Types].xml';
  const declaration = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>';

  final files = {for (final f in ZipDecoder().decodeBytes(xlsx)) if (f.isFile) f.name: f.content as List<int>};
  String read(String path) => utf8.decode(files[path]!);
  String put(String text, Pattern at, String replacement) {
    if (!text.contains(at)) throw StateError('the workbook has another form than expected');
    return text.replaceFirst(at, replacement);
  }

  var sheet = read(sheetPath);
  sheet = put(sheet, '<dimension', '<sheetPr><pageSetUpPr fitToPage="1"/></sheetPr><dimension');
  sheet = put(sheet, '<sheetView ', '<sheetView showGridLines="0" ');
  sheet = put(sheet, '<pageMargins', '<hyperlinks><hyperlink ref="$linkCell" r:id="rIdLink"/></hyperlinks><pageMargins');
  sheet = put(sheet, '</worksheet>', '<pageSetup paperSize="9" fitToHeight="0"/><drawing r:id="rIdLogo"/></worksheet>');
  var types = read(typesPath);
  types = put(types, '<Default ', '<Default ContentType="image/png" Extension="png"/><Default ');

  files.addAll({
    sheetPath: utf8.encode(sheet),
    typesPath: utf8.encode(types),
    'xl/media/logo.png': logo,
    'xl/worksheets/_rels/sheet1.xml.rels': utf8.encode('$declaration<Relationships xmlns="$package">'
        '<Relationship Id="rIdLogo" Type="$office/drawing" Target="../drawings/drawing1.xml"/>'
        '<Relationship Id="rIdLink" Type="$office/hyperlink" Target="${const HtmlEscape(HtmlEscapeMode.attribute).convert(playStoreUrl)}" TargetMode="External"/>'
        '</Relationships>'),
    'xl/drawings/_rels/drawing1.xml.rels': utf8.encode('$declaration<Relationships xmlns="$package">'
        '<Relationship Id="rId1" Type="$office/image" Target="../media/logo.png"/></Relationships>'),
    'xl/drawings/drawing1.xml': utf8.encode('$declaration'
        '<xdr:wsDr xmlns:xdr="$drawing/spreadsheetDrawing" xmlns:a="$drawing/main"><xdr:oneCellAnchor>'
        '<xdr:from><xdr:col>0</xdr:col><xdr:colOff>40000</xdr:colOff><xdr:row>0</xdr:row><xdr:rowOff>50000</xdr:rowOff></xdr:from>'
        '<xdr:ext cx="400000" cy="400000"/><xdr:pic>'
        '<xdr:nvPicPr><xdr:cNvPr id="1" name="PigeonFly"/><xdr:cNvPicPr><a:picLocks noChangeAspect="1"/></xdr:cNvPicPr></xdr:nvPicPr>'
        '<xdr:blipFill><a:blip xmlns:r="$office" r:embed="rId1"/><a:stretch><a:fillRect/></a:stretch></xdr:blipFill>'
        '<xdr:spPr><a:xfrm><a:off x="0" y="0"/><a:ext cx="400000" cy="400000"/></a:xfrm>'
        '<a:prstGeom prst="roundRect"><a:avLst/></a:prstGeom></xdr:spPr>'
        '</xdr:pic><xdr:clientData/></xdr:oneCellAnchor></xdr:wsDr>'),
  });
  final archive = Archive();
  files.forEach((name, bytes) => archive.addFile(ArchiveFile(name, bytes.length, bytes)));
  return Uint8List.fromList(ZipEncoder().encode(archive)!);
}
