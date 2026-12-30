import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:pigeon_system/core/result/result.dart';
import 'package:pigeon_system/features/chat/data/chat_repository.dart';
import 'package:pigeon_system/features/notifications/data/notifications_repository.dart';
import 'package:pigeon_system/features/notifications/data/unread_badges.dart';

class _Chats implements ChatRepository {
  final replies = <Completer<Result<int>>>[];
  @override
  Future<Result<int>> unreadCount() {
    replies.add(Completer());
    return replies.last.future;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Notifications implements NotificationsRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late _Chats chats;
  late UnreadBadges badges;
  setUp(() {
    chats = _Chats();
    badges = UnreadBadges(chats, _Notifications());
  });

  test('an older answer cannot bring a cleared dot back', () async {
    final arrived = badges.refreshChats();
    final read = badges.refreshChats();
    chats.replies[1].complete(const Success(0));
    await read;
    chats.replies[0].complete(const Success(1));
    await arrived;
    expect(badges.chats.value, 0);
  });

  test('a failed request keeps the last total', () async {
    badges.chats.value = 2;
    final refresh = badges.refreshChats();
    chats.replies.single.complete(const FailureResult(message: 'offline'));
    await refresh;
    expect(badges.chats.value, 2);
  });
}
