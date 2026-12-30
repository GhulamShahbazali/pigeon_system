import 'package:flutter/material.dart';
import '../di/injection_container.dart';
import '../localization/app_strings.dart';
import '../network/api_client.dart';
import '../result/result.dart';
import 'options_sheet.dart';

/// What can be reported, as the server names it.
enum ReportTarget { post, tournament, user, message }

/// The reasons the server accepts, with their labels.
Map<String, String> reportReasons(ReportTarget target, AppStrings s) => {
      'betting': s.reasonBetting,
      if (target == ReportTarget.tournament || target == ReportTarget.user) 'cheating': s.reasonCheating,
      'abuse': s.reasonAbuse,
      'inappropriate': s.reasonInappropriate,
      'spam': s.reasonSpam,
      'other': s.reasonOther,
    };

/// Asks why, sends the report and says thanks.
Future<void> report(BuildContext context, ReportTarget target, String id) async {
  final s = AppStrings.current;
  final messenger = ScaffoldMessenger.of(context);
  final reason = await showOptionsSheet<String>(context, [
    for (final r in reportReasons(target, s).entries) (r.key, Icons.flag_outlined, r.value, false),
  ]);
  if (reason == null) return;
  final result = await sl<ApiClient>().post<void>(
    '/reports',
    data: {'target_type': target.name, 'target_id': id, 'reason': reason},
  );
  messenger.showSnackBar(SnackBar(
    content: Text(switch (result) {
      Success() => s.reported,
      FailureResult(:final message) => message,
    }),
  ));
}
