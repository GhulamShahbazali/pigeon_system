import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import '../../../../core/ads/screen_route.dart';
import '../../../../app/bloc/navigation_bloc.dart';
import '../../../../app/bloc/navigation_state.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/network/socket_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../posts/data/posts_repository.dart';
import '../../../records/data/records_repository.dart';
import '../../../records/presentation/pages/live_record_screen.dart';
import '../../../tournaments/data/models/tournament_card_model.dart';
import '../../../tournaments/data/tournaments_repository.dart';
import '../../data/user_repository.dart';
import '../widgets/profile_view.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  static const int _profileTabIndex = 3;

  final UserRepository _userRepo = sl<UserRepository>();
  final TournamentsRepository _tournamentsRepo = sl<TournamentsRepository>();
  final RecordsRepository _recordsRepo = sl<RecordsRepository>();
  final PostsRepository _postsRepo = sl<PostsRepository>();
  final SocketService _socket = sl<SocketService>();

  UserProfileModel? _profile;
  List<TournamentCardModel>? _tournaments;
  List<PostModel>? _posts;
  List<PersonalRecordModel>? _records;
  bool _isLoading = true;
  bool _refreshing = false;

  @override
  void initState() {
    super.initState();
    _loadProfile();
    // Live refresh: a follow (and other user-room events) arrive on the already
    // connected socket; re-pull the stats so Followers/Following update in real
    // time while this screen is visible. (Silent → no full-screen spinner.)
    _socket.onNotification(_onRealtimeEvent);
  }

  @override
  void dispose() {
    _socket.off('notification.new');
    super.dispose();
  }

  void _onRealtimeEvent(dynamic _) {
    if (mounted) _loadProfile(silent: true);
  }

  /// [silent] = refresh in place without spinners (live socket updates, tab
  /// re-focus, coming back from another screen). A failed request keeps whatever
  /// was already on screen.
  Future<void> _loadProfile({bool silent = false}) async {
    if (_refreshing) return;
    _refreshing = true;
    if (!silent && mounted) setState(() => _isLoading = true);

    try {
      final tFuture = _tournamentsRepo.getTournaments(tab: 'mine');
      final rFuture = _recordsRepo.getMyRecords();
      final profile = (await _userRepo.getMyProfile()).dataOrNull ?? _profile;
      if (mounted) setState(() => _profile = profile);

      final posts = profile == null ? null : (await _postsRepo.getUserPosts(profile.id)).dataOrNull;
      final tournaments = (await tFuture).dataOrNull;
      final records = (await rFuture).dataOrNull;
      if (!mounted) return;
      setState(() {
        _tournaments = tournaments ?? _tournaments;
        _posts = posts ?? _posts;
        _records = records ?? _records;
      });
    } finally {
      _refreshing = false;
      if (mounted) setState(() => _isLoading = false);
    }
  }

  /// Open a route, then refresh: the user may have created or edited something.
  Future<void> _open(String route, {Object? extra}) async {
    await context.push(route, extra: extra);
    if (mounted) _loadProfile(silent: true);
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final p = _profile;

    return BlocListener<NavigationBloc, NavigationState>(
      // Re-pull stats each time the Profile tab is focused. IndexedStack keeps this
      // screen alive, so initState alone never refreshes on a tab switch.
      listenWhen: (prev, curr) =>
          curr.selectedIndex == _profileTabIndex && prev.selectedIndex != _profileTabIndex,
      listener: (_, __) => _loadProfile(silent: true),
      child: ProfileView(
        name: p?.displayName ?? s.flyer,
        username: p?.username ?? '',
        location: p?.city ?? '',
        photoUrl: p?.photoUrl,
        following: p?.followingCount ?? 0,
        followers: p?.followerCount ?? 0,
        loading: _isLoading,
        leading: IconButton(
          tooltip: s.findFriends,
          icon: const Icon(Icons.person_add_alt_rounded, color: AppColors.ink2),
          onPressed: () => _open('/discovery/find-friends'),
        ),
        trailing: IconButton(
          tooltip: s.settings,
          icon: const Icon(Icons.settings_outlined, color: AppColors.ink2),
          onPressed: () => _open('/settings'),
        ),
        actions: [
          Expanded(
            child: ProfileActionButton(label: s.editProfile, onTap: () => _open('/settings/edit-profile')),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: ProfileActionButton(
              label: s.shareProfile,
              onTap: p == null ? null : () => Share.share(s.shareProfileText(p.displayName, p.username)),
            ),
          ),
        ],
        onEditPhoto: () => _open('/settings/edit-profile'),
        tournaments: _tournaments,
        posts: _posts,
        showRecords: true,
        records: _records,
        onRefresh: _loadProfile,
        onTournamentTap: (t) => _open('/tournaments/detail/${t.id}?isOwner=true'),
        onPostTap: (post) => _open('/posts/detail', extra: post),
        onRecordTap: (r) async {
          await Navigator.of(context).push(ScreenRoute(
            '/records/live/:id',
            banner: 'live_record',
            builder: (_) => LiveRecordScreen(recordId: r.id, isOwner: true, loftName: s.myRecord),
          ));
          if (mounted) _loadProfile(silent: true);
        },
        onFollowedTournaments: () => _open('/profile/tournaments'),
        onCreateTournament: () => _open('/tournaments/create'),
        onCreatePost: () => _open('/posts/create'),
        onCreateRecord: () => _open('/records/create'),
      ),
    );
  }
}
