import 'package:flutter/material.dart';
import '../../../../config/env/app_env.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_shadows.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_avatar.dart';
import '../../../../core/widgets/pigeon_watermark.dart';
import '../../../../core/logging/app_logger.dart';

/// A feed post, styled as a sibling of [TournamentCard]: cover with the text
/// over it, then a details row and a stats row.
class PostCard extends StatelessWidget {
  final String authorName;
  final String? avatarUrl;
  final String timeAgo;
  final String content;
  final String? imageUrl;
  final int likes;
  final int shares;
  final String views;
  final bool isLiked;
  final VoidCallback onLikePressed;
  final VoidCallback? onTap;
  final VoidCallback? onAuthorTap;

  const PostCard({
    super.key,
    required this.authorName,
    this.avatarUrl,
    required this.timeAgo,
    required this.content,
    this.imageUrl,
    required this.likes,
    required this.shares,
    required this.views,
    this.isLiked = false,
    required this.onLikePressed,
    this.onTap,
    this.onAuthorTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 7),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.line),
        boxShadow: AppShadows.sm,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(21)),
                child: _buildCover(context),
              ),
              Padding(padding: const EdgeInsets.all(14), child: _buildDetails(context)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCover(BuildContext context) {
    final s = AppStrings.of(context);
    final url = AppEnv.resolveMediaUrl(imageUrl);
    final hasImage = url != null && url.isNotEmpty;
    const watermark = Align(
      alignment: Alignment.bottomRight,
      child: PigeonWatermark(width: 140, height: 140, color: Color(0x24FFFFFF)),
    );

    return Container(
      // A photo gets more room than the plain gradient cover.
      height: hasImage ? 210 : 140,
      width: double.infinity,
      decoration: const BoxDecoration(gradient: AppColors.heroMeshSky),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (hasImage)
            Image.network(url, fit: BoxFit.cover, errorBuilder: (_, e, __) {
              AppLogger.image(url, e);
              return watermark;
            })
          else
            watermark,
          if (hasImage)
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: [0.4, 1],
                  colors: [Colors.transparent, Color(0xC7050810)],
                ),
              ),
            ),
          PositionedDirectional(
            start: 14,
            end: 14,
            bottom: 14,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (content.trim().isNotEmpty) ...[
                  Text(
                    content.trim(),
                    maxLines: hasImage ? 2 : 3,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.cardTitle.copyWith(color: Colors.white, fontSize: 17, height: 1.3),
                  ),
                  const SizedBox(height: 3),
                ],
                Text(
                  '${s.byAuthor} $authorName',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.caption.copyWith(color: AppColors.white90, fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetails(BuildContext context) {
    final s = AppStrings.of(context);
    final detail = AppTextStyles.caption.copyWith(color: AppColors.sub, fontWeight: FontWeight.w600);
    final stat = AppTextStyles.bodyBold.copyWith(fontSize: 13);
    return Column(
      children: [
        Row(
          children: [
            if (timeAgo.isNotEmpty) ...[
              const Icon(Icons.schedule_rounded, size: 14, color: AppColors.sub),
              const SizedBox(width: 5),
              Text(timeAgo, style: detail),
              const SizedBox(width: 6),
              const Icon(Icons.circle, size: 3, color: AppColors.mut),
              const SizedBox(width: 6),
            ],
            const Icon(Icons.public_rounded, size: 14, color: AppColors.sub),
            const SizedBox(width: 5),
            Text(s.publicLabel, style: detail),
          ],
        ),
        const SizedBox(height: 12),
        const Divider(color: AppColors.hair, height: 1),
        const SizedBox(height: 4),
        Row(
          children: [
            InkWell(
              onTap: onLikePressed,
              borderRadius: BorderRadius.circular(10),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: [
                    Icon(
                      isLiked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                      size: 17,
                      color: isLiked ? AppColors.danger : AppColors.sub,
                    ),
                    const SizedBox(width: 5),
                    Text('$likes', style: stat),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 16),
            const Icon(Icons.remove_red_eye_outlined, size: 16, color: AppColors.sub),
            const SizedBox(width: 5),
            Text(views, style: stat.copyWith(color: AppColors.sub)),
            const Spacer(),
            const Icon(Icons.share_outlined, size: 17, color: AppColors.sub),
            const SizedBox(width: 5),
            Text('$shares', style: stat.copyWith(color: AppColors.sub)),
            const SizedBox(width: 14),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onAuthorTap,
              child: AppAvatar(text: authorName, imageUrl: avatarUrl, size: 28),
            ),
          ],
        ),
      ],
    );
  }
}
