import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import '../../../../core/ads/screen_route.dart';
import '../../../../core/widgets/options_sheet.dart';
import '../../../../core/widgets/report.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../chat/presentation/pages/chat_screen.dart';
import '../../../posts/data/posts_repository.dart';
import '../../../tournaments/data/models/tournament_card_model.dart';
import '../../../tournaments/data/tournaments_repository.dart';
import '../../data/user_repository.dart';
import '../widgets/profile_view.dart';

class OtherUserProfileScreen extends StatefulWidget {
  final String userId;
  final String? initialName;
  final String? initialPhotoUrl;

  const OtherUserProfileScreen({
    super.key,
    required this.userId,
    this.initialName,
    this.initialPhotoUrl,
  });

  @override
  State<OtherUserProfileScreen> createState() => _OtherUserProfileScreenState();
}

class _OtherUserProfileScreenState extends State<OtherUserProfileScreen> {
  final UserRepository _repo = sl<UserRepository>();
  final TournamentsRepository _tournamentsRepo = sl<TournamentsRepository>();
  final PostsRepository _postsRepo = sl<PostsRepository>();
  UserProfileModel? _profile;
  List<TournamentCardModel>? _tournaments;
  List<PostModel>? _posts;
  bool _loading = true;
  bool _isFollowing = false;
  bool _followBusy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (mounted && !_loading) setState(() => _loading = true);
    final tFuture = _tournamentsRepo.getUserTournaments(widget.userId);
    final pFuture = _postsRepo.getUserPosts(widget.userId);
    final profile = (await _repo.getUserProfile(widget.userId)).dataOrNull;
    if (mounted && profile != null) {
      setState(() {
        _profile = profile;
        _isFollowing = profile.isFollowing;
      });
    }
    final tournaments = (await tFuture).dataOrNull;
    final posts = (await pFuture).dataOrNull;
    if (!mounted) return;
    setState(() {
      _tournaments = tournaments ?? _tournaments;
      _posts = posts ?? _posts;
      _loading = false;
    });
  }

  Future<void> _toggleFollow() async {
    if (_followBusy) return;
    final was = _isFollowing;
    setState(() {
      _isFollowing = !was;
      _followBusy = true;
    });
    final r = was ? await _repo.unfollow(widget.userId) : await _repo.follow(widget.userId);
    if (!mounted) return;
    setState(() {
      if (r.isFailure) _isFollowing = was; // revert on failure
      _followBusy = false;
    });
  }

  Future<void> _openOptions() async {
    final wantsReport = await showOptionsSheet<bool>(context, [
      (true, Icons.flag_outlined, AppStrings.current.reportAccount, true),
    ]);
    if (wantsReport == true && mounted) await report(context, ReportTarget.user, widget.userId);
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final p = _profile;
    final name = p?.displayName ?? widget.initialName ?? s.flyer;
    final photo = p?.photoUrl ?? widget.initialPhotoUrl;

    return Scaffold(
      backgroundColor: AppColors.card,
      body: ProfileView(
        name: name,
        username: p?.username ?? '',
        location: p?.city ?? '',
        photoUrl: photo,
        isOnline: p?.isOnline ?? false,
        following: p?.followingCount ?? 0,
        followers: p?.followerCount ?? 0,
        loading: _loading,
        leading: IconButton(
          tooltip: MaterialLocalizations.of(context).backButtonTooltip,
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: AppColors.ink2, size: 20),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        actions: [
          Expanded(
            child: ProfileActionButton(
              label: _isFollowing ? s.following : s.follow,
              filled: !_isFollowing,
              onTap: _toggleFollow,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: ProfileActionButton(
              label: s.messageAction,
              onTap: () => Navigator.of(context).push(ScreenRoute(
                '/messages/chat/:name',
                banner: 'chat',
                builder: (_) => ChatScreen(
                  contactName: name,
                  otherUserId: widget.userId,
                  contactPhotoUrl: photo,
                  isOnline: p?.isOnline ?? false,
                ),
              )),
            ),
          ),
          const SizedBox(width: 8),
          ProfileActionButton(
            icon: Icons.share_outlined,
            onTap: p == null ? null : () => Share.share(s.shareProfileText(p.displayName, p.username)),
          ),
          const SizedBox(width: 8),
          ProfileActionButton(
            icon: Icons.more_horiz_rounded,
            onTap: _openOptions,
          ),
        ],
        tournaments: _tournaments,
        posts: _posts,
        onRefresh: _load,
        onTournamentTap: (t) => context.push('/tournaments/detail/${t.id}'),
        onPostTap: (post) => context.push('/posts/detail', extra: post),
      ),
    );
  }
}
