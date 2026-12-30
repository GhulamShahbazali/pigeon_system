import 'dart:isolate';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/painting.dart' as fp;
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/store_link.dart';
import 'tournament_report.dart';

/// A text the PDF's own font cannot write (Urdu, Hindi, Arabic, emoji), drawn
/// by the phone, which has the fonts and joins the letters.
typedef _Drawn = ({Uint8List png, double width, double height});

const _drawnSize = 48.0;

PdfColor _color(ui.Color c) => PdfColor(c.r, c.g, c.b);
final _brand = _color(AppColors.brand);
final _brandSoft = _color(AppColors.brand50);
final _ink = _color(AppColors.ink);
final _sub = _color(AppColors.sub);
final _line = _color(AppColors.line);
final _best = _color(AppColors.ok50);

/// The report as a PDF: standings with every day, then each participant's
/// landings day by day.
Future<Uint8List> buildReportPdf(TournamentReport report) async {
  final logo = await _logo();
  final drawn = <String, _Drawn>{};
  for (final (text, bold) in {
    (report.title, true),
    (report.organizer, false),
    for (final l in report.lofts) ...{
      (l.name, true),
      (l.name, false),
      for (final day in l.flights.values)
        for (final f in day) (f.pigeon, false),
    },
  }) {
    if (!_plain(text)) drawn[_key(text, bold)] = await _draw(text, bold);
  }
  // Hundreds of landings take a while to lay out, so not on the screen's thread.
  return Isolate.run(() => _Pdf(report, logo, drawn).build());
}

bool _plain(String s) => s.runes.every((r) => (r >= 0x20 && r <= 0x7E) || (r >= 0xA1 && r <= 0xFF));

String _key(String text, bool bold) => '$bold|$text';

Future<_Drawn> _draw(String text, bool bold) async {
  const scale = 2.0;
  final painter = fp.TextPainter(
    text: fp.TextSpan(
      text: text.replaceAll('\n', ' '),
      style: fp.TextStyle(
        color: AppColors.ink,
        fontSize: _drawnSize,
        fontWeight: bold ? ui.FontWeight.w700 : ui.FontWeight.w400,
      ),
    ),
    textDirection: ui.TextDirection.ltr,
    maxLines: 1,
    ellipsis: '…',
  )..layout(maxWidth: _drawnSize * 24);
  final recorder = ui.PictureRecorder();
  painter.paint(ui.Canvas(recorder)..scale(scale), ui.Offset.zero);
  final image = await recorder.endRecording().toImage((painter.width * scale).ceil(), (painter.height * scale).ceil());
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return (png: bytes!.buffer.asUint8List(), width: painter.width, height: painter.height);
}

Future<Uint8List> _logo() async {
  final data = await rootBundle.load('assets/icons/app_icon.png');
  final codec = await ui.instantiateImageCodec(data.buffer.asUint8List(), targetWidth: 192);
  final image = (await codec.getNextFrame()).image;
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return bytes!.buffer.asUint8List();
}

class _Pdf {
  final TournamentReport r;
  final pw.MemoryImage logo;
  final Map<String, ({pw.MemoryImage image, double width, double height})> drawn;

  _Pdf(this.r, Uint8List logo, Map<String, _Drawn> drawn)
      : logo = pw.MemoryImage(logo),
        drawn = {
          for (final e in drawn.entries)
            e.key: (image: pw.MemoryImage(e.value.png), width: e.value.width, height: e.value.height),
        };

  Future<Uint8List> build() {
    final doc = pw.Document(title: r.title, author: 'PigeonFly', creator: 'PigeonFly');
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(32, 28, 32, 24),
        maxPages: 2000,
        header: _header,
        footer: _footer,
        build: (_) => [
          ..._summary(),
          if (!r.single) ..._standings(),
          ..._participants(),
        ],
      ),
    );
    return doc.save();
  }

  // ── text ──
  pw.Widget _text(String text, {double size = 9, bool bold = false, PdfColor? color, int maxLines = 2, bool right = false}) {
    final picture = drawn[_key(text, bold)];
    if (picture == null) {
      return pw.Text(
        // Only text of our own can be unknown to the font here.
        text,
        maxLines: maxLines,
        overflow: pw.TextOverflow.clip,
        textAlign: right ? pw.TextAlign.right : null,
        style: pw.TextStyle(fontSize: size, color: color ?? _ink, fontWeight: bold ? pw.FontWeight.bold : null),
      );
    }
    // These scripts read smaller than Latin at the same size.
    final scale = size * 1.12 / _drawnSize;
    // The Align keeps a box of a fixed width from stretching the height too.
    return pw.Align(
      alignment: pw.Alignment.centerLeft,
      widthFactor: 1,
      heightFactor: 1,
      child: pw.FittedBox(
        fit: pw.BoxFit.scaleDown,
        child: pw.Image(picture.image, width: picture.width * scale, height: picture.height * scale),
      ),
    );
  }

  pw.Widget _heading(String text, [String? note]) => pw.Padding(
        padding: const pw.EdgeInsets.only(top: 18, bottom: 6),
        child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [
          _text(text, size: 13, bold: true),
          pw.Spacer(),
          if (note != null) _text(note, size: 8, color: _sub),
        ]),
      );

  // ── page frame ──
  pw.Widget _header(pw.Context context) => pw.Container(
        margin: const pw.EdgeInsets.only(bottom: 14),
        padding: const pw.EdgeInsets.only(bottom: 10),
        decoration: pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(color: _brand, width: 2))),
        child: pw.Row(children: [
          pw.ClipRRect(
            horizontalRadius: 7,
            verticalRadius: 7,
            child: pw.Image(logo, width: 30, height: 30),
          ),
          pw.SizedBox(width: 9),
          _text('PigeonFly', size: 17, bold: true, color: _brand),
          pw.Spacer(),
          _text(r.single ? 'Participant record' : 'Tournament result', size: 10, color: _sub),
        ]),
      );

  pw.Widget _footer(pw.Context context) => pw.Container(
        margin: const pw.EdgeInsets.only(top: 12),
        padding: const pw.EdgeInsets.only(top: 8),
        decoration: pw.BoxDecoration(border: pw.Border(top: pw.BorderSide(color: _line))),
        child: pw.Row(children: [
          pw.UrlLink(
            destination: playStoreUrl,
            child: pw.BarcodeWidget(
              barcode: pw.Barcode.qrCode(),
              data: playStoreUrl,
              width: 34,
              height: 34,
              color: _ink,
              drawText: false,
            ),
          ),
          pw.SizedBox(width: 10),
          pw.Expanded(
            child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
              _text('Get PigeonFly on Google Play', bold: true),
              pw.SizedBox(height: 3),
              pw.UrlLink(destination: playStoreUrl, child: _text(playStoreUrl, size: 7.5, color: _brand)),
            ]),
          ),
          _text('Page ${context.pageNumber} of ${context.pagesCount}', size: 8, color: _sub),
        ]),
      );

  // ── what the tournament was ──
  List<pw.Widget> _summary() {
    final leader = r.leader;
    final facts = [
      if (r.dates.isNotEmpty) ('Dates', r.dates),
      ('Race days', '${r.days.length}'),
      if (r.flyTime case final time?) ('Release time', reportTime(time)),
      if (r.endTime case final time?) ('Closing time', reportTime(time)),
      ('Pigeons per loft', '${r.pigeonCount}'),
      if (!r.single) ('Participants', '${r.lofts.length}'),
      if (!r.single) ('Pigeons landed', '${r.landed}'),
      ('Status', r.completed ? 'Completed' : 'In progress'),
      ('Report made', reportDate(r.createdAt.toIso8601String())),
    ];
    while (facts.length % 3 != 0) {
      facts.add(('', ''));
    }
    return [
      _text(r.title, size: 22, bold: true),
      pw.SizedBox(height: 4),
      if (r.organizer.isNotEmpty)
        pw.Row(children: [_text('Organizer: ', size: 10, color: _sub), pw.Expanded(child: _text(r.organizer, size: 10))]),
      pw.SizedBox(height: 12),
      pw.Table(
        columnWidths: const {0: pw.FlexColumnWidth(), 1: pw.FlexColumnWidth(), 2: pw.FlexColumnWidth()},
        children: [
          for (var i = 0; i < facts.length; i += 3)
            pw.TableRow(children: [
              for (final (label, value) in facts.sublist(i, i + 3))
                pw.Padding(
                  padding: const pw.EdgeInsets.only(bottom: 8, right: 8),
                  child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                    _text(label, size: 8, color: _sub),
                    pw.SizedBox(height: 2),
                    _text(value, size: 10.5, bold: true),
                  ]),
                ),
            ]),
        ],
      ),
      if (!r.single && leader != null)
        pw.Container(
          margin: const pw.EdgeInsets.only(top: 4),
          padding: const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: pw.BoxDecoration(color: _brand, borderRadius: pw.BorderRadius.circular(6)),
          child: pw.Row(children: [
            _text(r.completed ? 'Winner' : 'Leading now', size: 10, color: PdfColors.white),
            pw.SizedBox(width: 14),
            pw.Expanded(
              child: drawn.containsKey(_key(leader.name, true))
                  // A drawn name is dark, so it gets a light ground.
                  ? pw.Align(
                      alignment: pw.Alignment.centerLeft,
                      child: pw.Container(
                        padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 1),
                        decoration: pw.BoxDecoration(color: PdfColors.white, borderRadius: pw.BorderRadius.circular(4)),
                        child: _text(leader.name, size: 14, bold: true),
                      ),
                    )
                  : _text(leader.name, size: 15, bold: true, color: PdfColors.white, maxLines: 1),
            ),
            pw.SizedBox(width: 10),
            _text(reportDuration(leader.totalSeconds), size: 15, bold: true, color: PdfColors.white),
          ]),
        ),
    ];
  }

  // ── tables ──
  pw.Widget _cell(pw.Widget child, {bool right = false, PdfColor? fill}) => pw.Container(
        color: fill,
        padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 3.6),
        alignment: right ? pw.Alignment.centerRight : pw.Alignment.centerLeft,
        child: child,
      );

  pw.TableRow _headRow(List<(String, bool)> titles) => pw.TableRow(
        repeat: true,
        decoration: pw.BoxDecoration(color: _brand),
        children: [
          for (final (title, right) in titles)
            _cell(_text(title, size: 8, bold: true, color: PdfColors.white, right: right), right: right),
        ],
      );

  pw.TableBorder get _rules => pw.TableBorder(
        horizontalInside: pw.BorderSide(color: _line, width: 0.7),
        bottom: pw.BorderSide(color: _line, width: 0.7),
      );

  List<pw.Widget> _standings() {
    if (r.lofts.isEmpty) return [_heading('Standings'), _text('No participants yet.', color: _sub)];
    // Seven days fit across the page; longer tournaments get further tables,
    // up to the week they are in.
    const note = 'Green: best time of the day';
    if (r.days.length <= 7) {
      return [_heading('Standings', r.leader == null ? null : note), _standingsTable(r.days, totals: true)];
    }
    return [
      _heading('Standings'),
      _standingsTable(const [], totals: true),
      for (final week in [
        for (var i = 0; i < r.days.length; i += 7) r.days.sublist(i, math.min(i + 7, r.days.length)),
      ])
        if (!r.isFuture(week.first)) ...[
          pw.NewPage(freeSpace: 90),
          _heading(week.length == 1 ? 'Day ${week.first.number}' : 'Days ${week.first.number} to ${week.last.number}', note),
          _standingsTable(week, totals: false),
        ],
    ];
  }

  pw.Widget _standingsTable(List<ReportDay> days, {required bool totals}) {
    final best = {for (final d in days) d.number: r.bestOf(d)};
    return pw.Table(
      border: _rules,
      defaultVerticalAlignment: pw.TableCellVerticalAlignment.full,
      columnWidths: {
        0: const pw.FixedColumnWidth(32),
        1: const pw.FixedColumnWidth(32),
        2: const pw.FlexColumnWidth(),
        for (var i = 0; i < days.length; i++) 3 + i: pw.FixedColumnWidth(days.length > 5 ? 43 : 57),
        if (totals) 3 + days.length: const pw.FixedColumnWidth(43),
        if (totals) 4 + days.length: pw.FixedColumnWidth(days.length > 5 ? 56 : 70),
      },
      children: [
        _headRow([
          ('Rank', false),
          ('Loft', false),
          ('Participant', false),
          for (final d in days) ('Day ${d.number}\n${reportDate(d.date, short: true)}', true),
          if (totals) ('Landed', true),
          if (totals) ('Total', true),
        ]),
        for (final l in r.lofts)
          pw.TableRow(children: [
            _cell(_text('${l.rank ?? '-'}', bold: true)),
            _cell(_text('${l.loftNumber ?? '-'}')),
            _cell(_text(l.name, bold: l.rank == 1)),
            for (final d in days)
              _cell(
                _text(r.isFuture(d) ? '' : reportDuration(l.daySeconds[d.number]), size: 8, right: true),
                right: true,
                fill: l.daySeconds[d.number] != null && l.daySeconds[d.number] == best[d.number] ? _best : null,
              ),
            if (totals) _cell(_text('${l.landed}'), right: true),
            if (totals) _cell(_text(reportDuration(l.totalSeconds), bold: true, right: true), right: true),
          ]),
      ],
    );
  }

  List<pw.Widget> _participants() {
    final flown = [for (final l in r.lofts) if (l.landed > 0) l];
    final waiting = [for (final l in r.lofts) if (l.landed == 0) l];
    return [
      if (!r.single && flown.isNotEmpty) ...[
        for (final (i, l) in flown.indexed)
          ..._participant(l, heading: i == 0 ? 'Every participant, day by day' : null),
      ],
      if (r.single && flown.isNotEmpty) ..._participant(flown.single),
      if (r.single && flown.isEmpty) ..._participant(waiting.single),
      if (!r.single && flown.isNotEmpty && waiting.isNotEmpty) ...[
        pw.NewPage(freeSpace: 70),
        _heading('No pigeon landed yet'),
        pw.Wrap(spacing: 16, runSpacing: 5, children: [
          for (final l in waiting)
            pw.Row(mainAxisSize: pw.MainAxisSize.min, children: [
              if (l.loftNumber != null) _text('Loft ${l.loftNumber}  ', color: _sub),
              _text(l.name),
            ]),
        ]),
      ],
    ];
  }

  /// The landings of [l], in parts that each fit on one page with the name
  /// above them.
  List<pw.Widget> _participant(ReportLoft l, {String? heading}) {
    final parts = <({List<ReportDay> days, int rows, double height})>[];
    for (final day in r.days) {
      if (r.isFuture(day)) continue;
      final flights = l.flights[day.number] ?? const <ReportFlight>[];
      final rows = math.max(1, flights.length);
      final height = rows * 17.8 + 6 * flights.where((f) => drawn.containsKey(_key(f.pigeon, false))).length;
      final last = parts.lastOrNull;
      if (last == null || last.rows + rows > 28) {
        parts.add((days: [day], rows: rows, height: height));
      } else {
        parts.last = (days: [...last.days, day], rows: last.rows + rows, height: last.height + height);
      }
    }
    return [
      if (parts.isEmpty) ..._participantPart(l, const [], continued: false),
      for (final (i, part) in parts.indexed) ...[
        // More than a page can hold would ask for a new page for ever.
        pw.NewPage(freeSpace: math.min(600, part.height + (i == 0 && heading != null ? 106 : 67))),
        if (i == 0 && heading != null) _heading(heading),
        ..._participantPart(l, part.days, continued: i > 0),
      ],
    ];
  }

  List<pw.Widget> _participantPart(ReportLoft l, List<ReportDay> days, {required bool continued}) => [
        pw.Container(
          margin: const pw.EdgeInsets.only(top: 14),
          padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          color: _brandSoft,
          child: pw.Row(children: [
            pw.Expanded(child: _text(l.name, size: 13, bold: true, maxLines: 1)),
            if (continued) _text('continued', size: 8, color: _sub),
            for (final (label, value) in [
              ('Rank', '${l.rank ?? '-'}'),
              if (l.loftNumber != null) ('Loft no.', '${l.loftNumber}'),
              ('Landed', '${l.landed}'),
              ('Total time', reportDuration(l.totalSeconds)),
            ])
              pw.Padding(
                padding: const pw.EdgeInsets.only(left: 18),
                child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [
                  _text(label, size: 7.5, color: _sub),
                  pw.SizedBox(height: 1),
                  _text(value, size: 11, bold: true),
                ]),
              ),
          ]),
        ),
        pw.Table(
          border: _rules,
          defaultVerticalAlignment: pw.TableCellVerticalAlignment.full,
          columnWidths: const {
            0: pw.FixedColumnWidth(104),
            1: pw.FixedColumnWidth(24),
            2: pw.FlexColumnWidth(),
            3: pw.FixedColumnWidth(104),
            4: pw.FixedColumnWidth(76),
            5: pw.FixedColumnWidth(76),
          },
          children: [
            _headRow([
              ('Day', false),
              ('No.', false),
              ('Pigeon', false),
              ('Landed at', true),
              ('Flight time', true),
              ('Day total', true),
            ]),
            for (final day in days) ..._dayRows(l, day),
          ],
        ),
      ];

  List<pw.TableRow> _dayRows(ReportLoft l, ReportDay day) {
    final name = 'Day ${day.number}, ${reportDate(day.date)}';
    final flights = l.flights[day.number] ?? const <ReportFlight>[];
    if (flights.isEmpty) {
      return [
        pw.TableRow(children: [
          _cell(_text(name, bold: true)),
          _cell(_text('-', color: _sub)),
          _cell(_text('No pigeon landed', color: _sub)),
          for (var i = 0; i < 3; i++) _cell(_text('-', color: _sub), right: true),
        ]),
      ];
    }
    return [
      for (final (i, f) in flights.indexed)
        pw.TableRow(children: [
          _cell(_text(i == 0 ? name : '', bold: true)),
          _cell(_text('${i + 1}', color: _sub)),
          _cell(_text(f.pigeon)),
          _cell(_text(reportLanding(f.landedAt, day)), right: true),
          _cell(_text(reportDuration(f.seconds)), right: true),
          _cell(
            _text(i == flights.length - 1 ? reportDuration(flights.fold<int>(0, (sum, f) => sum + f.seconds)) : '',
                bold: true),
            right: true,
          ),
        ]),
    ];
  }
}
