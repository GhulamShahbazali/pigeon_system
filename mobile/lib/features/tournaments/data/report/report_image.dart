import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';
import 'package:pdf/widgets.dart' show Barcode, BarcodeBar;
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/store_link.dart';
import 'report_logo.dart';
import 'tournament_report.dart';

const _width = 1080.0;
const _margin = 48.0;
const _right = _width - _margin;
const _headerHeight = 142.0;
const _footerHeight = 164.0;

/// A chat makes a taller picture smaller, until nobody can read it.
const _tallest = 2100.0;

/// How many pictures one can send at once.
const _mostPictures = 30;

/// One line of a picture, [height] tall.
class _Block {
  final double height;

  /// The room it asks for below its top, so a heading is never the last line.
  final double need;
  final void Function(Canvas canvas, double top) paint;

  /// Comes first when the lines before this one ended on the last picture.
  final _Block? again;

  const _Block(this.height, this.paint, {double? need, this.again}) : need = need ?? height;
}

/// The report as pictures of a size a phone shows well, in the look of the
/// PDF: standings, then every participant's landings day by day.
Future<List<Uint8List>> buildReportImages(TournamentReport r) async {
  final logo = await reportLogo();
  const room = _tallest - _headerHeight - _footerHeight;
  final pages = <List<_Block>>[[]];
  var used = 0.0;
  for (final block in [..._summary(r), if (!r.single) ..._standings(r), ..._participants(r)]) {
    if (used > 0 && used + math.min(math.max(block.need, block.height), room) > room) {
      pages.add([if (block.again case final again?) again]);
      used = block.again?.height ?? 0;
    }
    pages.last.add(block);
    used += block.height;
  }
  if (pages.length > _mostPictures) {
    pages.length = _mostPictures;
    pages.last.add(_Block(70, (c, y) => _text(c, 'The PDF holds the rest of this result.', _margin, y + 40, 28)));
  }

  final pictures = <Uint8List>[];
  for (final (i, page) in pages.indexed) {
    final height = _headerHeight + page.fold<double>(0, (sum, b) => sum + b.height) + _footerHeight;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..drawColor(AppColors.card, BlendMode.src);
    _header(canvas, r, logo);
    var y = _headerHeight;
    for (final block in page) {
      block.paint(canvas, y);
      y += block.height;
    }
    _footer(canvas, height - _footerHeight, pages.length == 1 ? null : '${i + 1} of ${pages.length}');
    pictures.add(await toPng(await recorder.endRecording().toImage(_width.toInt(), height.ceil())));
  }
  logo.dispose();
  return pictures;
}

// ── frame ──
void _header(Canvas c, TournamentReport r, ui.Image logo) {
  const place = Rect.fromLTWH(_margin, 28, 72, 72);
  c.save();
  c.clipRRect(RRect.fromRectAndRadius(place, const Radius.circular(17)));
  c.drawImageRect(logo, Offset.zero & Size(logo.width.toDouble(), logo.height.toDouble()), place,
      Paint()..filterQuality = FilterQuality.medium);
  c.restore();
  _text(c, 'PigeonFly', _margin + 92, 64, 42, color: AppColors.brand, bold: true);
  _text(c, r.single ? 'Participant record' : 'Tournament result', _right, 64, 27, color: AppColors.sub, right: true);
  _box(c, const Rect.fromLTRB(_margin, 116, _right, 121), AppColors.brand);
}

void _footer(Canvas c, double top, String? page) {
  _box(c, Rect.fromLTRB(_margin, top + 22, _right, top + 24), AppColors.line);
  final ink = Paint()
    ..color = AppColors.ink
    ..isAntiAlias = false;
  for (final bar in Barcode.qrCode().make(playStoreUrl, width: 100, height: 100).whereType<BarcodeBar>()) {
    if (bar.black) c.drawRect(Rect.fromLTWH(_margin + bar.left, top + 42 + bar.top, bar.width, bar.height), ink);
  }
  _text(c, 'Get PigeonFly on Google Play', _margin + 124, top + 72, 28, bold: true);
  _text(c, playStoreUrl.replaceFirst('https://', ''), _margin + 124, top + 112, 22, color: AppColors.brand);
  if (page != null) _text(c, page, _right, top + 72, 24, color: AppColors.sub, right: true);
}

// ── content ──
List<_Block> _summary(TournamentReport r) {
  final facts = r.facts;
  return [
    _Block(88, (c, y) => _text(c, r.title, _margin, y + 44, 52, bold: true)),
    if (r.organizer.isNotEmpty)
      _Block(48, (c, y) => _text(c, 'Organizer: ${r.organizer}', _margin, y + 20, 28, color: AppColors.sub)),
    for (var i = 0; i < facts.length; i += 3)
      _Block(88, (c, y) {
        for (final (k, (label, value)) in facts.sublist(i, math.min(i + 3, facts.length)).indexed) {
          final x = _margin + const [0.0, 440.0, 730.0][k];
          final width = const [420.0, 275.0, 254.0][k];
          _text(c, label, x, y + 24, 23, color: AppColors.sub, maxWidth: width);
          _text(c, value, x, y + 56, 29, bold: true, maxWidth: width);
        }
      }),
    if (r.leader case final leader? when !r.single)
      _Block(120, (c, y) {
        _box(c, Rect.fromLTRB(_margin, y + 14, _right, y + 106), AppColors.brand, radius: 14);
        const white = AppColors.card;
        _text(c, r.completed ? 'Winner' : 'Leading now', _margin + 26, y + 60, 27, color: white);
        _text(c, leader.name, _margin + 210, y + 60, 38, color: white, bold: true, maxWidth: 470);
        _text(c, reportDuration(leader.totalSeconds), _right - 26, y + 60, 36, color: white, bold: true, right: true);
      }),
  ];
}

_Block _heading(String text, {String? note, double need = 0}) => _Block(84, need: 84 + need, (c, y) {
      _text(c, text, _margin, y + 48, 36, bold: true);
      if (note != null) _text(c, note, _right, y + 50, 23, color: AppColors.sub, right: true);
    });

List<_Block> _standings(TournamentReport r) {
  if (r.lofts.isEmpty) {
    return [
      _heading('Standings'),
      _Block(60, (c, y) => _text(c, 'No participants yet.', _margin, y + 24, 28, color: AppColors.sub)),
    ];
  }
  const perLine = 3, dayWidth = 292.0, dayHeight = 46.0, left = _margin + 84;
  final days = [for (final d in r.days) if (!r.isFuture(d)) d];
  final head = _Block(52, (c, y) {
    _box(c, Rect.fromLTRB(_margin, y, _right, y + 52), AppColors.brand);
    const white = AppColors.card;
    _text(c, 'Rank', _margin + 14, y + 26, 24, color: white, bold: true);
    _text(c, 'Participant and days', left + 14, y + 26, 24, color: white, bold: true);
    _text(c, 'Total', _right - 14, y + 26, 24, color: white, bold: true, right: true);
  });
  return [
    _heading('Standings', note: r.leader == null ? null : 'Green: best time of the day', need: 250),
    head,
    for (final l in r.lofts)
      () {
        final lines = l.landed == 0 ? 0 : (days.length / perLine).ceil();
        return _Block(104 + lines * dayHeight, again: head, (c, y) {
          _text(c, '${l.rank ?? '-'}', _margin + 14, y + 34, 34, color: AppColors.brand, bold: true);
          _text(c, l.name, left + 14, y + 34, 32, bold: true, maxWidth: 560);
          _text(c, reportDuration(l.totalSeconds), _right - 14, y + 34, 32, bold: true, right: true);
          _text(c, '${l.loftNumber == null ? '' : 'Loft no. ${l.loftNumber}, '}${l.landed} landed', left + 14, y + 72, 24,
              color: AppColors.sub);
          for (final (i, d) in (lines == 0 ? const <ReportDay>[] : days).indexed) {
            final x = left + (i % perLine) * dayWidth, top = y + 92 + (i ~/ perLine) * dayHeight;
            final best = r.isBest(l, d);
            if (best) _box(c, Rect.fromLTWH(x + 4, top + 1, dayWidth - 12, dayHeight - 6), AppColors.ok50, radius: 8);
            _text(c, 'Day ${d.number}', x + 14, top + 20, 23, color: AppColors.sub);
            _text(c, reportDuration(l.daySeconds[d.number]), x + 98, top + 20, 25, bold: best);
          }
          final bottom = y + 104 + lines * dayHeight;
          _box(c, Rect.fromLTRB(_margin, bottom - 2, _right, bottom), AppColors.line);
        });
      }(),
  ];
}

List<_Block> _participants(TournamentReport r) {
  final flown = [for (final l in r.lofts) if (l.landed > 0 || r.single) l];
  final waiting = [for (final l in r.lofts) if (l.landed == 0 && !r.single) l];
  return [
    if (!r.single && flown.isNotEmpty) _heading('Every participant, day by day', need: 400),
    for (final l in flown) ..._participant(r, l),
    if (flown.isNotEmpty && waiting.isNotEmpty) ...[
      _heading('No pigeon landed yet', need: 60),
      for (final l in waiting)
        _Block(54, (c, y) {
          _text(c, l.loftNumber == null ? '' : 'Loft ${l.loftNumber}', _margin + 14, y + 26, 26, color: AppColors.sub);
          _text(c, l.name, _margin + 150, y + 26, 28);
        }),
    ],
  ];
}

const _dayRow = 58.0;
const _flightRow = 54.0;

List<_Block> _participant(TournamentReport r, ReportLoft l) {
  final days = [for (final d in r.days) if (!r.isFuture(d)) d];
  double heightOf(ReportDay d) => _dayRow + (l.flights[d.number]?.length ?? 0) * _flightRow;
  _Block band({bool continued = false}) => _Block(
        172,
        need: 172 + (days.isEmpty ? 0 : math.min(heightOf(days.first), 700)),
        (c, y) {
          _box(c, Rect.fromLTRB(_margin, y + 20, _right, y + 124), AppColors.brand);
          const white = AppColors.card;
          _text(c, l.name, _margin + 18, y + 54, 34, color: white, bold: true, maxWidth: 640);
          _text(
            c,
            'Rank ${l.rank ?? '-'}${l.loftNumber == null ? '' : ', loft no. ${l.loftNumber}'}, ${l.landed} landed'
            '${continued ? ', continued' : ''}',
            _margin + 18,
            y + 98,
            24,
            color: AppColors.white90,
          );
          _text(c, 'Total time', _right - 18, y + 50, 22, color: AppColors.white90, right: true);
          _text(c, reportDuration(l.totalSeconds), _right - 18, y + 90, 34, color: white, bold: true, right: true);
          _text(c, 'Pigeon', _margin + 72, y + 149, 23, color: AppColors.sub);
          _text(c, 'Landed at', 760, y + 149, 23, color: AppColors.sub, right: true);
          _text(c, 'Flight time', _right - 18, y + 149, 23, color: AppColors.sub, right: true);
        },
      );
  final again = band(continued: true);
  return [
    band(),
    for (final d in days) ...[
      _Block(_dayRow, need: math.min(heightOf(d), 700), again: again, (c, y) {
        _box(c, Rect.fromLTRB(_margin, y, _right, y + _dayRow), AppColors.brand50);
        final landed = l.flights[d.number]?.length ?? 0;
        _text(c, 'Day ${d.number}, ${reportDate(d.date)}', _margin + 18, y + _dayRow / 2, 28, bold: true);
        _text(c, landed == 0 ? 'No pigeon landed' : '$landed landed', 760, y + _dayRow / 2, 24,
            color: AppColors.sub, right: true);
        _text(c, reportDuration(l.daySeconds[d.number]), _right - 18, y + _dayRow / 2, 28, bold: true, right: true);
      }),
      for (final (i, f) in (l.flights[d.number] ?? const <ReportFlight>[]).indexed)
        _Block(_flightRow, again: again, (c, y) {
          const middle = _flightRow / 2;
          _text(c, '${i + 1}', _margin + 18, y + middle, 24, color: AppColors.sub);
          _text(c, f.pigeon, _margin + 72, y + middle, 28, maxWidth: 400);
          _text(c, reportLanding(f.landedAt, d), 760, y + middle, 28, right: true);
          _text(c, reportDuration(f.seconds), _right - 18, y + middle, 28, right: true);
          _box(c, Rect.fromLTRB(_margin, y + _flightRow - 2, _right, y + _flightRow), AppColors.line);
        }),
    ],
  ];
}

// ── drawing ──
void _box(Canvas c, Rect place, Color color, {double radius = 0}) =>
    c.drawRRect(RRect.fromRectAndRadius(place, Radius.circular(radius)), Paint()..color = color);

/// Writes one line around the height [middle], from [x] or, when [right], up
/// to it.
void _text(
  Canvas c,
  String text,
  double x,
  double middle,
  double size, {
  Color color = AppColors.ink,
  bool bold = false,
  bool right = false,
  double maxWidth = _width - 2 * _margin,
}) {
  final painter = TextPainter(
    text: TextSpan(
      text: text.replaceAll('\n', ' '),
      style: TextStyle(color: color, fontSize: size, fontWeight: bold ? FontWeight.w700 : FontWeight.w400),
    ),
    textDirection: TextDirection.ltr,
    maxLines: 1,
    ellipsis: '…',
  )..layout(maxWidth: maxWidth);
  painter.paint(c, Offset(right ? x - painter.width : x, middle - painter.height / 2));
  painter.dispose();
}
