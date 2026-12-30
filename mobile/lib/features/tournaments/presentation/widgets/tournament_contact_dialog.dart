import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_shadows.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/contact_launcher.dart';
import '../../../../core/localization/app_strings.dart';

class TournamentContactDialog extends StatelessWidget {
  final String name;

  /// What this person is in the tournament, e.g. "Organizer".
  final String role;
  final String phoneNumber;

  const TournamentContactDialog({
    super.key,
    required this.name,
    required this.role,
    required this.phoneNumber,
  });

  static Future<void> show(
    BuildContext context, {
    required String name,
    required String role,
    required String phoneNumber,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => TournamentContactDialog(name: name, role: role, phoneNumber: phoneNumber),
    );
  }

  Future<void> _open(BuildContext context, Future<bool> Function(String phone) launch) async {
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop();
    if (!await launch(phoneNumber)) {
      messenger.showSnackBar(SnackBar(content: Text(AppStrings.current.couldNotOpen(phoneNumber))));
    }
  }

  Future<void> _copy(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop();
    await Clipboard.setData(ClipboardData(text: phoneNumber));
    messenger.showSnackBar(SnackBar(content: Text(AppStrings.current.numberCopied)));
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
          CircleAvatar(
            radius: 24,
            backgroundColor: AppColors.brand,
            child: Text(
              name.isNotEmpty ? name[0] : '?',
              style: AppTextStyles.h3.copyWith(color: Colors.white),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(child: Text(name, style: AppTextStyles.h4, overflow: TextOverflow.ellipsis)),
              Text(' · $role', style: AppTextStyles.caption.copyWith(color: AppColors.mut, fontWeight: FontWeight.w600)),
            ],
          ),
          const SizedBox(height: 4),
          Text(phoneNumber, style: AppTextStyles.h2.copyWith(color: AppColors.ink)),
          const SizedBox(height: 20),
          _OptionTile(
            icon: Icons.chat_bubble_outline_rounded,
            iconBg: AppColors.whatsApp,
            title: 'WhatsApp',
            onTap: () => _open(context, openWhatsApp),
          ),
          const SizedBox(height: 10),
          _OptionTile(
            icon: Icons.phone_rounded,
            iconBg: AppColors.brand,
            title: s.call,
            trailing: s.dialPad,
            onTap: () => _open(context, openDialer),
          ),
          const SizedBox(height: 10),
          _OptionTile(
            icon: Icons.copy_rounded,
            iconBg: AppColors.soft,
            iconColor: AppColors.ink2,
            title: s.copyNumber,
            onTap: () => _copy(context),
          ),
        ],
      ),
    );
  }
}

class _OptionTile extends StatelessWidget {
  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String title;
  final String? trailing;
  final VoidCallback onTap;

  const _OptionTile({
    required this.icon,
    required this.iconBg,
    this.iconColor = Colors.white,
    required this.title,
    this.trailing,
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
              child: Icon(icon, color: iconColor, size: 18),
            ),
            const SizedBox(width: 14),
            Text(title, style: AppTextStyles.bodyBold),
            if (trailing != null) ...[
              const Spacer(),
              Text(trailing!, style: AppTextStyles.caption.copyWith(color: AppColors.mut, fontWeight: FontWeight.w600)),
            ],
          ],
        ),
      ),
    );
  }
}
