import 'package:flutter/material.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/result/result.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../data/posts_repository.dart';
import 'post_detail_screen.dart';

/// Opens a post known only by its id, as from a notification.
class PostLoaderScreen extends StatefulWidget {
  final String postId;

  const PostLoaderScreen({super.key, required this.postId});

  @override
  State<PostLoaderScreen> createState() => _PostLoaderScreenState();
}

class _PostLoaderScreenState extends State<PostLoaderScreen> {
  late final Future<Result<PostModel>> _post = sl<PostsRepository>().getPostDetail(widget.postId);

  @override
  Widget build(BuildContext context) => FutureBuilder(
        future: _post,
        builder: (context, snapshot) => switch (snapshot.data) {
          Success(:final data) => PostDetailScreen.of(context, data),
          FailureResult(:final message) => _scaffold(Text(message, style: AppTextStyles.bodyBold)),
          null => _scaffold(const CircularProgressIndicator(color: AppColors.brand)),
        },
      );

  Widget _scaffold(Widget child) => Scaffold(
        backgroundColor: AppColors.card,
        appBar: AppBar(backgroundColor: AppColors.card, elevation: 0),
        body: Center(child: child),
      );
}
