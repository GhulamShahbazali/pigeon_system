import '../../../../core/utils/store_link.dart';
import 'tournament_report.dart';

/// The report as a message: day totals of everyone, or every landing of one
/// participant.
String buildReportText(TournamentReport r) {
  final b = StringBuffer()
    ..writeln('🏆 ${r.title}')
    ..writeln('Organizer: ${r.organizer}');
  if (r.dates.isNotEmpty) b.writeln('📅 ${r.dates}');
  b.writeln();
  if (r.lofts.isEmpty) b.writeln('No participants yet\n');
  for (final l in r.lofts) {
    final place = switch (l.rank) { 1 => '🥇', 2 => '🥈', 3 => '🥉', null => '▫️', final rank => '$rank.' };
    b.writeln('$place ${l.name}${l.loftNumber == null ? '' : ' (loft no. ${l.loftNumber})'}');
    b.writeln(l.landed == 0
        ? '    No pigeon landed yet'
        : '    Total ${reportDuration(l.totalSeconds)}, ${l.landed} landed');
    for (final d in r.days) {
      final seconds = l.daySeconds[d.number];
      if (seconds == null) continue;
      b.writeln('    Day ${d.number} (${reportDate(d.date, short: true)}): ${reportDuration(seconds)}');
      if (!r.single) continue;
      for (final f in l.flights[d.number] ?? const <ReportFlight>[]) {
        b.writeln('      • ${f.pigeon}: ${reportLanding(f.landedAt, d)}, ${reportDuration(f.seconds)}');
      }
    }
    b.writeln();
  }
  return (b
        ..writeln('🕊️ PigeonFly on Google Play:')
        ..write(playStoreUrl))
      .toString();
}
