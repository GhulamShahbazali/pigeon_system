import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_shadows.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/localization/app_strings.dart';

enum PostOption { hide, follow, unfollow, share, report }

/// The reasons the server accepts, with their labels.
Map<String, String> _reportReasons(AppStrings s) => {
      'spam': s.reasonSpam,
      'abuse': s.reasonAbuse,
      'inappropriate': s.reasonInappropriate,
      'other': s.reasonOther,
    };

/// What the viewer wants to do with a post. Null when dismissed.
Future<PostOption?> showPostOptions(
  BuildContext context, {
  required String authorName,
  required bool isMine,
  required bool isFollowing,
}) =>
    _showSheet<PostOption>(context, [
      if (!isMine) (PostOption.hide, Icons.visibility_off_outlined, AppStrings.current.hidePost, false),
      if (!isMine)
        isFollowing
            ? (PostOption.unfollow, Icons.person_remove_outlined, AppStrings.current.unfollowName(authorName), false)
            : (PostOption.follow, Icons.person_add_alt_1_outlined, AppStrings.current.followName(authorName), false),
      (PostOption.share, Icons.share_outlined, AppStrings.current.sharePost, false),
      if (!isMine) (PostOption.report, Icons.flag_outlined, AppStrings.current.reportPost, true),
    ]);

/// Why the viewer is reporting a post. Null when dismissed.
Future<String?> showReportReasons(BuildContext context) => _showSheet<String>(context, [
      for (final reason in _reportReasons(AppStrings.current).entries)
        (reason.key, Icons.flag_outlined, reason.value, false),
    ]);

Future<T?> _showSheet<T>(BuildContext context, List<(T, IconData, String, bool isDanger)> options) {
  return showModalBottomSheet<T>(
    context: context,
    backgroundColor: Colors.transparent,
    builder: (ctx) => Container(
      decoration: const BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.fromLTRB(20, 12, 20, 24 + MediaQuery.of(ctx).viewPadding.bottom),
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
          const SizedBox(height: 6),
          for (final (value, icon, title, isDanger) in options) ...[
            const SizedBox(height: 10),
            _OptionItem(
              icon: icon,
              title: title,
              isDanger: isDanger,
              onTap: () => Navigator.of(ctx).pop(value),
            ),
          ],
        ],
      ),
    ),
  );
}

class _OptionItem extends StatelessWidget {
  final IconData icon;
  final String title;
  final bool isDanger;
  final VoidCallback onTap;

  const _OptionItem({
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
