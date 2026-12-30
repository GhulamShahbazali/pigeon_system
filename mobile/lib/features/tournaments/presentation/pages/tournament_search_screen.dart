import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/search_page.dart';
import '../../data/models/tournament_card_model.dart';
import '../../data/tournaments_repository.dart';
import '../widgets/tournament_card.dart';

/// Finds tournaments by title or organizer, narrowed by the same four filters
/// as the Tournaments tab.
class TournamentSearchScreen extends StatefulWidget {
  const TournamentSearchScreen({super.key});

  @override
  State<TournamentSearchScreen> createState() => _TournamentSearchScreenState();
}

class _TournamentSearchScreenState extends State<TournamentSearchScreen> {
  final TournamentsRepository _repo = sl<TournamentsRepository>();
  String _tab = 'all';

  bool _inTab(TournamentCardModel t) => switch (_tab) {
        'upcoming' => t.phase == TournamentPhase.upcoming,
        'ongoing' => t.phase == TournamentPhase.live || t.phase == TournamentPhase.dayBreak,
        'past' => t.phase == TournamentPhase.completed,
        _ => true,
      };

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final tabs = {'all': s.tabAll, 'upcoming': s.tabUpcoming, 'ongoing': s.tabOngoing, 'past': s.tabPast};
    return SearchPage<List<TournamentCardModel>>(
      title: s.searchTitle,
      hint: s.searchTournamentsHint,
      filterKey: _tab,
      filters: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
        child: Row(
          children: [
            for (final tab in tabs.entries)
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 8),
                child: ChoiceChip(
                  label: Text(tab.value),
                  selected: _tab == tab.key,
                  onSelected: (_) => setState(() => _tab = tab.key),
                  showCheckmark: false,
                  backgroundColor: AppColors.soft,
                  selectedColor: AppColors.brand,
                  side: BorderSide(color: _tab == tab.key ? AppColors.brand : AppColors.line),
                  shape: const StadiumBorder(),
                  labelStyle: AppTextStyles.captionBold.copyWith(color: _tab == tab.key ? Colors.white : AppColors.ink2),
                ),
              ),
          ],
        ),
      ),
      load: (q) => q.isEmpty ? _repo.getTournaments(tab: _tab) : _repo.searchTournaments(q),
      builder: (context, query, data) {
        // The server filters the plain list; search results are filtered here.
        final results = query.isEmpty ? data : data.where(_inTab).toList();
        if (results.isEmpty) return SearchEmpty(s.noTournaments);
        return ListView.builder(
          padding: const EdgeInsets.symmetric(vertical: 8),
          itemCount: results.length,
          itemBuilder: (context, i) {
            final t = results[i];
            final organizer = t.organizer;
            return TournamentCard(
              title: t.title,
              organizer: organizer?.displayName ?? s.organizer,
              days: t.daysDisplay,
              schedule: t.scheduleDisplay,
              pigeons: t.pigeonCount,
              likes: t.likeCount,
              views: t.viewCount.toString(),
              phase: t.phase,
              avatarUrl: organizer?.photoUrl,
              coverUrl: t.coverUrl,
              coverGradient: i.isEven ? AppColors.duskMesh : AppColors.heroMeshSky,
              onOrganizerTap: () {
                if (organizer != null && organizer.id.isNotEmpty) context.push('/user/${organizer.id}');
              },
              onTap: () => context.push('/tournaments/detail/${t.id}'),
            );
          },
        );
      },
    );
  }
}
