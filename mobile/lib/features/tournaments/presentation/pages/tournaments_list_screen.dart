import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/ads/screen_route.dart';
import '../../../../app/bloc/navigation_bloc.dart';
import '../../../../app/bloc/navigation_state.dart';
import '../../../../core/ads/google_ad_widgets.dart';
import '../../../../core/ads/ads_service.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/local_storage/json_cache_service.dart';
import '../../data/models/tournament_card_model.dart';
import '../../data/tournaments_repository.dart';
import '../widgets/tournament_card.dart';
import 'tournament_detail_screen.dart';

class TournamentsListScreen extends StatefulWidget {
  const TournamentsListScreen({super.key});

  @override
  State<TournamentsListScreen> createState() => _TournamentsListScreenState();
}

class _TournamentsListScreenState extends State<TournamentsListScreen> {
  // Everything · followed (or by someone followed) · coming soon · running · finished.
  static const _segments = ['all', 'following', 'upcoming', 'ongoing', 'past'];

  /// This screen's place in the bottom bar.
  static const _navIndex = 1;
  final _ads = sl<AdsService>();
  int _selectedSegment = 0;
  bool _isLoading = true;
  bool _refreshing = false;
  String? _errorMessage;
  List<TournamentCardModel> _tournaments = [];

  final TournamentsRepository _repository = sl<TournamentsRepository>();
  final JsonCacheService _cache = sl<JsonCacheService>();

  @override
  void initState() {
    super.initState();
    _fetchTournaments();
  }

  String get _currentTab => _segments[_selectedSegment];

  Future<void> _fetchTournaments() async {
    final tab = _currentTab;
    // Stale-while-revalidate: show this tab's cached list instantly, then refresh.
    final cached = await _cache.readList('tournaments_$tab');
    if (!mounted || tab != _currentTab) return;
    if (cached != null) {
      setState(() {
        _tournaments = cached
            .map((e) => TournamentCardModel.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
        _isLoading = false;
        _errorMessage = null;
      });
    }

    setState(() => _refreshing = true);
    final result = await _repository.getTournaments(tab: tab);
    if (!mounted || tab != _currentTab) return;

    result.when(
      success: (data) {
        setState(() {
          _tournaments = data;
          _isLoading = false;
          _refreshing = false;
          _errorMessage = null;
        });
        _cache.writeList('tournaments_$tab', data.map((e) => e.toJson()).toList());
      },
      failure: (message, code) {
        // Offline / error: keep the cached list; only surface an error when we
        // have nothing to show.
        setState(() {
          _isLoading = false;
          _refreshing = false;
          if (_tournaments.isEmpty) _errorMessage = message;
        });
      },
    );
  }

  String _segLabel(String tab, AppStrings s) {
    switch (tab) {
      case 'following':
        return s.followedTab;
      case 'upcoming':
        return s.tabUpcoming;
      case 'ongoing':
        return s.tabOngoing;
      case 'past':
        return s.tabPast;
      default:
        return s.tabAll;
    }
  }

  Future<void> _openTournament(String id) async {
    final deleted = await Navigator.of(context).push<bool>(
      ScreenRoute('/tournaments/detail/:id', banner: 'tournament', builder: (_) => TournamentDetailScreen(tournamentId: id)),
    );
    if (!mounted) return;
    if (deleted == true) {
      setState(() => _tournaments = _tournaments.where((t) => t.id != id).toList());
    } else if (_currentTab == 'following') {
      _fetchTournaments(); // it may just have been unfollowed
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return BlocListener<NavigationBloc, NavigationState>(
      // Something may have been followed or created on another tab meanwhile.
      listenWhen: (prev, curr) => curr.selectedIndex == _navIndex && prev.selectedIndex != _navIndex,
      listener: (_, __) => _fetchTournaments(),
      child: Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        title: Text(
          s.tournaments,
          style: AppTextStyles.screenTitle,
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.search_rounded, color: AppColors.ink),
            onPressed: () {
              context.push('/tournaments/search');
            },
          ),
          IconButton(
            icon: const Icon(Icons.notifications_none_rounded, color: AppColors.ink),
            onPressed: () {
              context.push('/notifications');
            },
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            color: AppColors.card,
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: AppColors.soft,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.line),
              ),
              // Each tab is as wide as its word; long languages scroll sideways.
              child: LayoutBuilder(
                builder: (context, box) => SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minWidth: box.maxWidth),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        for (int i = 0; i < _segments.length; i++)
                          _SegmentItem(
                            title: _segLabel(_segments[i], s),
                            isSelected: _selectedSegment == i,
                            onTap: () {
                              if (_selectedSegment != i) {
                                setState(() {
                                  _selectedSegment = i;
                                  _isLoading = true;
                                  _tournaments = [];
                                  _errorMessage = null;
                                });
                                _fetchTournaments();
                              }
                            },
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (_refreshing && !_isLoading)
            const LinearProgressIndicator(
              minHeight: 2,
              color: AppColors.brand,
              backgroundColor: AppColors.soft,
            ),
          Expanded(
            child: _buildBody(s),
          ),
        ],
      ),
      ),
    );
  }

  Widget _buildBody(AppStrings s) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator(color: AppColors.brand));
    }

    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline_rounded, color: AppColors.danger, size: 48),
              const SizedBox(height: 12),
              Text(_errorMessage!, textAlign: TextAlign.center, style: AppTextStyles.body),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: _fetchTournaments,
                style: ElevatedButton.styleFrom(backgroundColor: AppColors.brand),
                child: Text(s.tryAgain, style: const TextStyle(color: Colors.white)),
              ),
            ],
          ),
        ),
      );
    }

    if (_tournaments.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.emoji_events_outlined, color: AppColors.muted, size: 54),
              const SizedBox(height: 12),
              Text(
                switch (_currentTab) {
                  'following' => s.noFollowedTournaments,
                  'upcoming' => s.noUpcomingTournaments,
                  'ongoing' => s.noOngoingTournaments,
                  'past' => s.noPastTournaments,
                  _ => s.noTournaments,
                },
                style: AppTextStyles.cardTitle,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                _currentTab == 'following' ? s.followedTournamentsHint : s.tournamentsHint,
                style: AppTextStyles.caption,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      color: AppColors.brand,
      onRefresh: _fetchTournaments,
      child: ListenableBuilder(
        listenable: _ads,
        builder: (context, _) {
          final slots = AdSlots(_tournaments.length, _ads.listGap);
          return ListView.builder(
            padding: const EdgeInsets.symmetric(vertical: 10),
            itemCount: slots.count,
            itemBuilder: (context, position) {
              final ad = slots.adAt(position);
              if (ad != null) return ListAd(ads: _ads, turn: ad, big: false);
              final index = slots.itemAt(position);
              final item = _tournaments[index];
              return TournamentCard(
                title: item.title,
                organizer: item.organizer?.displayName ?? s.organizer,
                days: item.daysDisplay,
                schedule: item.scheduleDisplay,
                pigeons: item.pigeonCount,
                likes: item.likeCount,
                views: item.viewCount.toString(),
                phase: item.phase,
                avatarUrl: item.organizer?.photoUrl,
                coverUrl: item.coverUrl,
                coverGradient: index % 2 == 0 ? AppColors.duskMesh : AppColors.heroMeshSky,
                onOrganizerTap: () {
                  final oid = item.organizer?.id;
                  if (oid != null && oid.isNotEmpty) {
                    context.push('/user/$oid?name=${Uri.encodeComponent(item.organizer?.displayName ?? '')}');
                  }
                },
                onTap: () => _openTournament(item.id),
              );
            },
          );
        },
      ),
    );
  }
}

class _SegmentItem extends StatelessWidget {
  final String title;
  final bool isSelected;
  final VoidCallback onTap;

  const _SegmentItem({
    required this.title,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.card : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          title,
          style: AppTextStyles.caption.copyWith(
            color: isSelected ? AppColors.brand : AppColors.muted,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}
