import '../../../../core/utils/store_link.dart';
import 'tournament_report.dart';

/// WhatsApp cuts a longer message off.
const _longest = 60000;

/// The report as a message, with WhatsApp's marks for *bold* and _slanted_:
/// the standings, then every landing day by day.
String buildReportText(TournamentReport r) {
  final whole = _write(r, landings: true);
  return whole.length <= _longest ? whole : _write(r, landings: false);
}

String _write(TournamentReport r, {required bool landings}) {
  final b = StringBuffer()
    ..writeln('🕊️ *PigeonFly* ${r.single ? 'participant record' : 'tournament result'}')
    ..writeln()
    ..writeln('🏆 *${r.title.trim()}*');
  if (r.organizer.isNotEmpty) b.writeln('Organizer: ${r.organizer}');
  if (r.dates.isNotEmpty) b.writeln('📅 ${r.dates}');
  b.writeln([
    if (r.flyTime case final time?) 'Release ${reportTime(time)}',
    if (r.endTime case final time?) 'closing ${reportTime(time)}',
    '${r.pigeonCount} pigeons per loft',
  ].join(', '));
  if (r.leader case final leader? when !r.single) {
    b.writeln('${r.completed ? 'Winner' : 'Leading now'}: *${leader.name.trim()}* ${reportDuration(leader.totalSeconds)}');
  }
  b.writeln();
  if (r.lofts.isEmpty) b.writeln('No participants yet\n');

  if (!r.single && r.lofts.isNotEmpty) {
    b.writeln('*STANDINGS*');
    for (final l in r.lofts) {
      b.writeln('${_place(l)} *${l.name.trim()}*${_loft(l)}: ${_result(l)}');
    }
    b.writeln();
    if (r.leader != null) b.writeln('*DAY BY DAY*\n');
  }
  for (final l in r.lofts) {
    if (l.landed == 0 && !r.single) continue;
    b.writeln('${_place(l)} *${l.name.trim()}*${_loft(l)}: ${_result(l)}');
    for (final d in r.days) {
      if (r.isFuture(d)) continue;
      b.writeln('_Day ${d.number}, ${reportDate(d.date, short: true)}: ${reportDuration(l.daySeconds[d.number])}_');
      if (!landings) continue;
      for (final (i, f) in (l.flights[d.number] ?? const <ReportFlight>[]).indexed) {
        b.writeln('   ${i + 1}. ${f.pigeon}, ${reportLanding(f.landedAt, d)}, ${reportDuration(f.seconds)}');
      }
    }
    b.writeln();
  }
  return (b
        ..writeln('📲 *Get PigeonFly on Google Play*')
        ..write(playStoreUrl))
      .toString();
}

String _place(ReportLoft l) =>
    switch (l.rank) { 1 => '🥇', 2 => '🥈', 3 => '🥉', null => '▫️', final rank => '$rank.' };

String _loft(ReportLoft l) => l.loftNumber == null ? '' : ' (loft ${l.loftNumber})';

String _result(ReportLoft l) =>
    l.landed == 0 ? 'no pigeon landed yet' : '${reportDuration(l.totalSeconds)}, ${l.landed} landed';
