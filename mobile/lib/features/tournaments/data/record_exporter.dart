import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../../../core/utils/store_link.dart';
import 'report/report_excel.dart';
import 'report/report_image.dart';
import 'report/report_pdf.dart';
import 'report/report_text.dart';
import 'report/tournament_report.dart';

enum ReportFormat {
  pdf,
  excel,
  image,
  text;

  /// A message about a whole tournament has day totals only.
  bool needsFlights({required bool single}) => switch (this) { pdf || excel => true, image || text => single };
}

/// Creates [report] in [format] and opens the phone's share sheet.
Future<void> shareReport(TournamentReport report, ReportFormat format) async {
  final title = report.single ? '${report.lofts.single.name}, ${report.title}' : report.title;
  if (format == ReportFormat.text) {
    await Share.share(buildReportText(report), subject: title);
    return;
  }
  final (bytes, extension) = switch (format) {
    ReportFormat.pdf => (await buildReportPdf(report), 'pdf'),
    ReportFormat.excel => (buildReportExcel(report) ?? (throw StateError('empty workbook')), 'xlsx'),
    _ => (await buildReportImage(report), 'png'),
  };
  final file = File('${(await getTemporaryDirectory()).path}/${reportFileName(title)}.$extension');
  await file.writeAsBytes(bytes);
  await Share.shareXFiles([XFile(file.path)], subject: title, text: '$title\n🕊️ PigeonFly: $playStoreUrl');
}

/// [title] in a form every phone takes as a file name, in any script.
String reportFileName(String title) {
  final name = title
      .replaceAll(RegExp(r'[\uFE00-\uFE0F]'), '') // left over from emoji
      .replaceAll(RegExp(r'[^\p{L}\p{M}\p{N}]+', unicode: true), '_')
      .replaceAll(RegExp(r'^_+|_+$'), '');
  final short = String.fromCharCodes(name.runes.take(60));
  return 'PigeonFly_${short.isEmpty ? 'result' : short}';
}
