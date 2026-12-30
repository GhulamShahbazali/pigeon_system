import 'package:socket_io_client/socket_io_client.dart' as io;
import '../local_storage/secure_storage_service.dart';
import '../../config/env/app_env.dart';
import '../../core/logging/app_logger.dart';

/// Thin Socket.io client over the backend gateway. Joins rooms and exposes the
/// real-time events the UI listens to (new posts, live counts, tournament updates).
class SocketService {
  final SecureStorageService _storage;
  io.Socket? _socket;
  bool _active = true;
  final Set<String> _chatRooms = {};
  final Set<String> _recordRooms = {};

  SocketService(this._storage);

  bool get isConnected => _socket?.connected ?? false;

  Future<void> connect() async {
    final existing = _socket;
    if (existing != null) {
      if (!existing.connected) existing.connect();
      return;
    }
    final socket = _socket = io.io(
      AppEnv.socketUrl,
      io.OptionBuilder()
          .setTransports(['websocket'])
          // Read the token on every (re)connect: this first runs before login.
          .setAuthFn((send) async => send({'token': await _storage.getToken() ?? ''}))
          .disableAutoConnect()
          .enableReconnection()
          .setReconnectionDelay(2000)
          .build(),
    );
    // The server forgets rooms and foreground state when a socket drops.
    socket.onConnectError((e) => AppLogger.error('SOCKET', 'could not connect to ${AppEnv.socketUrl}', e));
    socket.onError((e) => AppLogger.error('SOCKET', 'error', e));
    socket.onDisconnect((reason) => AppLogger.warn('SOCKET', 'disconnected', reason));
    // Only the names: the contents can be private messages.
    socket.onAny((event, _) => AppLogger.info('SOCKET', 'received $event'));
    socket.onConnect((_) {
      AppLogger.ok('SOCKET', 'connected');
      if (!_active) socket.emit('presence.set', {'active': false});
      for (final id in _chatRooms) {
        socket.emit('chat.subscribe', {'conversation_id': id});
      }
      for (final id in _recordRooms) {
        socket.emit('record.subscribe', {'record_id': id});
      }
    });
    socket.connect();
  }

  /// Drop the connection on logout so the old account stops showing online.
  void disconnect() {
    _chatRooms.clear();
    _recordRooms.clear();
    _socket?.disconnect();
  }

  /// Foreground/background: others see me online only while I'm in the app.
  void setActive(bool active) {
    _active = active;
    if (isConnected) _socket?.emit('presence.set', {'active': active});
  }

  // ── room subscriptions (match the backend gateway SubscribeMessage handlers) ──
  void subscribeFeed() => _socket?.emit('feed.subscribe');
  void unsubscribeFeed() => _socket?.emit('feed.unsubscribe');
  void subscribePostCounts(String postId) =>
      _socket?.emit('post.counts.subscribe', {'post_id': postId});
  void subscribeTournament(String id) =>
      _socket?.emit('tournament.subscribe', {'tournament_id': id});
  void unsubscribeTournament(String id) =>
      _socket?.emit('tournament.unsubscribe', {'tournament_id': id});
  /// [onChange] runs when a pigeon lands on the record or its owner ends it.
  void subscribeRecord(String id, void Function(dynamic data) onChange) {
    _recordRooms.add(id);
    _socket?.emit('record.subscribe', {'record_id': id});
    _socket?.on('record.update', onChange);
    _socket?.on('record.live_ended', onChange);
  }

  void unsubscribeRecord(String id, void Function(dynamic data) onChange) {
    _recordRooms.remove(id);
    _socket?.emit('record.unsubscribe', {'record_id': id});
    _socket?.off('record.update', onChange);
    _socket?.off('record.live_ended', onChange);
  }

  void subscribeChat(String conversationId) {
    _chatRooms.add(conversationId);
    _socket?.emit('chat.subscribe', {'conversation_id': conversationId});
  }

  void unsubscribeChat(String conversationId) {
    _chatRooms.remove(conversationId);
    _socket?.emit('chat.unsubscribe', {'conversation_id': conversationId});
  }

  // ── event listeners ──────────────────────────────────────────────────────
  void onPostNew(void Function(dynamic data) cb) => _socket?.on('post.new', cb);
  void onPostCounts(void Function(dynamic data) cb) => _socket?.on('post.counts', cb);
  void offPostCounts(void Function(dynamic data) cb) => _socket?.off('post.counts', cb);
  void onTournamentUpdate(void Function(dynamic data) cb) =>
      _socket?.on('tournament.update', cb);
  void onNotification(void Function(dynamic data) cb) =>
      _socket?.on('notification.new', cb);
  /// My unread notification total changed: {unread_count}.
  void onBellCount(void Function(dynamic data) cb) =>
      _socket?.on('notification.bell_count', cb);
  // Presence of people I chat with: {user_id, online}. Inbox and chat listen at
  // the same time, so each removes only its own handler.
  void onPresenceUpdate(void Function(dynamic data) cb) =>
      _socket?.on('presence.update', cb);
  void offPresenceUpdate(void Function(dynamic data) cb) =>
      _socket?.off('presence.update', cb);
  void onMessageNew(void Function(dynamic data) cb) =>
      _socket?.on('message.new', cb);
  // App-wide incoming event (recipient's user room) for delivery receipts —
  // separate from 'message.new' so the chat screen's off() can't clear it.
  void onMessageIncoming(void Function(dynamic data) cb) =>
      _socket?.on('message.incoming', cb);
  void onChatRead(void Function(dynamic data) cb) =>
      _socket?.on('chat.read', cb);
  void onChatDelivered(void Function(dynamic data) cb) =>
      _socket?.on('chat.delivered', cb);
  void onMessageDeleted(void Function(dynamic data) cb) =>
      _socket?.on('message.deleted', cb);

  /// The dialogs for me may have changed.
  void onAppStatus(void Function(dynamic data) cb) => _socket?.on('app.status', cb);

  void off(String event) => _socket?.off(event);

  void dispose() {
    _socket?.dispose();
    _socket = null;
  }
}
