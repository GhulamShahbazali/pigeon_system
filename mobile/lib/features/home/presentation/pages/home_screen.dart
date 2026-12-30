import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/ads/screen_route.dart';
import '../../../../app/bloc/navigation_bloc.dart';
import '../../../../app/bloc/navigation_event.dart';
import '../../../../app/bloc/navigation_state.dart';
import '../../../../core/ads/google_ad_widgets.dart';
import '../../../../core/ads/ads_service.dart';
import '../../../../core/app_status/app_status_service.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/network/socket_service.dart';
import '../../../../core/local_storage/json_cache_service.dart';
import '../../../records/data/records_repository.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_shadows.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_avatar.dart';
import '../../../../core/widgets/pigeon_logo.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../home/presentation/widgets/live_now_strip.dart';
import '../../../notifications/data/unread_badges.dart';
import '../../../posts/data/posts_repository.dart';
import '../../../posts/presentation/widgets/post_card.dart';
import '../../../tournaments/data/models/tournament_card_model.dart';
import '../../../tournaments/data/tournaments_repository.dart';
import '../../../tournaments/presentation/pages/tournament_detail_screen.dart';
import '../../../tournaments/presentation/widgets/tournament_card.dart';
import '../../../tournaments/presentation/widgets/trending_tournament_row.dart';
import '../../../../core/result/result.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final TournamentsRepository _tournamentsRepo = sl<TournamentsRepository>();
  final PostsRepository _postsRepo = sl<PostsRepository>();
  final RecordsRepository _recordsRepo = sl<RecordsRepository>();
  final SocketService _socket = sl<SocketService>();
  final JsonCacheService _cache = sl<JsonCacheService>();
  final UnreadBadges _unread = sl<UnreadBadges>();
  final _appStatus = sl<AppStatusService>();
  final _ads = sl<AdsService>();

  static const int _homeTabIndex = 0;
  bool _refreshing = false;

  List<TournamentCardModel> _tournaments = [];

  /// Why the last refresh was incomplete; null when all of it worked.
  String? _error;
  List<LiveRecordPreviewModel> _liveRecords = [];
  List<PostModel> _posts = [];
  final Set<String> _likedPostIds = {};
  final Map<String, int> _postLikeCounts = {};
  final Map<String, int> _postViewCounts = {};
  final Map<String, int> _postShareCounts = {};
  bool _isLoading = true;

  void _togglePostLike(String postId) {
    final liked = _likedPostIds.contains(postId);
    setState(() {
      if (liked) {
        _likedPostIds.remove(postId);
        _postLikeCounts[postId] = (_postLikeCounts[postId] ?? 1) - 1;
      } else {
        _likedPostIds.add(postId);
        _postLikeCounts[postId] = (_postLikeCounts[postId] ?? 0) + 1;
      }
    });
    if (liked) {
      _postsRepo.unlikePost(postId);
    } else {
      _postsRepo.likePost(postId);
    }
  }

  @override
  void initState() {
    super.initState();
    _init();
    _setupRealtime();
    _postsRepo.changed.addListener(_onPostChanged);
  }

  /// I changed or deleted one of my posts, on whichever screen.
  void _onPostChanged() {
    final change = _postsRepo.changed.value;
    if (change == null || !mounted) return;
    setState(() {
      _posts = [
        for (final p in _posts)
          if (p.id != change.id) p else if (change.now case final now?) p.withContent(now),
      ];
    });
  }

  /// Stale-while-revalidate: paint last-seen cached content instantly, then
  /// refresh from the network in the background (like Facebook).
  Future<void> _init() async {
    await _loadFromCache();
    await _loadDashboardData();
  }

  /// Rebuild the per-post like/view/share maps and subscribe to live counts.
  void _applyPosts(List<PostModel> posts) {
    _posts = posts;
    _likedPostIds.clear();
    _postLikeCounts.clear();
    _postViewCounts.clear();
    _postShareCounts.clear();
    for (final p in posts) {
      if (p.isLiked) _likedPostIds.add(p.id);
      _postLikeCounts[p.id] = p.likeCount;
      _postViewCounts[p.id] = p.viewCount;
      _postShareCounts[p.id] = p.shareCount;
      _socket.subscribePostCounts(p.id);
    }
  }

  Future<void> _loadFromCache() async {
    final t = await _cache.readList('home_tournaments');
    final l = await _cache.readList('home_live');
    final p = await _cache.readList('home_posts');
    if (!mounted) return;
    setState(() {
      if (t != null) {
        _tournaments = t
            .map((e) => TournamentCardModel.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
      }
      if (l != null) {
        _liveRecords = l
            .map((e) => LiveRecordPreviewModel.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
      }
      if (p != null) {
        _applyPosts(
          p.map((e) => PostModel.fromJson(Map<String, dynamic>.from(e as Map))).toList(),
        );
      }
      // Anything cached → drop the blocking spinner so content shows immediately.
      if (t != null || l != null || p != null) _isLoading = false;
    });
  }

  @override
  void dispose() {
    _postsRepo.changed.removeListener(_onPostChanged);
    _socket.off('post.new');
    _socket.off('post.counts');
    super.dispose();
  }

  /// Live updates: new posts arrive, and like/view/share counts change without refresh.
  void _setupRealtime() {
    _socket.subscribeFeed();
    _socket.onPostNew((_) {
      if (mounted) _loadDashboardData(); // a new post landed -> refresh feed
    });
    _socket.onPostCounts((data) {
      if (!mounted || data is! Map) return;
      final id = data['post_id']?.toString();
      if (id == null) return;
      setState(() {
        if (data['like_count'] != null) _postLikeCounts[id] = (data['like_count'] as num).toInt();
        if (data['view_count'] != null) _postViewCounts[id] = (data['view_count'] as num).toInt();
        if (data['share_count'] != null) _postShareCounts[id] = (data['share_count'] as num).toInt();
      });
    });
  }

  Future<void> _loadDashboardData() async {
    if (mounted) setState(() => _refreshing = true);
    _unread.refresh();
    // Fire the requests together and await them in parallel — they are
    // independent, so there's no reason to pay the round-trips back-to-back.
    final tFuture = _tournamentsRepo.getTournaments(tab: 'all');
    final pFuture = _postsRepo.getFeed(tab: 'for_you', limit: 100);
    final lFuture = _recordsRepo.getLiveNow();
    final tResult = await tFuture;
    final pResult = await pFuture;
    final lResult = await lFuture;

    if (!mounted) return;

    // On failure (e.g. offline) we keep whatever is already shown (cache) — the
    // content never blanks out.
    final failure = [tResult, pResult, lResult].whereType<FailureResult<Object?>>().firstOrNull;
    setState(() {
      _error = failure?.message;
      if (lResult.isSuccess) {
        _liveRecords = (lResult as dynamic).data as List<LiveRecordPreviewModel>;
      }
      if (tResult.isSuccess) {
        _tournaments = (tResult as dynamic).data as List<TournamentCardModel>;
      }
      if (pResult.isSuccess) {
        _applyPosts((pResult as dynamic).data as List<PostModel>);
      }
      _isLoading = false;
      _refreshing = false;
    });

    // Persist the fresh content for the next cold start (fire-and-forget).
    if (tResult.isSuccess) {
      _cache.writeList('home_tournaments', _tournaments.map((e) => e.toJson()).toList());
    }
    if (lResult.isSuccess) {
      _cache.writeList('home_live', _liveRecords.map((e) => e.toJson()).toList());
    }
    if (pResult.isSuccess) {
      _cache.writeList('home_posts', _posts.map((e) => e.toJson()).toList());
    }
  }

  Future<void> _openTournament(String id) async {
    final deleted = await Navigator.of(context).push<bool>(
      ScreenRoute('/tournaments/detail/:id', banner: 'tournament', builder: (_) => TournamentDetailScreen(tournamentId: id)),
    );
    if (deleted == true && mounted) {
      setState(() => _tournaments = _tournaments.where((t) => t.id != id).toList());
    }
  }

  Widget _buildError(String message, AppStrings s) => Container(
        color: AppColors.danger50,
        padding: const EdgeInsetsDirectional.only(start: 20, end: 8),
        child: Row(
          children: [
            const Icon(Icons.error_outline_rounded, size: 18, color: AppColors.danger),
            const SizedBox(width: 10),
            Expanded(child: Text(message, style: AppTextStyles.caption.copyWith(color: AppColors.danger))),
            TextButton(onPressed: _loadDashboardData, child: Text(s.retry)),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return BlocListener<NavigationBloc, NavigationState>(
      // Returning to the Home tab re-pulls the dashboard so the Live-now strip
      // (and feed/tournaments) reflect what's live right now, not just startup.
      listenWhen: (prev, curr) =>
          curr.selectedIndex == _homeTabIndex && prev.selectedIndex != _homeTabIndex,
      listener: (_, __) => _loadDashboardData(),
      child: Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            // Thin top loader while refreshing in the background — content stays
            // visible underneath (Facebook-style), no full-screen spinner.
            if (_refreshing && !_isLoading)
              const LinearProgressIndicator(
                minHeight: 2,
                color: AppColors.brand,
                backgroundColor: AppColors.soft,
              )
            else
              const SizedBox.shrink(),
            if (_error != null) _buildError(_error!, s),
            Expanded(
              child: RefreshIndicator(
          color: AppColors.brand,
          onRefresh: _loadDashboardData,
          child: CustomScrollView(
            slivers: [
              // 1. Top Brand Header
              SliverToBoxAdapter(
                child: Container(
                  color: AppColors.card,
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  child: Row(
                    children: [
                      const PigeonLogo(size: 34),
                      const SizedBox(width: 10),
                      Text(
                        'PigeonFly',
                        style: AppTextStyles.screenTitle.copyWith(fontSize: 21),
                      ),
                      const Spacer(),
                      _buildIconButton(
                        icon: Icons.search_rounded,
                        onTap: () => context.push('/discovery/find-friends'),
                      ),
                      const SizedBox(width: 8),
                      _buildIconButton(
                        icon: Icons.chat_bubble_outline_rounded,
                        unread: _unread.chats,
                        onTap: () => context.push('/messages'),
                      ),
                      const SizedBox(width: 8),
                      _buildIconButton(
                        icon: Icons.notifications_none_rounded,
                        unread: _unread.notifications,
                        onTap: () => context.push('/notifications'),
                      ),
                    ],
                  ),
                ),
              ),

              // Notice set in the admin panel
              SliverToBoxAdapter(
                child: ListenableBuilder(
                  listenable: _appStatus,
                  builder: (context, _) {
                    final notice = _appStatus.info.notice;
                    if (notice == null) return const SizedBox.shrink();
                    return Container(
                      width: double.infinity,
                      color: AppColors.brand50,
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 11),
                      child: Text(notice, style: AppTextStyles.captionBold.copyWith(color: AppColors.brandDark)),
                    );
                  },
                ),
              ),

              // 2. Live Now Section
              SliverToBoxAdapter(
                child: Container(
                  color: AppColors.card,
                  padding: const EdgeInsets.only(top: 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                        child: Row(
                          children: [
                            Text('① ${s.liveNow}',
                                style: AppTextStyles.overline.copyWith(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.8)),
                            const Spacer(),
                            InkWell(
                              onTap: () {
                                context
                                    .read<NavigationBloc>()
                                    .add(const NavigationTabChangedEvent(2));
                              },
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                    vertical: 2, horizontal: 4),
                                child: Text(
                                  s.seeAll,
                                  style: AppTextStyles.caption.copyWith(
                                    color: AppColors.brand,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      LiveNowStrip(
                        records: _liveRecords,
                        isLoading: _isLoading,
                        onGoLivePressed: () => context.push('/records/create'),
                        onUserPressed: (recordId) => context.push('/records/live/$recordId'),
                      ),
                      const Divider(color: AppColors.hair, height: 1),
                    ],
                  ),
                ),
              ),

              // 3. Featured Tournament
              if (_tournaments.isNotEmpty) ...[
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
                    child: Row(
                      children: [
                        Text('② ${s.featuredTournament}',
                            style: AppTextStyles.overline.copyWith(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.8)),
                        const Spacer(),
                        InkWell(
                          onTap: () {
                            context
                                .read<NavigationBloc>()
                                .add(const NavigationTabChangedEvent(1));
                          },
                          child: Text(
                            s.exploreAll,
                            style: AppTextStyles.caption.copyWith(
                              color: AppColors.brand,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: TournamentCard(
                    title: _tournaments.first.title,
                    organizer:
                        _tournaments.first.organizer?.displayName ?? s.organizer,
                    days: _tournaments.first.daysDisplay,
                    schedule: _tournaments.first.scheduleDisplay,
                    pigeons: _tournaments.first.pigeonCount,
                    likes: _tournaments.first.likeCount,
                    views: _tournaments.first.viewCount.toString(),
                    phase: _tournaments.first.phase,
                    avatarUrl: _tournaments.first.organizer?.photoUrl,
                    coverUrl: _tournaments.first.coverUrl,
                    coverGradient: AppColors.duskMesh,
                    onOrganizerTap: () {
                      final oid = _tournaments.first.organizer?.id;
                      if (oid != null && oid.isNotEmpty) {
                        context.push('/user/$oid?name=${Uri.encodeComponent(_tournaments.first.organizer?.displayName ?? '')}');
                      }
                    },
                    onTap: () => _openTournament(_tournaments.first.id),
                  ),
                ),
              ],

              // 4. Trending Tournaments
              if (_tournaments.length > 1)
                SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 20, vertical: 10),
                        child: Row(
                          children: [
                            Text('③ ${s.trendingTournaments}',
                                style: AppTextStyles.overline.copyWith(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.8)),
                            const Spacer(),
                            InkWell(
                              onTap: () {
                                context
                                    .read<NavigationBloc>()
                                    .add(const NavigationTabChangedEvent(1));
                              },
                              child: Text(
                                s.seeAll,
                                style: AppTextStyles.caption.copyWith(
                                  color: AppColors.brand,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      ..._tournaments.skip(1).take(3).map(
                            (t) => TrendingTournamentRow(
                              title: t.title,
                              detail: '${t.daysDisplay} · ${s.pigeonsCount(t.pigeonCount)}',
                              phase: t.phase,
                              thumbGradient: AppColors.heroMeshSky,
                              onTap: () => _openTournament(t.id),
                            ),
                          ),
                    ],
                  ),
                ),

              // 5. Compose Bar
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('④ ${s.feedCommunity}',
                          style: AppTextStyles.overline.copyWith(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.8)),
                      const SizedBox(height: 10),
                      InkWell(
                        onTap: () async {
                          await context.push('/posts/create');
                          _loadDashboardData();
                        },
                        borderRadius: BorderRadius.circular(16),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 11),
                          decoration: BoxDecoration(
                            color: AppColors.card,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: AppColors.line),
                            boxShadow: AppShadows.xs,
                          ),
                          child: Row(
                            children: [
                              const AppAvatar(name: 'Me', size: 34),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  s.shareLoftHint,
                                  style: AppTextStyles.subText
                                      .copyWith(color: AppColors.mut),
                                ),
                              ),
                              const Icon(Icons.image_outlined,
                                  color: AppColors.brand, size: 20),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // 6. Posts Feed
              if (_isLoading && _posts.isEmpty)
                const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.all(32),
                    child: Center(
                      child: CircularProgressIndicator(color: AppColors.brand),
                    ),
                  ),
                )
              else if (_posts.isEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Center(
                      child: Column(
                        children: [
                          const Icon(Icons.feed_outlined,
                              color: AppColors.muted, size: 40),
                          const SizedBox(height: 8),
                          Text(s.noPostsInFeed,
                              style: AppTextStyles.caption),
                        ],
                      ),
                    ),
                  ),
                )
              else
                ListenableBuilder(
                  listenable: _ads,
                  builder: (context, _) {
                    final slots = AdSlots(_posts.length, _ads.postsGap);
                    return SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (context, index) {
                          final ad = slots.adAt(index);
                          if (ad != null) return ListAd(ads: _ads, turn: ad, big: true);
                          final post = _posts[slots.itemAt(index)];
                          return PostCard(
                            authorName: post.author.displayName,
                            avatarUrl: post.author.photoUrl,
                            timeAgo: s.timeAgoIso(post.createdAt),
                            content: post.content,
                            imageUrl: post.imageUrl,
                            likes: _postLikeCounts[post.id] ?? post.likeCount,
                            shares: _postShareCounts[post.id] ?? post.shareCount,
                            views: (_postViewCounts[post.id] ?? post.viewCount).toString(),
                            isLiked: _likedPostIds.contains(post.id),
                            onLikePressed: () => _togglePostLike(post.id),
                            onTap: () async {
                              final hidden = await context.push<bool>('/posts/detail', extra: post);
                              if (hidden == true && mounted) {
                                setState(() => _posts = _posts.where((p) => p.id != post.id).toList());
                              }
                            },
                            onAuthorTap: () => context.push(
                              '/user/${post.author.id}',
                              extra: post.author,
                            ),
                          );
                        },
                        childCount: slots.count,
                      ),
                    );
                  },
                ),

              const SliverToBoxAdapter(
                child: SizedBox(height: 32),
              ),
            ],
          ),
              ),
            ),
          ],
        ),
      ),
      ),
    );
  }

  Widget _buildIconButton({
    required IconData icon,
    ValueNotifier<int>? unread,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: AppColors.soft,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.line),
        ),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Icon(icon, size: 20, color: AppColors.ink),
            if (unread != null)
              Positioned(
                top: -2,
                right: -2,
                child: ValueListenableBuilder(
                  valueListenable: unread,
                  builder: (_, count, dot) => Visibility(visible: count > 0, child: dot!),
                  child: Container(
                    width: 7,
                    height: 7,
                    decoration: const BoxDecoration(color: AppColors.brand, shape: BoxShape.circle),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
