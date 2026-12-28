import 'package:flutter/material.dart';
import '../../../../config/env/app_env.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_avatar.dart';
import '../../../../core/widgets/pigeon_watermark.dart';
import '../../../posts/data/posts_repository.dart';
import '../../../records/data/records_repository.dart';
import '../../../tournaments/data/models/tournament_card_model.dart';

/// 1234 → "1.2K", 2500000 → "2.5M".
String compactCount(int n) {
  String short(double v, String unit) {
    final s = v >= 100 ? v.toStringAsFixed(0) : v.toStringAsFixed(1);
    return '${s.endsWith('.0') ? s.substring(0, s.length - 2) : s}$unit';
  }

  if (n >= 999500) return short(n / 1000000, 'M');
  if (n >= 1000) return short(n / 1000, 'K');
  return '$n';
}

/// The profile layout shared by my own profile and other people's: centred
/// identity, stats and actions, then pinned tabs that swap content in place.
/// Purely presentational — the screens load the data and handle navigation.
///
/// A null list means "not loaded": a spinner while [loading], else a retry.
class ProfileView extends StatelessWidget {
  final String name;
  final String username;
  final String location;
  final String? photoUrl;
  final bool isOnline;
  final int following;
  final int followers;
  final bool loading;

  final Widget leading;
  final Widget? trailing;
  final List<Widget> actions;

  final List<TournamentCardModel>? tournaments;
  final List<PostModel>? posts;

  /// Records can be private, so only the owner's own profile has this tab.
  final bool showRecords;
  final List<PersonalRecordModel>? records;

  final Future<void> Function() onRefresh;
  final VoidCallback? onEditPhoto;
  final void Function(TournamentCardModel) onTournamentTap;
  final void Function(PostModel) onPostTap;
  final void Function(PersonalRecordModel)? onRecordTap;

  /// My own profile only: the way to tournaments I follow.
  final VoidCallback? onFollowedTournaments;

  /// Shown as buttons in empty tabs; null on other people's profiles.
  final VoidCallback? onCreateTournament;
  final VoidCallback? onCreatePost;
  final VoidCallback? onCreateRecord;

  const ProfileView({
    super.key,
    required this.name,
    required this.username,
    required this.location,
    this.photoUrl,
    this.isOnline = false,
    required this.following,
    required this.followers,
    required this.loading,
    required this.leading,
    this.trailing,
    required this.actions,
    required this.tournaments,
    required this.posts,
    this.showRecords = false,
    this.records,
    required this.onRefresh,
    this.onEditPhoto,
    required this.onTournamentTap,
    required this.onPostTap,
    this.onRecordTap,
    this.onFollowedTournaments,
    this.onCreateTournament,
    this.onCreatePost,
    this.onCreateRecord,
  });

  int get _likes =>
      (tournaments ?? const []).fold<int>(0, (n, t) => n + t.likeCount) +
      (posts ?? const []).fold<int>(0, (n, p) => n + p.likeCount) +
      (records ?? const []).fold<int>(0, (n, r) => n + r.likeCount);

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    String count(List<Object>? items) => items == null ? '' : ' ${items.length}';

    return DefaultTabController(
      length: showRecords ? 3 : 2,
      child: ColoredBox(
        color: AppColors.card,
        child: SafeArea(
          bottom: false,
          child: RefreshIndicator(
            color: AppColors.brand,
            // Depth 2 = the list inside the current tab. Listening to the outer
            // header too would trigger a refresh while it is only expanding.
            notificationPredicate: (n) => n.depth == 2,
            onRefresh: onRefresh,
            child: NestedScrollView(
              headerSliverBuilder: (context, _) => [
                SliverToBoxAdapter(child: _buildHeader(s)),
                SliverPersistentHeader(
                  pinned: true,
                  delegate: _TabsHeader(
                    TabBar(
                      labelColor: AppColors.brand,
                      unselectedLabelColor: AppColors.sub,
                      labelStyle: AppTextStyles.captionBold,
                      unselectedLabelStyle: AppTextStyles.captionBold,
                      labelPadding: const EdgeInsets.symmetric(horizontal: 4),
                      indicatorColor: AppColors.brand,
                      indicatorWeight: 3,
                      indicatorSize: TabBarIndicatorSize.tab,
                      dividerColor: AppColors.line,
                      tabs: [
                        _tab(Icons.emoji_events_outlined, '${s.tournaments}${count(tournaments)}'),
                        _tab(Icons.grid_view_rounded, '${s.profilePosts}${count(posts)}'),
                        if (showRecords)
                          _tab(Icons.schedule_rounded, '${s.recordsTitle}${count(records)}'),
                      ],
                    ),
                  ),
                ),
              ],
              body: ColoredBox(
                color: AppColors.bg,
                child: TabBarView(
                  children: [
                    _tournamentsTab(s),
                    _postsTab(s),
                    if (showRecords) _recordsTab(s),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _tab(IconData icon, String label) => Tab(
        height: _TabsHeader.height,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 21),
            const SizedBox(height: 3),
            FittedBox(fit: BoxFit.scaleDown, child: Text(label, maxLines: 1)),
          ],
        ),
      );

  // ── header ────────────────────────────────────────────────────────────────

  Widget _buildHeader(AppStrings s) {
    final subtitle = [if (username.isNotEmpty) '@$username', if (location.isNotEmpty) location].join(' · ');
    return Stack(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
          child: Column(
            children: [
              Center(child: _buildAvatar()),
              const SizedBox(height: 10),
              Text(name, style: AppTextStyles.h2, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis),
              const SizedBox(height: 3),
              Text(subtitle, style: AppTextStyles.body.copyWith(color: AppColors.sub), textAlign: TextAlign.center),
              const SizedBox(height: 16),
              IntrinsicHeight(
                child: Row(
                  children: [
                    _stat(following, s.followingLabel),
                    const VerticalDivider(width: 1, color: AppColors.line),
                    _stat(followers, s.followers),
                    const VerticalDivider(width: 1, color: AppColors.line),
                    _stat(_likes, s.likesLabel),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Row(children: actions),
            ],
          ),
        ),
        PositionedDirectional(top: 4, start: 6, child: leading),
        if (trailing != null) PositionedDirectional(top: 4, end: 6, child: trailing!),
      ],
    );
  }

  Widget _buildAvatar() {
    return GestureDetector(
      onTap: onEditPhoto,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            padding: const EdgeInsets.all(3),
            decoration: const BoxDecoration(shape: BoxShape.circle, gradient: AppColors.brandGradient),
            child: Container(
              padding: const EdgeInsets.all(3),
              decoration: const BoxDecoration(shape: BoxShape.circle, color: AppColors.card),
              child: AppAvatar(text: name, imageUrl: photoUrl, size: 92),
            ),
          ),
          if (onEditPhoto != null)
            PositionedDirectional(
              end: -2,
              bottom: 0,
              child: Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: AppColors.brand,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.card, width: 3),
                ),
                child: const Icon(Icons.photo_camera_rounded, color: Colors.white, size: 14),
              ),
            )
          else if (isOnline)
            PositionedDirectional(
              end: 6,
              bottom: 6,
              child: Container(
                width: 18,
                height: 18,
                decoration: BoxDecoration(
                  color: AppColors.ok,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.card, width: 3),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _stat(int value, String label) => Expanded(
        child: Column(
          children: [
            Text(compactCount(value), style: AppTextStyles.h3),
            const SizedBox(height: 2),
            Text(label, style: AppTextStyles.caption.copyWith(color: AppColors.sub)),
          ],
        ),
      );

  // ── tabs ──────────────────────────────────────────────────────────────────

  Widget _tournamentsTab(AppStrings s) => _tabBody(
        'tournaments',
        s,
        items: tournaments,
        emptyIcon: Icons.emoji_events_outlined,
        emptyText: s.noTournamentsCreated,
        createText: s.createTournamentAction,
        onCreate: onCreateTournament,
        header: onFollowedTournaments == null
            ? null
            : _LinkRow(icon: Icons.bookmark_border_rounded, text: s.followedTournaments, onTap: onFollowedTournaments!),
        sliver: (items) => SliverPadding(
          padding: const EdgeInsets.all(12),
          sliver: SliverGrid.builder(
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 0.78,
            ),
            itemCount: items.length,
            itemBuilder: (_, i) => _TournamentTile(
              items[i],
              gradient: i.isEven ? AppColors.duskMesh : AppColors.heroMeshSky,
              onTap: () => onTournamentTap(items[i]),
            ),
          ),
        ),
      );

  Widget _postsTab(AppStrings s) => _tabBody(
        'posts',
        s,
        items: posts,
        emptyIcon: Icons.add_photo_alternate_outlined,
        emptyText: s.noPostsYet,
        createText: s.createPostAction,
        onCreate: onCreatePost,
        sliver: (items) => SliverGrid.builder(
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            mainAxisSpacing: 2,
            crossAxisSpacing: 2,
            childAspectRatio: 0.75,
          ),
          itemCount: items.length,
          itemBuilder: (_, i) => _PostTile(items[i], onTap: () => onPostTap(items[i])),
        ),
      );

  Widget _recordsTab(AppStrings s) => _tabBody(
        'records',
        s,
        items: records,
        emptyIcon: Icons.schedule_rounded,
        emptyText: s.noRecordsYet,
        createText: s.addRecordAction,
        onCreate: onCreateRecord,
        sliver: (items) => SliverPadding(
          padding: const EdgeInsets.all(12),
          sliver: SliverList.separated(
            itemCount: items.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (_, i) => _RecordRow(items[i], onTap: () => onRecordTap?.call(items[i])),
          ),
        ),
      );

  Widget _tabBody<T>(
    String key,
    AppStrings s, {
    required List<T>? items,
    required IconData emptyIcon,
    required String emptyText,
    required String createText,
    required VoidCallback? onCreate,
    required Widget Function(List<T>) sliver,
    Widget? header,
  }) {
    final Widget content;
    if (items == null && loading) {
      content = const SliverToBoxAdapter(
        child: Padding(
          padding: EdgeInsets.only(top: 60),
          child: Center(child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.brand)),
        ),
      );
    } else if (items == null) {
      content = SliverToBoxAdapter(
        child: _Message(icon: Icons.wifi_off_rounded, text: s.couldNotLoad, action: s.tryAgain, onAction: onRefresh),
      );
    } else if (items.isEmpty) {
      content = SliverToBoxAdapter(
        child: _Message(icon: emptyIcon, text: emptyText, action: createText, onAction: onCreate),
      );
    } else {
      content = sliver(items);
    }
    return CustomScrollView(
      key: PageStorageKey<String>('profile-$key'),
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [if (header != null) SliverToBoxAdapter(child: header), content, const SliverToBoxAdapter(child: SizedBox(height: 28))],
    );
  }
}

/// Soft/filled button used in the profile's action row.
class ProfileActionButton extends StatelessWidget {
  final String? label;
  final IconData? icon;
  final bool filled;
  final VoidCallback? onTap;

  const ProfileActionButton({super.key, this.label, this.icon, this.filled = false, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final fg = filled ? Colors.white : AppColors.brand600;
    return Material(
      color: filled ? AppColors.brand : AppColors.brand50,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          height: 44,
          constraints: const BoxConstraints(minWidth: 46),
          padding: const EdgeInsets.symmetric(horizontal: 8),
          alignment: Alignment.center,
          child: label == null
              ? Icon(icon, size: 20, color: fg)
              : FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(label!, style: AppTextStyles.bodyBold.copyWith(color: fg)),
                ),
        ),
      ),
    );
  }
}

class _TabsHeader extends SliverPersistentHeaderDelegate {
  static const double height = 56;
  final TabBar tabBar;
  const _TabsHeader(this.tabBar);

  @override
  double get minExtent => height;
  @override
  double get maxExtent => height;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) =>
      Material(color: AppColors.card, child: SizedBox(height: height, child: tabBar));

  @override
  bool shouldRebuild(_TabsHeader old) => old.tabBar != tabBar;
}

/// Photo (or gradient) with a darkened foot so white text stays readable.
class _MediaTile extends StatelessWidget {
  final String? imageUrl;
  final Gradient gradient;
  final Widget? fallback;
  final double radius;
  final VoidCallback onTap;
  final List<Widget> children;

  const _MediaTile({
    required this.imageUrl,
    required this.gradient,
    this.fallback,
    this.radius = 0,
    required this.onTap,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    final url = AppEnv.resolveMediaUrl(imageUrl);
    final hasImage = url != null && url.isNotEmpty;
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: DecoratedBox(
        decoration: BoxDecoration(gradient: gradient),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (hasImage)
              Image.network(
                url,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => fallback ?? const SizedBox.shrink(),
              )
            else if (fallback != null)
              fallback!,
            if (hasImage)
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: [0.45, 1],
                    colors: [Colors.transparent, Color(0xC7050810)],
                  ),
                ),
              ),
            ...children,
            Material(color: Colors.transparent, child: InkWell(onTap: onTap)),
          ],
        ),
      ),
    );
  }
}

/// "👁 1.2K  ♡ 124" on a photo.
class _ViewsAndLikes extends StatelessWidget {
  final int views;
  final int likes;
  final Color color;
  const _ViewsAndLikes({required this.views, required this.likes, this.color = Colors.white});

  @override
  Widget build(BuildContext context) {
    final style = AppTextStyles.captionBold.copyWith(color: color);
    return Semantics(
      label: '$views views, $likes likes',
      excludeSemantics: true,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: AlignmentDirectional.centerStart,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.visibility_outlined, size: 15, color: color),
            const SizedBox(width: 4),
            Text(compactCount(views), style: style),
            const SizedBox(width: 10),
            Icon(Icons.favorite_border_rounded, size: 14, color: color),
            const SizedBox(width: 4),
            Text(compactCount(likes), style: style),
          ],
        ),
      ),
    );
  }
}

class _TournamentTile extends StatelessWidget {
  final TournamentCardModel t;
  final Gradient gradient;
  final VoidCallback onTap;
  const _TournamentTile(this.t, {required this.gradient, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final completed = t.status == 'completed';
    return _MediaTile(
      imageUrl: t.coverUrl,
      gradient: gradient,
      radius: 16,
      onTap: onTap,
      fallback: const Stack(children: [
        Positioned(right: -14, top: 26, child: PigeonWatermark(width: 118, height: 118)),
      ]),
      children: [
        if (t.isLive || completed)
          PositionedDirectional(
            top: 10,
            start: 10,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: t.isLive ? AppColors.ok : AppColors.white90,
                borderRadius: BorderRadius.circular(7),
              ),
              child: Text(
                t.isLive ? s.liveTag : s.completedTag,
                style: AppTextStyles.captionBold.copyWith(color: t.isLive ? Colors.white : AppColors.ink),
              ),
            ),
          ),
        PositionedDirectional(
          start: 12,
          end: 10,
          bottom: 11,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(t.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.cardTitle.copyWith(color: Colors.white)),
              const SizedBox(height: 2),
              Text('${t.daysDisplay} · ${s.pigeonsCount(t.pigeonCount)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.caption.copyWith(color: AppColors.white90)),
              const SizedBox(height: 6),
              _ViewsAndLikes(views: t.viewCount, likes: t.likeCount),
            ],
          ),
        ),
      ],
    );
  }
}

class _PostTile extends StatelessWidget {
  final PostModel post;
  final VoidCallback onTap;
  const _PostTile(this.post, {required this.onTap});

  @override
  Widget build(BuildContext context) {
    return _MediaTile(
      imageUrl: post.imageUrl,
      gradient: AppColors.heroMeshSky,
      onTap: onTap,
      // Text-only posts show their words instead of a blank tile.
      fallback: Padding(
        padding: const EdgeInsets.fromLTRB(9, 10, 9, 32),
        child: Text(
          post.content,
          maxLines: 5,
          overflow: TextOverflow.ellipsis,
          style: AppTextStyles.captionBold.copyWith(color: Colors.white, height: 1.4),
        ),
      ),
      children: [
        PositionedDirectional(
          start: 8,
          end: 6,
          bottom: 8,
          child: _ViewsAndLikes(views: post.viewCount, likes: post.likeCount),
        ),
      ],
    );
  }
}

class _RecordRow extends StatelessWidget {
  final PersonalRecordModel r;
  final VoidCallback onTap;
  const _RecordRow(this.r, {required this.onTap});

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return Material(
      color: AppColors.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppColors.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(color: AppColors.brand50, borderRadius: BorderRadius.circular(12)),
                child: const Center(child: PigeonWatermark(width: 34, height: 34, color: AppColors.brand)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(r.recordDate.split('T').first,
                              maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.bodyBold),
                        ),
                        if (r.isLive) ...[
                          const SizedBox(width: 8),
                          Text(s.liveTag, style: AppTextStyles.captionBold.copyWith(color: AppColors.ok)),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(s.pigeonsCount('${r.returnedCount}/${r.totalPigeons}'),
                        style: AppTextStyles.caption.copyWith(color: AppColors.sub)),
                    const SizedBox(height: 5),
                    _ViewsAndLikes(views: r.viewCount, likes: r.likeCount, color: AppColors.sub),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(r.formattedAverage, style: AppTextStyles.h3.copyWith(color: AppColors.brand)),
                  Text(s.average, style: AppTextStyles.caption.copyWith(color: AppColors.sub)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LinkRow extends StatelessWidget {
  final IconData icon;
  final String text;
  final VoidCallback onTap;
  const _LinkRow({required this.icon, required this.text, required this.onTap});

  @override
  Widget build(BuildContext context) => Material(
        color: AppColors.card,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            child: Row(
              children: [
                Icon(icon, size: 19, color: AppColors.brand),
                const SizedBox(width: 10),
                Expanded(child: Text(text, style: AppTextStyles.bodyBold)),
                const Icon(Icons.chevron_right_rounded, size: 20, color: AppColors.mut),
              ],
            ),
          ),
        ),
      );
}

class _Message extends StatelessWidget {
  final IconData icon;
  final String text;
  final String action;
  final VoidCallback? onAction;
  const _Message({required this.icon, required this.text, required this.action, required this.onAction});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(30, 40, 30, 0),
      child: Column(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: const BoxDecoration(color: AppColors.brand50, shape: BoxShape.circle),
            child: Icon(icon, size: 28, color: AppColors.brand),
          ),
          const SizedBox(height: 12),
          Text(text, style: AppTextStyles.cardTitle, textAlign: TextAlign.center),
          if (onAction != null) ...[
            const SizedBox(height: 16),
            SizedBox(width: 190, child: ProfileActionButton(label: action, filled: true, onTap: onAction)),
          ],
        ],
      ),
    );
  }
}
