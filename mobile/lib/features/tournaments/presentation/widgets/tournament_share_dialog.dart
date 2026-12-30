import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_shadows.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../data/record_exporter.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/logging/app_logger.dart';

/// Exports one participant's record ([participant]) or a tournament's standings
/// ([standings]); exactly one of them is given.
class TournamentShareDialog extends StatelessWidget {
  final String title;
  final String subtitle;
  final ParticipantExportData? participant;
  final StandingsExportData? standings;

  const TournamentShareDialog({
    super.key,
    required this.title,
    required this.subtitle,
    this.participant,
    this.standings,
  }) : assert((participant == null) != (standings == null));

  static Future<void> show(
    BuildContext context, {
    required String title,
    required String subtitle,
    ParticipantExportData? participant,
    StandingsExportData? standings,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => TournamentShareDialog(
        title: title,
        subtitle: subtitle,
        participant: participant,
        standings: standings,
      ),
    );
  }

  Future<void> _export<T>(BuildContext context, T data, Future<void> Function(T) export) async {
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop();
    try {
      await export(data);
    } catch (e, stack) {
      AppLogger.error('EXPORT', 'could not create the file', e, stack);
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
          Text(title, style: AppTextStyles.h4),
          const SizedBox(height: 4),
          Text(subtitle, textAlign: TextAlign.center, style: AppTextStyles.caption.copyWith(color: AppColors.mut)),
          const SizedBox(height: 16),
          ..._options(context),
          ],
        ),
      ),
    );
  }

  List<Widget> _options(BuildContext context) {
    final s = AppStrings.of(context);
    final participant = this.participant;
    final standings = this.standings;
    final tiles = [
      if (standings != null) ...[
        _ShareOptionTile(
          icon: Icons.share_rounded,
          iconBg: AppColors.brand,
          title: s.shareStandings,
          badge: s.whatsAppAnywhere,
          onTap: () => _export(context, standings, RecordExporter.shareStandingsText),
        ),
        _ShareOptionTile(
          icon: Icons.table_chart_rounded,
          iconBg: AppColors.greenExcel,
          title: s.exportStandings,
          badge: '.xlsx',
          onTap: () => _export(context, standings, RecordExporter.shareStandingsExcel),
        ),
        _ShareOptionTile(
          icon: Icons.picture_as_pdf_rounded,
          iconBg: AppColors.danger,
          title: s.pdfReport,
          badge: '.pdf',
          onTap: () => _export(context, standings, RecordExporter.shareStandingsPdf),
        ),
      ],
      if (participant != null) ...[
        _ShareOptionTile(
          icon: Icons.table_chart_rounded,
          iconBg: AppColors.greenExcel,
          title: s.excelSheet,
          badge: '.xlsx',
          onTap: () => _export(context, participant, RecordExporter.shareExcel),
        ),
        _ShareOptionTile(
          icon: Icons.picture_as_pdf_rounded,
          iconBg: AppColors.danger,
          title: s.pdfReport,
          badge: '.pdf',
          onTap: () => _export(context, participant, RecordExporter.sharePdf),
        ),
        _ShareOptionTile(
          icon: Icons.description_rounded,
          iconBg: AppColors.brand,
          title: s.textSummary,
          badge: s.copyOrSend,
          onTap: () => _export(context, participant, RecordExporter.shareText),
        ),
        _ShareOptionTile(
          icon: Icons.image_rounded,
          iconBg: AppColors.purpleImage,
          title: s.imageCard,
          badge: '.png',
          onTap: () => _export(context, participant, RecordExporter.shareImage),
        ),
      ],
    ];
    return [
      for (final (i, tile) in tiles.indexed) ...[if (i > 0) const SizedBox(height: 10), tile],
    ];
  }
}

class _ShareOptionTile extends StatelessWidget {
  final IconData icon;
  final Color iconBg;
  final String title;
  final String badge;
  final VoidCallback onTap;

  const _ShareOptionTile({
    required this.icon,
    required this.iconBg,
    required this.title,
    required this.badge,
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
            Text(badge, style: AppTextStyles.caption.copyWith(color: AppColors.mut, fontWeight: FontWeight.w700)),
          ],
        ),
      ),
    );
  }
}
