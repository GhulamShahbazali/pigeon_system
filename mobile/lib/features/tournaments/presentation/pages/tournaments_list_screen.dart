import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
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
  // Filters: All · Upcoming (coming soon) · Ongoing (live/running) · Past (finished).
  static const List<({String label, String tab})> _segments = [
    (label: 'All', tab: 'all'),
    (label: 'Upcoming', tab: 'upcoming'),
    (label: 'Ongoing', tab: 'ongoing'),
    (label: 'Past', tab: 'past'),
  ];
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

  String get _currentTab => _segments[_selectedSegment].tab;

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

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return Scaffold(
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
          // Segment control: Ongoing / Past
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
              child: Row(
                children: [
                  for (int i = 0; i < _segments.length; i++)
                    _SegmentItem(
                      title: _segLabel(_segments[i].tab, s),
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
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.brand,
        icon: const Icon(Icons.add, color: Colors.white),
        label: Text(s.newTournament, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        onPressed: () async {
          final created = await context.push<bool>('/tournaments/create');
          if (created == true) {
            _fetchTournaments();
          }
        },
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
                _currentTab == 'upcoming'
                    ? s.noUpcomingTournaments
                    : _currentTab == 'ongoing'
                        ? s.noOngoingTournaments
                        : _currentTab == 'past'
                            ? s.noPastTournaments
                            : s.noTournaments,
                style: AppTextStyles.cardTitle,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                s.tournamentsHint,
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
      child: ListView.builder(
        padding: const EdgeInsets.symmetric(vertical: 10),
        itemCount: _tournaments.length,
        itemBuilder: (context, index) {
          final item = _tournaments[index];
          return TournamentCard(
            title: item.title,
            organizer: item.organizer?.displayName ?? s.organizer,
            days: item.daysDisplay,
            schedule: item.scheduleDisplay,
            pigeons: item.pigeonCount,
            likes: item.likeCount,
            views: item.viewCount.toString(),
            isLive: item.isLive,
            isCompleted: item.status == 'completed',
            avatarUrl: item.organizer?.photoUrl,
            coverGradient: index % 2 == 0 ? AppColors.duskMesh : AppColors.heroMeshSky,
            onOrganizerTap: () {
              final oid = item.organizer?.id;
              if (oid != null && oid.isNotEmpty) {
                context.push('/user/$oid?name=${Uri.encodeComponent(item.organizer?.displayName ?? '')}');
              }
            },
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (ctx) => TournamentDetailScreen(
                    tournamentId: item.id,
                  ),
                ),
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
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: isSelected ? AppColors.card : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          alignment: Alignment.center,
          child: Text(
            title,
            style: AppTextStyles.caption.copyWith(
              color: isSelected ? AppColors.brand : AppColors.muted,
              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}
