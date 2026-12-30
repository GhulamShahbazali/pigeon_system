import 'dart:ui' as ui;
import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/store_link.dart';
import 'tournament_report.dart';

const _width = 1080.0;
const _margin = 56.0;

/// A chat shows a longer picture too small to read; the PDF holds everyone.
const _mostRows = 20;

typedef _Row = ({String left, String title, String note, String value, bool strong});

/// The report as one picture: the standings, or one participant's days.
Future<Uint8List> buildReportImage(TournamentReport r) async {
  final logo = await _logo();
  final loft = r.single ? r.lofts.single : null;
  final all = loft == null ? _standings(r) : _days(r, loft);
  final rows = all.take(_mostRows).toList();
  final more = all.length - rows.length;

  const top = 420.0, rowHeight = 112.0, footer = 170.0;
  final height = top + rows.length * rowHeight + (more > 0 ? 70 : 0) + footer;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawRect(Rect.fromLTWH(0, 0, _width, height), Paint()..color = AppColors.card);

  final band = const Rect.fromLTWH(0, 0, _width, top - 30);
  canvas.drawRect(band, Paint()..shader = AppColors.brandGradient.createShader(band));
  _image(canvas, logo, const Rect.fromLTWH(_margin, 48, 84, 84));
  _text(canvas, 'PigeonFly', const Offset(_margin + 106, 64), 44, AppColors.card, bold: true);
  _text(canvas, loft == null ? 'Tournament result' : 'Participant record', const Offset(_margin, 74), 30,
      AppColors.white90, right: true);
  _text(canvas, loft?.name ?? r.title, const Offset(_margin, 172), 64, AppColors.card, bold: true);
  _text(canvas, loft == null ? 'Organizer: ${r.organizer}' : r.title, const Offset(_margin, 264), 32, AppColors.white90);
  _text(
    canvas,
    loft == null
        ? '${r.dates}   ${r.lofts.length} participants'
        : 'Rank ${loft.rank ?? '-'}   Loft no. ${loft.loftNumber ?? '-'}   Total ${reportDuration(loft.totalSeconds)}',
    const Offset(_margin, 314),
    32,
    AppColors.card,
    bold: true,
  );

  var y = top;
  for (final row in rows) {
    if (row.strong) {
      canvas.drawRRect(
        RRect.fromLTRBR(_margin - 20, y - 6, _width - _margin + 20, y + rowHeight - 16, const Radius.circular(16)),
        Paint()..color = AppColors.brand50,
      );
    }
    _text(canvas, row.left, Offset(_margin, y + 22), 38, AppColors.brand, bold: true, maxWidth: 120);
    // Urdu and Hindi lines are taller than Latin ones.
    final title = _text(canvas, row.title, Offset(_margin + 130, y + 2), 38, AppColors.ink, bold: true, maxWidth: 530);
    _text(canvas, row.note, Offset(_margin + 130, y + 4 + title), 26, AppColors.sub, maxWidth: 530);
    _text(canvas, row.value, Offset(_margin, y + 22), 38, AppColors.ink, bold: true, right: true, maxWidth: 300);
    y += rowHeight;
  }
  if (more > 0) _text(canvas, 'and $more more', Offset(_margin + 130, y + 6), 30, AppColors.sub);

  final foot = height - footer + 26;
  canvas.drawRect(Rect.fromLTWH(_margin, foot, _width - 2 * _margin, 2), Paint()..color = AppColors.line);
  _text(canvas, 'Get PigeonFly on Google Play', Offset(_margin, foot + 26), 32, AppColors.ink, bold: true);
  _text(canvas, playStoreUrl.replaceFirst('https://', ''), Offset(_margin, foot + 74), 25, AppColors.brand);

  final image = await recorder.endRecording().toImage(_width.toInt(), height.ceil());
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return bytes!.buffer.asUint8List();
}

List<_Row> _standings(TournamentReport r) => [
      for (final l in r.lofts)
        (
          left: '${l.rank ?? '-'}',
          title: l.name,
          note: '${l.loftNumber == null ? '' : 'Loft no. ${l.loftNumber}   '}${l.landed} landed',
          value: reportDuration(l.totalSeconds),
          strong: l.rank == 1,
        ),
    ];

List<_Row> _days(TournamentReport r, ReportLoft l) => [
      for (final d in r.days)
        if (!r.isFuture(d)) ...[
          (
            left: 'Day ${d.number}',
            title: reportDate(d.date),
            note: '${l.flights[d.number]?.length ?? 0} landed',
            value: reportDuration(l.daySeconds[d.number]),
            strong: true,
          ),
          for (final f in l.flights[d.number] ?? const <ReportFlight>[])
            (
              left: '',
              title: f.pigeon,
              note: 'Landed ${reportLanding(f.landedAt, d)}',
              value: reportDuration(f.seconds),
              strong: false,
            ),
        ],
    ];

/// Writes one line and returns its height.
double _text(
  Canvas canvas,
  String text,
  Offset at,
  double size,
  Color color, {
  bool bold = false,
  bool right = false,
  double maxWidth = _width - 2 * _margin,
}) {
  final painter = TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(color: color, fontSize: size, fontWeight: bold ? FontWeight.w700 : FontWeight.w400),
    ),
    textDirection: TextDirection.ltr,
    maxLines: 1,
    ellipsis: '…',
  )..layout(maxWidth: maxWidth);
  painter.paint(canvas, right ? Offset(_width - at.dx - painter.width, at.dy) : at);
  return painter.height;
}

void _image(Canvas canvas, ui.Image image, Rect place) {
  canvas.save();
  canvas.clipRRect(RRect.fromRectAndRadius(place, const Radius.circular(20)));
  canvas.drawImageRect(
    image,
    Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
    place,
    Paint()..filterQuality = FilterQuality.medium,
  );
  canvas.restore();
}

Future<ui.Image> _logo() async {
  final data = await rootBundle.load('assets/icons/app_icon.png');
  final codec = await ui.instantiateImageCodec(data.buffer.asUint8List(), targetWidth: 192);
  return (await codec.getNextFrame()).image;
}
