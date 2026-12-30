import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:dio/dio.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:permission_handler/permission_handler.dart';
import '../utils/contact_launcher.dart';
import 'notification_route.dart';
import '../network/api_client.dart';
import '../local_storage/secure_storage_service.dart';
import '../../config/env/app_env.dart';
import '../../app/router/app_router.dart';
import '../../core/logging/app_logger.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  // Runs in a background isolate when the app is backgrounded or killed. The
  // push reaching the device IS the delivery — acknowledge it so the sender's
  // tick turns double-grey even though no UI is running.
  try {
    await Firebase.initializeApp();
  } catch (e) {
    AppLogger.warn('PUSH', 'background message failed', e);
  }
  await PushNotificationService.markDeliveredFromPush(message.data);
}

class PushNotificationService {
  static final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  static final GlobalKey<ScaffoldMessengerState> scaffoldMessengerKey =
      GlobalKey<ScaffoldMessengerState>();
  static final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();
  static bool _initialized = false;

  // Must match the channel id the backend sends on (android.notification.channelId)
  // and the `default_notification_channel_id` meta-data in AndroidManifest.xml.
  static const AndroidNotificationChannel _channel = AndroidNotificationChannel(
    'pigeonfly_notifications',
    'PigeonFly Notifications',
    description: 'Tournament updates, chat messages and alerts',
    importance: Importance.high, // heads-up popup
  );

  /// Initializes notification permissions, background handlers, and foreground listeners.
  static Future<void> init() async {
    if (_initialized) return;
    _initialized = true;

    try {
      await _messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
        provisional: false,
      );

      // On Android 13+, explicitly request notification runtime permission
      if (Platform.isAndroid) {
        await Permission.notification.request();
      }

      await _messaging.setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );

      // Initialize the local-notifications plugin and register the high-importance
      // Android channel. FCM does NOT auto-show a notification while the app is in
      // the foreground, so we render one ourselves here; the channel also ensures
      // background/killed pushes pop as heads-up (not just a silent tray entry).
      const initSettings = InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(),
      );
      await _localNotifications.initialize(
        initSettings,
        // Tap on the foreground heads-up we rendered → deep-link from its payload.
        onDidReceiveNotificationResponse: (resp) {
          final payload = resp.payload;
          if (payload == null || payload.isEmpty) return;
          try {
            _handleNavigation(Map<String, dynamic>.from(jsonDecode(payload) as Map));
          } catch (e) {
            AppLogger.warn('PUSH', 'tapped notification has unreadable data', e);
          }
        },
      );
      await _localNotifications
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
          ?.createNotificationChannel(_channel);

      // Handle message when app is in foreground → show a real heads-up popup
      // whose payload carries the deep-link data for when it's tapped.
      FirebaseMessaging.onMessage.listen((RemoteMessage message) {
        AppLogger.info('PUSH', 'received ${message.data['type'] ?? 'message'}');
        final title = message.notification?.title ?? message.data['title'] ?? 'PigeonFly';
        final body = message.notification?.body ?? message.data['body'] ?? '';
        _showLocalNotification(title, body, message.data);
        // The push arrived while we're in the foreground → mark it delivered too.
        markDeliveredFromPush(message.data);
      });

      // App brought to foreground by tapping a notification (background state).
      FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
        _handleNavigation(message.data);
      });

      // App launched from a terminated (killed) state by tapping a notification.
      final initial = await _messaging.getInitialMessage();
      if (initial != null) {
        // Defer until the first frame so the router/auth gate is ready.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          Future.delayed(const Duration(milliseconds: 600), () {
            _handleNavigation(initial.data);
          });
        });
      }
    } catch (e, stack) {
      // Also the case without Play Services or on the web.
      AppLogger.error('PUSH', 'notifications not set up', e, stack);
    }
  }

  /// Routes a tapped notification to the right screen using its FCM `data`.
  /// Works for app-open, background and killed states.
  static void _handleNavigation(Map<String, dynamic> data) {
    try {
      final type = data['type']?.toString() ?? '';
      final entityType = data['entity_type']?.toString() ?? '';
      final entityId = data['entity_id']?.toString() ?? '';

      if (type == 'message') {
        final convId = data['conversation_id']?.toString() ?? '';
        final senderId = data['sender_id']?.toString() ?? '';
        final name = data['sender_name']?.toString() ?? 'Chat';
        final q = <String>[];
        if (convId.isNotEmpty) q.add('conversationId=$convId');
        if (senderId.isNotEmpty) q.add('otherUserId=$senderId');
        final qs = q.isEmpty ? '' : '?${q.join('&')}';
        appRouter.push('/messages/chat/${Uri.encodeComponent(name)}$qs');
        return;
      }
      final link = type == 'admin_message' ? data['link_url']?.toString() ?? '' : '';
      if (link.startsWith('https://')) {
        openLink(link);
        return;
      }
      // A message about their own account has no screen of its own.
      final route = type == 'admin_message' && entityType == 'user'
          ? null
          : notificationRoute(type == 'new_follower' ? 'user' : entityType, entityId);
      appRouter.push(route ?? '/notifications');
    } catch (e, stack) {
      // Never crash on a tapped notification.
      AppLogger.error('PUSH', 'could not open the notification', e, stack);
    }
  }

  /// Renders a heads-up system notification (used for foreground messages).
  /// [data] is attached as the payload so a tap can deep-link to the right screen.
  static Future<void> _showLocalNotification(
    String title,
    String body, [
    Map<String, dynamic>? data,
  ]) async {
    final androidDetails = AndroidNotificationDetails(
      _channel.id,
      _channel.name,
      channelDescription: _channel.description,
      importance: Importance.high,
      priority: Priority.high,
      ticker: title,
    );
    final details = NotificationDetails(
      android: androidDetails,
      iOS: const DarwinNotificationDetails(),
    );
    await _localNotifications.show(
      DateTime.now().millisecondsSinceEpoch ~/ 1000, // unique-ish id
      title,
      body,
      details,
      payload: data == null ? null : jsonEncode(data),
    );
  }

  /// Acknowledges delivery of a chat-message push by hitting the `delivered`
  /// endpoint directly (works from a background isolate — no DI needed). Reads
  /// the saved JWT straight from secure storage and posts with Dio.
  static Future<void> markDeliveredFromPush(Map<String, dynamic> data) async {
    try {
      if (data['type']?.toString() != 'message') return;
      final convId = data['conversation_id']?.toString() ?? '';
      final msgId = data['message_id']?.toString() ?? '';
      if (convId.isEmpty || msgId.isEmpty) return;

      const storage = FlutterSecureStorage(
        aOptions: AndroidOptions(encryptedSharedPreferences: true, resetOnError: true),
        iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock),
      );
      final token = await storage.read(key: 'pigeonfly_session_jwt');
      if (token == null || token.isEmpty) return;

      final dio = Dio(BaseOptions(
        baseUrl: AppEnv.baseUrl,
        headers: {'Authorization': 'Bearer $token'},
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 10),
      ));
      await dio.post('/conversations/$convId/delivered', data: {'up_to_message_id': msgId});
    } catch (e) {
      // Never let a delivery ack crash the push pipeline.
      AppLogger.warn('PUSH', 'delivery not confirmed to the server', e);
    }
  }

  /// Retrieves the device FCM registration token safely.
  static Future<String?> getToken() async {
    try {
      final token = await _messaging.getToken();
      return token;
    } catch (e) {
      AppLogger.warn('PUSH', 'no FCM token', e);
      return null;
    }
  }

  /// Registers/updates this device and its FCM token on the backend.
  static Future<void> syncDeviceToken({
    required ApiClient api,
    required SecureStorageService storage,
  }) async {
    try {
      final deviceId = await storage.getOrCreateDeviceId();
      final fcmToken = await getToken();
      final deviceType = Platform.isIOS ? 'ios' : 'android';

      await api.post<dynamic>(
        '/auth/device',
        data: {
          'device_id': deviceId,
          'device_type': deviceType,
          'fcm_token': fcmToken,
          'app_version': AppEnv.appVersion,
        },
      );
    } catch (e) {
      AppLogger.warn('PUSH', 'device not registered for push', e);
    }
  }
}
