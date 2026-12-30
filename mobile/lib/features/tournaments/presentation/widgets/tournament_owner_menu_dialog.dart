import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_shadows.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/localization/app_strings.dart';

class TournamentOwnerMenuDialog extends StatelessWidget {
  final VoidCallback? onEdit;
  final VoidCallback? onAddParticipant;
  final VoidCallback? onManageParticipants;
  final VoidCallback? onShare;
  final VoidCallback? onDelete;

  const TournamentOwnerMenuDialog({
    super.key,
    this.onEdit,
    this.onAddParticipant,
    this.onManageParticipants,
    this.onShare,
    this.onDelete,
  });

  static Future<void> show(
    BuildContext context, {
    VoidCallback? onEdit,
    VoidCallback? onAddParticipant,
    VoidCallback? onManageParticipants,
    VoidCallback? onShare,
    VoidCallback? onDelete,
  }) {
    return showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => TournamentOwnerMenuDialog(
        onEdit: onEdit,
        onAddParticipant: onAddParticipant,
        onManageParticipants: onManageParticipants,
        onShare: onShare,
        onDelete: onDelete,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.fromLTRB(20, 12, 20, 24 + MediaQuery.of(context).viewPadding.bottom),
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
          _MenuTile(
            icon: Icons.edit_outlined,
            title: s.editTournament,
            onTap: () {
              Navigator.of(context).pop();
              onEdit?.call();
            },
          ),
          const SizedBox(height: 10),
          _MenuTile(
            icon: Icons.person_add_alt_1_outlined,
            title: s.addParticipant,
            onTap: () {
              Navigator.of(context).pop();
              onAddParticipant?.call();
            },
          ),
          const SizedBox(height: 10),
          _MenuTile(
            icon: Icons.people_outline_rounded,
            title: s.manageParticipants,
            onTap: () {
              Navigator.of(context).pop();
              onManageParticipants?.call();
            },
          ),
          const SizedBox(height: 10),
          _MenuTile(
            icon: Icons.share_outlined,
            title: s.share,
            onTap: () {
              Navigator.of(context).pop();
              onShare?.call();
            },
          ),
          const SizedBox(height: 10),
          _MenuTile(
            icon: Icons.delete_outline_rounded,
            title: s.deleteTournament,
            isDanger: true,
            onTap: () {
              Navigator.of(context).pop();
              onDelete?.call();
            },
          ),
        ],
      ),
    );
  }
}

class _MenuTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final bool isDanger;
  final VoidCallback onTap;

  const _MenuTile({
    required this.icon,
    required this.title,
    this.isDanger = false,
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
                color: isDanger ? AppColors.danger50 : AppColors.soft,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: isDanger ? AppColors.danger : AppColors.ink2, size: 18),
            ),
            const SizedBox(width: 14),
            Text(
              title,
              style: AppTextStyles.bodyBold.copyWith(
                color: isDanger ? AppColors.danger : AppColors.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
