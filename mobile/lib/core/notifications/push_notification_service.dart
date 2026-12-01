import 'dart:io';
import 'package:flutter/material.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:permission_handler/permission_handler.dart';
import '../network/api_client.dart';
import '../local_storage/secure_storage_service.dart';
import '../../config/env/app_env.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  // Handles background push notification when the app is terminated or in the background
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
      await _localNotifications.initialize(initSettings);
      await _localNotifications
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
          ?.createNotificationChannel(_channel);

      // Handle message when app is in foreground → show a real heads-up popup.
      FirebaseMessaging.onMessage.listen((RemoteMessage message) {
        final title = message.notification?.title ?? message.data['title'] ?? 'PigeonFly';
        final body = message.notification?.body ?? message.data['body'] ?? '';
        _showLocalNotification(title, body);
      });

      // Handle message click when app is opened from notification
      FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
        // App opened from notification
      });
    } catch (_) {
      // Running on environment without Play Services or web
    }
  }

  /// Renders a heads-up system notification (used for foreground messages).
  static Future<void> _showLocalNotification(String title, String body) async {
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
    );
  }

  /// Retrieves the device FCM registration token safely.
  static Future<String?> getToken() async {
    try {
      final token = await _messaging.getToken();
      return token;
    } catch (_) {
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
    } catch (_) {
      // Best-effort sync on launch or background
    }
  }
}
