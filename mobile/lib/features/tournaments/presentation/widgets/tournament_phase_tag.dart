import 'package:flutter/material.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../data/models/tournament_card_model.dart';

/// Live / Day break / Upcoming / Completed badge for a tournament cover.
class TournamentPhaseTag extends StatelessWidget {
  final TournamentPhase phase;

  /// On a white card rather than a cover, where a white badge would vanish.
  final bool onCard;

  const TournamentPhaseTag(this.phase, {super.key, this.onCard = false});

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final (label, background, foreground) = switch (phase) {
      TournamentPhase.live => (s.liveTag, AppColors.ok, Colors.white),
      TournamentPhase.dayBreak => (s.dayBreakTag, AppColors.amber, AppColors.ink),
      TournamentPhase.upcoming => (s.upcomingTag, AppColors.brand50, AppColors.brandDark),
      TournamentPhase.completed => (
          s.completedTag,
          onCard ? AppColors.soft : AppColors.white90,
          AppColors.ink
        ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(7)),
      child: Text(label, style: AppTextStyles.captionBold.copyWith(color: foreground)),
    );
  }
}
