import 'package:flutter/foundation.dart';
import '../../../core/network/api_client.dart';
import '../../../core/result/result.dart';

class PostAuthorModel {
  final String id;
  final String displayName;
  final String username;
  final String? photoUrl;

  PostAuthorModel({
    required this.id,
    required this.displayName,
    required this.username,
    this.photoUrl,
  });

  factory PostAuthorModel.fromJson(Map<String, dynamic> json) {
    return PostAuthorModel(
      id: json['id']?.toString() ?? '',
      displayName: json['display_name']?.toString() ?? '',
      username: json['username']?.toString() ?? '',
      photoUrl: json['photo_url']?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'display_name': displayName,
        'username': username,
        'photo_url': photoUrl,
      };
}

/// The parts of a post its author can change.
typedef PostContent = ({String id, String content, String? imageUrl});

class PostModel {
  final String id;
  final String content;
  final String? imageUrl;
  final int likeCount;
  final int shareCount;
  final int viewCount;
  final bool isLiked;
  /// Only its author sees it, until it was checked.
  final bool isHidden;
  final PostAuthorModel author;
  final String createdAt;

  PostModel({
    required this.id,
    required this.content,
    this.imageUrl,
    required this.likeCount,
    required this.shareCount,
    required this.viewCount,
    this.isLiked = false,
    this.isHidden = false,
    required this.author,
    required this.createdAt,
  });

  factory PostModel.fromJson(Map<String, dynamic> json) {
    return PostModel(
      id: json['id']?.toString() ?? '',
      content: json['content']?.toString() ?? '',
      imageUrl: json['image_url']?.toString(),
      likeCount: (json['like_count'] as num?)?.toInt() ?? 0,
      shareCount: (json['share_count'] as num?)?.toInt() ?? 0,
      viewCount: (json['view_count'] as num?)?.toInt() ?? 0,
      isLiked: json['is_liked'] == true,
      isHidden: json['is_hidden'] == true,
      author: PostAuthorModel.fromJson(json['author'] as Map<String, dynamic>),
      createdAt: json['created_at']?.toString() ?? '',
    );
  }

  PostModel withContent(PostContent now) => PostModel(
        id: id,
        content: now.content,
        imageUrl: now.imageUrl,
        likeCount: likeCount,
        shareCount: shareCount,
        viewCount: viewCount,
        isLiked: isLiked,
        isHidden: isHidden,
        author: author,
        createdAt: createdAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'content': content,
        'image_url': imageUrl,
        'like_count': likeCount,
        'share_count': shareCount,
        'view_count': viewCount,
        'is_liked': isLiked,
        'author': author.toJson(),
        'created_at': createdAt,
      };
}

class PostsRepository {
  final ApiClient _apiClient;

  PostsRepository(this._apiClient);

  /// The post its author changed or deleted last, for the lists it is in.
  /// Without a content it is gone.
  final ValueNotifier<({String id, PostContent? now})?> changed = ValueNotifier(null);

  Future<Result<List<PostModel>>> getFeed({String tab = 'for_you', int limit = 50}) async {
    return _apiClient.get<List<PostModel>>(
      '/feed',
      queryParameters: {'tab': tab, 'limit': limit},
      fromJson: (data) {
        if (data is List) {
          return data.map((e) => PostModel.fromJson(e as Map<String, dynamic>)).toList();
        }
        return [];
      },
    );
  }

  /// A user's own posts (newest first) — for the profile "Posts" list.
  Future<Result<List<PostModel>>> getUserPosts(String userId, {int limit = 50}) async {
    return _apiClient.get<List<PostModel>>(
      '/users/$userId/posts',
      queryParameters: {'limit': limit},
      fromJson: (data) => data is List
          ? data.map((e) => PostModel.fromJson(e as Map<String, dynamic>)).toList()
          : <PostModel>[],
    );
  }

  Future<Result<PostModel>> createPost({required String content, String? imageUrl}) async {
    return _apiClient.post<PostModel>(
      '/posts',
      data: {'content': content, if (imageUrl != null) 'image_url': imageUrl},
      fromJson: (data) => PostModel.fromJson(data as Map<String, dynamic>),
    );
  }

  /// Saves my own post. The answer says whether it now waits to be checked.
  /// The server keeps the photo when none is sent.
  Future<Result<bool>> updatePost(PostContent post) async {
    final result = await _apiClient.patch<bool>(
      '/posts/${post.id}',
      data: {'content': post.content, if (post.imageUrl != null) 'image_url': post.imageUrl},
      fromJson: (data) => (data as Map)['is_hidden'] == true,
    );
    if (result.isSuccess) changed.value = (id: post.id, now: post);
    return result;
  }

  Future<Result<void>> deletePost(String id) async {
    final result = await _apiClient.delete<void>('/posts/$id');
    if (result.isSuccess) changed.value = (id: id, now: null);
    return result;
  }

  /// Upload a post image and get back its absolute URL (reuses POST /media).
  /// The returned URL is passed to [createPost] as `image_url`.
  Future<Result<String>> uploadImage(String filePath) {
    return _apiClient.upload<String>(
      '/media',
      filePath: filePath,
      fromJson: (d) => (d as Map<String, dynamic>)['url']?.toString() ?? '',
    );
  }

  Future<Result<PostModel>> getPostDetail(String id) async {
    return _apiClient.get<PostModel>(
      '/posts/$id',
      fromJson: (data) => PostModel.fromJson(data as Map<String, dynamic>),
    );
  }

  Future<Result<void>> likePost(String id) async {
    return _apiClient.post<void>('/posts/$id/like');
  }

  Future<Result<void>> unlikePost(String id) async {
    return _apiClient.delete<void>('/posts/$id/like');
  }

  Future<Result<void>> sharePost(String id) async {
    return _apiClient.post<void>('/posts/$id/share');
  }

  /// Keeps the post out of my feed from now on.
  Future<Result<void>> hidePost(String id) => _apiClient.post<void>('/posts/$id/hide');

}
