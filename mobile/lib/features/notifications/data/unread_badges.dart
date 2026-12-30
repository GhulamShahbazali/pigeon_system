import 'package:flutter/foundation.dart';
import '../../chat/data/chat_repository.dart';
import 'notifications_repository.dart';

/// Unread totals behind the dots on the home header, shared so that reading a
/// chat or notification anywhere clears them.
class UnreadBadges {
  final ChatRepository _chats;
  final NotificationsRepository _notifications;
  UnreadBadges(this._chats, this._notifications);

  /// Conversations with a message I haven't read.
  final ValueNotifier<int> chats = ValueNotifier(0);
  final ValueNotifier<int> notifications = ValueNotifier(0);

  int _chatsRequest = 0;
  int _notificationsRequest = 0;

  Future<void> refresh() => Future.wait([refreshChats(), refreshNotifications()]);

  /// Keeps the last known total when the request fails; an answer overtaken by
  /// a newer request is dropped.
  Future<void> refreshChats() async {
    final request = ++_chatsRequest;
    final count = (await _chats.unreadCount()).dataOrNull;
    if (count != null && request == _chatsRequest) chats.value = count;
  }

  Future<void> refreshNotifications() async {
    final request = ++_notificationsRequest;
    final count = (await _notifications.unreadCount()).dataOrNull;
    if (count != null && request == _notificationsRequest) notifications.value = count;
  }

  /// Forget the previous account's totals.
  void clear() {
    _chatsRequest++;
    _notificationsRequest++;
    chats.value = 0;
    notifications.value = 0;
  }
}
