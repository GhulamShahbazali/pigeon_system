import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_shadows.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../data/record_exporter.dart';
import '../../data/report/tournament_report.dart';
import '../../data/tournaments_repository.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/logging/app_logger.dart';

/// Shares a tournament's result, or one participant's with [participantId], as
/// a file or a message.
class TournamentShareDialog extends StatefulWidget {
  final String title;
  final String subtitle;
  final String tournamentId;
  final String? participantId;

  const TournamentShareDialog({
    super.key,
    required this.title,
    required this.subtitle,
    required this.tournamentId,
    this.participantId,
  });

  static Future<void> show(
    BuildContext context, {
    required String title,
    required String subtitle,
    required String tournamentId,
    String? participantId,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => TournamentShareDialog(
        title: title,
        subtitle: subtitle,
        tournamentId: tournamentId,
        participantId: participantId,
      ),
    );
  }

  @override
  State<TournamentShareDialog> createState() => _TournamentShareDialogState();
}

class _TournamentShareDialogState extends State<TournamentShareDialog> {
  /// The one being made; the sheet stays open until it is ready.
  ReportFormat? _making;

  Future<void> _share(ReportFormat format) async {
    if (_making != null) return;
    setState(() => _making = format);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    try {
      final report = await loadTournamentReport(
        sl<TournamentsRepository>(),
        widget.tournamentId,
        participantId: widget.participantId,
        flights: format.needsFlights(single: widget.participantId != null),
      );
      // Closed while loading: the person no longer wants it.
      if (!mounted) return;
      await shareReport(report, format);
      if (mounted) navigator.pop();
    } catch (e, stack) {
      AppLogger.error('EXPORT', 'could not create the ${format.name}', e, stack);
      if (!mounted) return;
      navigator.pop();
      messenger.showSnackBar(SnackBar(content: Text(AppStrings.current.fileNotCreated)));
    }
  }

  @override
  Widget build(BuildContext context) {
    // Clear the system navigation bar / gesture inset so the last tile is never
    // hidden behind it, and allow scrolling if the content is tall.
    final bottomInset = MediaQuery.of(context).viewPadding.bottom;
    return Container(
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.85),
      decoration: const BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.fromLTRB(20, 12, 20, 20 + bottomInset),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: AppColors.line,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          const SizedBox(height: 16),
          Text(widget.title, style: AppTextStyles.h4),
          const SizedBox(height: 4),
          Text(widget.subtitle, textAlign: TextAlign.center, style: AppTextStyles.caption.copyWith(color: AppColors.mut)),
          const SizedBox(height: 16),
          ..._options(context),
          ],
        ),
      ),
    );
  }

  List<Widget> _options(BuildContext context) {
    final s = AppStrings.of(context);
    final options = [
      (ReportFormat.pdf, Icons.picture_as_pdf_rounded, AppColors.danger, s.pdfReport, '.pdf'),
      (ReportFormat.image, Icons.image_rounded, AppColors.purpleImage, s.imageCard, '.png'),
      (ReportFormat.excel, Icons.table_chart_rounded, AppColors.greenExcel, s.excelSheet, '.xlsx'),
      (ReportFormat.text, Icons.description_rounded, AppColors.brand, s.textSummary, s.whatsAppAnywhere),
    ];
    return [
      for (final (i, (format, icon, color, title, badge)) in options.indexed) ...[
        if (i > 0) const SizedBox(height: 10),
        _ShareOptionTile(
          icon: icon,
          iconBg: color,
          title: title,
          badge: badge,
          busy: _making == format,
          onTap: () => _share(format),
        ),
      ],
    ];
  }
}

class _ShareOptionTile extends StatelessWidget {
  final IconData icon;
  final Color iconBg;
  final String title;
  final String badge;
  final bool busy;
  final VoidCallback onTap;

  const _ShareOptionTile({
    required this.icon,
    required this.iconBg,
    required this.title,
    required this.badge,
    required this.busy,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.card,
          border: Border.all(color: AppColors.line),
          borderRadius: BorderRadius.circular(14),
          boxShadow: AppShadows.xs,
        ),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: Colors.white, size: 18),
            ),
            const SizedBox(width: 14),
            Text(title, style: AppTextStyles.bodyBold),
            const Spacer(),
            if (busy)
              const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
            else
              Text(badge, style: AppTextStyles.caption.copyWith(color: AppColors.mut, fontWeight: FontWeight.w700)),
          ],
        ),
      ),
    );
  }
}
