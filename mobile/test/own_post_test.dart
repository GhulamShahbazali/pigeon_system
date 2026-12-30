import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:pigeon_system/core/di/injection_container.dart';
import 'package:pigeon_system/core/local_storage/secure_storage_service.dart';
import 'package:pigeon_system/core/localization/locale_cubit.dart';
import 'package:pigeon_system/core/network/api_client.dart';
import 'package:pigeon_system/core/network/socket_service.dart';
import 'package:pigeon_system/core/result/result.dart';
import 'package:pigeon_system/features/posts/data/posts_repository.dart';
import 'package:pigeon_system/features/posts/presentation/pages/create_post_screen.dart';
import 'package:pigeon_system/features/posts/presentation/pages/post_detail_screen.dart';
import 'package:pigeon_system/features/settings/data/user_repository.dart';

/// Answers like the server: a changed post comes back without its author.
class _Api implements ApiClient {
  final calls = <String>[];
  String content = 'old text';

  Map<String, dynamic> get _post => {'id': 'p1', 'content': content, 'created_at': '2026-12-30T10:00:00Z'};

  @override
  Future<Result<T>> get<T>(String path, {Map<String, dynamic>? queryParameters, T Function(dynamic)? fromJson}) async =>
      path == '/posts/p1'
          ? Success(fromJson!({
              ..._post,
              'author': {'id': 'me', 'display_name': 'Ali', 'username': 'ali'},
            }))
          : const FailureResult(message: 'not here');

  @override
  Future<Result<T>> patch<T>(String path, {dynamic data, Map<String, dynamic>? queryParameters, T Function(dynamic)? fromJson}) async {
    calls.add('PATCH $path $data');
    content = (data as Map)['content'] as String;
    return Success(fromJson!({..._post, 'author': null, 'is_hidden': false}));
  }

  @override
  Future<Result<T>> delete<T>(String path, {dynamic data, Map<String, dynamic>? queryParameters, T Function(dynamic)? fromJson}) async {
    calls.add('DELETE $path');
    return Success(null as T);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Storage extends SecureStorageService {
  final String me;
  _Storage(this.me);
  @override
  Future<String?> getUserId() async => me;
}

class _NoSocket implements SocketService {
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

void main() {
  late _Api api;
  late PostsRepository posts;

  Future<void> open(WidgetTester tester, {required String me}) async {
    api = _Api();
    posts = PostsRepository(api);
    sl.registerSingleton<PostsRepository>(posts);
    sl.registerSingleton<UserRepository>(UserRepository(api));
    sl.registerSingleton<SocketService>(_NoSocket());
    sl.registerSingleton<SecureStorageService>(_Storage(me));
    final router = GoRouter(routes: [
      GoRoute(
        path: '/',
        builder: (context, _) => Scaffold(
          body: TextButton(onPressed: () => context.push('/post'), child: const Text('feed')),
        ),
      ),
      GoRoute(
        path: '/post',
        builder: (_, __) => const PostDetailScreen(
          postId: 'p1', authorName: 'Ali', authorHandle: '@ali', authorId: 'me', timeAgo: '2m', content: 'old text'),
      ),
      GoRoute(path: '/posts/edit', builder: (_, state) => CreatePostScreen(post: state.extra! as PostContent)),
    ]);
    await tester.pumpWidget(BlocProvider(
      create: (_) => LocaleCubit(SecureStorageService()),
      child: MaterialApp.router(routerConfig: router),
    ));
    await tester.tap(find.text('feed'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.more_horiz_rounded));
    await tester.pumpAndSettle();
  }

  tearDown(sl.reset);

  testWidgets('I can change my post', (tester) async {
    await open(tester, me: 'me');
    expect(find.text('Hide post'), findsNothing);
    await tester.tap(find.text('Edit post'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'new text');
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();

    expect(api.calls, ['PATCH /posts/p1 {content: new text}']);
    expect(find.byType(CreatePostScreen), findsNothing);
    expect(find.text('new text'), findsOneWidget);
    expect(posts.changed.value?.now?.content, 'new text');
  });

  testWidgets('I can delete my post, but only after saying yes', (tester) async {
    await open(tester, me: 'me');
    await tester.tap(find.text('Delete post'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(api.calls, isEmpty);

    await tester.tap(find.byIcon(Icons.more_horiz_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete post'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(api.calls, ['DELETE /posts/p1']);
    expect(find.text('feed'), findsOneWidget);
    expect(posts.changed.value, (id: 'p1', now: null));
  });

  testWidgets("someone else's post offers neither", (tester) async {
    await open(tester, me: 'other');
    expect(find.text('Edit post'), findsNothing);
    expect(find.text('Delete post'), findsNothing);
    expect(find.text('Report post'), findsOneWidget);
  });
}
