import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import '../../../../config/env/app_env.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/local_storage/secure_storage_service.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/network/socket_service.dart';
import '../../../../core/result/result.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_avatar.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/pigeon_watermark.dart';
import '../../../settings/data/user_repository.dart';
import '../../data/posts_repository.dart';
import '../widgets/post_options_sheet.dart';
import '../../../../core/logging/app_logger.dart';

class PostDetailScreen extends StatefulWidget {
  final String postId;
  final String authorName;
  final String authorHandle;
  final String? authorPhotoUrl;
  final String? authorId;
  final String timeAgo;
  final String content;
  final String? imageUrl;
  final int likes;
  final int shares;
  final String views;
  final bool isLiked;

  const PostDetailScreen({
    super.key,
    required this.postId,
    required this.authorName,
    required this.authorHandle,
    this.authorPhotoUrl,
    this.authorId,
    required this.timeAgo,
    this.content = '',
    this.imageUrl,
    this.likes = 0,
    this.shares = 0,
    this.views = '0',
    this.isLiked = false,
  });

  factory PostDetailScreen.of(BuildContext context, PostModel post) => PostDetailScreen(
        postId: post.id,
        authorName: post.author.displayName,
        authorHandle: '@${post.author.username}',
        authorPhotoUrl: post.author.photoUrl,
        authorId: post.author.id,
        timeAgo: AppStrings.read(context).timeAgoIso(post.createdAt),
        content: post.content,
        imageUrl: post.imageUrl,
        likes: post.likeCount,
        shares: post.shareCount,
        views: post.viewCount.toString(),
        isLiked: post.isLiked,
      );

  @override
  State<PostDetailScreen> createState() => _PostDetailScreenState();
}

class _PostDetailScreenState extends State<PostDetailScreen> {
  AppStrings get s => AppStrings.current;

  late bool _isLiked;
  late int _likeCount;
  late int _shareCount = widget.shares;
  late String _views = widget.views;

  /// Null until known: whether this is my own post, and whether I follow its author.
  bool? _isMine;
  bool? _isFollowing;
  final PostsRepository _postsRepo = sl<PostsRepository>();
  final UserRepository _userRepo = sl<UserRepository>();
  final SocketService _socket = sl<SocketService>();

  @override
  void initState() {
    super.initState();
    _isLiked = widget.isLiked;
    _likeCount = widget.likes;
    _loadPost();
    _loadAuthor();
    _socket.onPostCounts(_onCounts);
    final id = widget.postId;
    if (id.isNotEmpty) _socket.subscribePostCounts(id);
  }

  @override
  void dispose() {
    _socket.offPostCounts(_onCounts);
    super.dispose();
  }

  /// Current counts; the server also counts this as a view.
  Future<void> _loadPost() async {
    final id = widget.postId;
    if (id.isEmpty) return;
    final post = (await _postsRepo.getPostDetail(id)).dataOrNull;
    if (post == null || !mounted) return;
    setState(() {
      _isLiked = post.isLiked;
      _likeCount = post.likeCount;
      _shareCount = post.shareCount;
      _views = post.viewCount.toString();
    });
  }

  Future<void> _loadAuthor() async {
    final authorId = widget.authorId ?? '';
    if (authorId.isEmpty) return;
    final isMine = await sl<SecureStorageService>().getUserId() == authorId;
    if (!mounted) return;
    setState(() => _isMine = isMine);
    if (isMine) return;
    final author = (await _userRepo.getUserProfile(authorId)).dataOrNull;
    if (author != null && mounted) setState(() => _isFollowing = author.isFollowing);
  }

  void _onCounts(dynamic data) {
    if (!mounted || data is! Map || data['post_id']?.toString() != widget.postId) return;
    setState(() {
      _likeCount = (data['like_count'] as num?)?.toInt() ?? _likeCount;
      _shareCount = (data['share_count'] as num?)?.toInt() ?? _shareCount;
      _views = (data['view_count'] as num?)?.toInt().toString() ?? _views;
    });
  }

  void _showMessage(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _setFollowing(bool follow) async {
    final authorId = widget.authorId!;
    setState(() => _isFollowing = follow);
    final result = follow ? await _userRepo.follow(authorId) : await _userRepo.unfollow(authorId);
    if (!mounted) return;
    if (result case FailureResult(:final message)) {
      setState(() => _isFollowing = !follow);
      _showMessage(message);
    }
  }

  Future<void> _share() async {
    final text = [widget.content.trim(), '— ${widget.authorName} on PigeonFly']
        .where((line) => line.isNotEmpty)
        .join('\n\n');
    final shared = await Share.share(text);
    final id = widget.postId;
    if (shared.status == ShareResultStatus.dismissed || id.isEmpty) return;
    final result = await _postsRepo.sharePost(id);
    if (result.isSuccess && mounted) setState(() => _shareCount++);
  }

  Future<void> _hide(String id) async {
    final result = await _postsRepo.hidePost(id);
    if (!mounted) return;
    if (result case FailureResult(:final message)) {
      _showMessage(message);
      return;
    }
    _showMessage(s.postHidden);
    Navigator.of(context).pop(true); // the feed drops it
  }

  Future<void> _report(String id) async {
    final reason = await showReportReasons(context);
    if (reason == null) return;
    final result = await _postsRepo.reportPost(id, reason);
    if (!mounted) return;
    _showMessage(switch (result) {
      Success() => s.postReported,
      FailureResult(:final message) => message,
    });
  }

  Future<void> _openOptions() async {
    final option = await showPostOptions(
      context,
      authorName: widget.authorName,
      isMine: _isMine ?? true,
      isFollowing: _isFollowing ?? false,
    );
    if (option == null || !mounted) return;
    final id = widget.postId;
    switch (option) {
      case PostOption.hide:
        await _hide(id);
      case PostOption.follow:
        await _setFollowing(true);
      case PostOption.unfollow:
        await _setFollowing(false);
      case PostOption.share:
        await _share();
      case PostOption.report:
        await _report(id);
    }
  }

  void _openAuthorProfile() {
    final id = widget.authorId;
    if (id != null && id.isNotEmpty) context.push('/user/$id');
  }

  void _toggleLike() {
    final nextState = !_isLiked;
    setState(() {
      _isLiked = nextState;
      _likeCount += nextState ? 1 : -1;
    });

    if (widget.postId.isNotEmpty) {
      if (nextState) {
        _postsRepo.likePost(widget.postId);
      } else {
        _postsRepo.unlikePost(widget.postId);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return Scaffold(
      backgroundColor: AppColors.card,
      appBar: AppBar(
        backgroundColor: AppColors.card,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20, color: AppColors.ink),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: Text(s.postTitle, style: AppTextStyles.h3),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.more_horiz_rounded, size: 24, color: AppColors.ink2),
            onPressed: _openOptions,
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Author info
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              child: Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: _openAuthorProfile,
                      borderRadius: BorderRadius.circular(12),
                      child: Row(
                        children: [
                          AppAvatar(
                            text: widget.authorName,
                            imageUrl: widget.authorPhotoUrl,
                            size: 42,
                            gradient: AppColors.avatarBlue,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(widget.authorName, style: AppTextStyles.bodyBold),
                                const SizedBox(height: 2),
                                Text(
                                  '${widget.authorHandle} · ${widget.timeAgo}',
                                  style: AppTextStyles.caption.copyWith(color: AppColors.mut),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (_isFollowing case final following?) ...[
                    const SizedBox(width: 8),
                    AppButton(
                      text: following ? s.following : s.follow,
                      variant: following ? AppButtonVariant.soft : AppButtonVariant.primary,
                      isFullWidth: false,
                      height: 38,
                      onPressed: () => _setFollowing(!following),
                    ),
                  ],
                ],
              ),
            ),

            // Content text
            if (widget.content.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                child: Text(
                  widget.content,
                  style: AppTextStyles.body.copyWith(color: AppColors.ink, height: 1.45),
                ),
              ),

            // Media Preview — show actual image if available
            if (widget.imageUrl != null && widget.imageUrl!.isNotEmpty)
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  color: AppColors.soft,
                ),
                child: Image.network(
                  AppEnv.resolveMediaUrl(widget.imageUrl)!,
                  height: 240,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  loadingBuilder: (context, child, progress) => progress == null
                      ? child
                      : Container(
                          height: 240,
                          width: double.infinity,
                          decoration: const BoxDecoration(gradient: AppColors.heroMeshSky),
                          child: const Center(
                            child: SizedBox(
                              width: 26,
                              height: 26,
                              child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white),
                            ),
                          ),
                        ),
                  errorBuilder: (context, error, stack) {
                    AppLogger.image(AppEnv.resolveMediaUrl(widget.imageUrl)!, error);
                    return Container(
                    height: 240,
                    width: double.infinity,
                    decoration: const BoxDecoration(gradient: AppColors.heroMeshSky),
                    child: const Center(
                      child: PigeonWatermark(width: 108, height: 108, color: Color(0xE6FFFFFF)),
                    ),
                  );
                  },
                ),
              )
            else
              Container(
                height: 180,
                width: double.infinity,
                margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                decoration: BoxDecoration(
                  gradient: AppColors.heroMeshSky,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Center(
                  child: PigeonWatermark(
                    width: 90,
                    height: 90,
                    color: Color(0xE6FFFFFF),
                  ),
                ),
              ),

            // Action counts row
            Container(
              margin: const EdgeInsets.only(top: 14),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              decoration: const BoxDecoration(
                border: Border(
                  top: BorderSide(color: AppColors.hair),
                  bottom: BorderSide(color: AppColors.hair),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  GestureDetector(
                    onTap: _toggleLike,
                    child: Row(
                      children: [
                        Icon(
                          _isLiked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                          size: 20,
                          color: _isLiked ? AppColors.danger : AppColors.sub,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '$_likeCount',
                          style: AppTextStyles.bodyBold.copyWith(
                            color: _isLiked ? AppColors.danger : AppColors.sub,
                          ),
                        ),
                      ],
                    ),
                  ),
                  GestureDetector(
                    onTap: _share,
                    child: Row(
                      children: [
                        const Icon(Icons.share_outlined, size: 20, color: AppColors.sub),
                        const SizedBox(width: 8),
                        Text('$_shareCount', style: AppTextStyles.bodyBold.copyWith(color: AppColors.sub)),
                      ],
                    ),
                  ),
                  Row(
                    children: [
                      const Icon(Icons.remove_red_eye_outlined, size: 20, color: AppColors.mut),
                      const SizedBox(width: 8),
                      Text(_views, style: AppTextStyles.bodyBold.copyWith(color: AppColors.mut)),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
