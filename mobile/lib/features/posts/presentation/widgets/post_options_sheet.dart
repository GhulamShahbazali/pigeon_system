import 'package:flutter/material.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/widgets/options_sheet.dart';

enum PostOption { hide, follow, unfollow, share, report }

/// What the viewer wants to do with a post. Null when dismissed.
Future<PostOption?> showPostOptions(
  BuildContext context, {
  required String authorName,
  required bool isMine,
  required bool isFollowing,
}) =>
    showOptionsSheet<PostOption>(context, [
      if (!isMine) (PostOption.hide, Icons.visibility_off_outlined, AppStrings.current.hidePost, false),
      if (!isMine)
        isFollowing
            ? (PostOption.unfollow, Icons.person_remove_outlined, AppStrings.current.unfollowName(authorName), false)
            : (PostOption.follow, Icons.person_add_alt_1_outlined, AppStrings.current.followName(authorName), false),
      (PostOption.share, Icons.share_outlined, AppStrings.current.sharePost, false),
      if (!isMine) (PostOption.report, Icons.flag_outlined, AppStrings.current.reportPost, true),
    ]);
