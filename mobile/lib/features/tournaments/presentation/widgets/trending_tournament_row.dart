import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_shadows.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../data/models/tournament_card_model.dart';
import 'tournament_phase_tag.dart';

class TrendingTournamentRow extends StatelessWidget {
  final String title;
  final String detail;
  final TournamentPhase? phase;
  final Gradient thumbGradient;
  final VoidCallback onTap;

  const TrendingTournamentRow({
    super.key,
    required this.title,
    required this.detail,
    this.phase,
    this.thumbGradient = AppColors.heroMeshSky,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.line),
        boxShadow: AppShadows.xs,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(11),
            child: Row(
              children: [
                // Thumbnail
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    gradient: thumbGradient,
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: const Center(
                    child: Icon(
                      Icons.emoji_events_rounded,
                      size: 26,
                      color: AppColors.white90,
                    ),
                  ),
                ),
                const SizedBox(width: 12),

                // Name & Info
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.bodyBold,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        detail,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.caption,
                      ),
                    ],
                  ),
                ),
                if (phase != null) ...[
                  const SizedBox(width: 10),
                  TournamentPhaseTag(phase!, onCard: true),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
