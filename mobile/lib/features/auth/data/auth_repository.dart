import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../../../core/network/api_client.dart';
import '../../../core/local_storage/secure_storage_service.dart';
import '../../../core/notifications/push_notification_service.dart';
import '../../../config/env/app_env.dart';
import '../../../core/localization/app_strings.dart';
import '../../../core/logging/app_logger.dart';

/// Outcome of a Google sign-in attempt.
enum AuthOutcomeType { authenticated, onboarding, cancelled }

class AuthOutcome {
  final AuthOutcomeType type;
  final String? email;
  final String? name;
  const AuthOutcome(this.type, {this.email, this.name});
}

/// Real auth: Google sign-in -> Firebase credential -> Firebase ID token ->
/// backend POST /auth/session -> store session JWT (or temp token for onboarding).
class AuthRepository {
  final ApiClient _api;
  final SecureStorageService _storage;
  final GoogleSignIn _google = GoogleSignIn(scopes: ['email', 'profile']);

  final void Function()? _onSignedOut;

  AuthRepository(this._api, this._storage, {void Function()? onSignedOut})
      : _onSignedOut = onSignedOut;

  Future<AuthOutcome> signInWithGoogle() async {
    try {
      AppLogger.info('AUTH', 'Google sign-in started');
      final gUser = await _google.signIn();
      if (gUser == null) {
        AppLogger.info('AUTH', 'Google sign-in cancelled');
        return const AuthOutcome(AuthOutcomeType.cancelled);
      }

      final gAuth = await gUser.authentication;
      AppLogger.info('AUTH', 'Google account chosen · idToken=${gAuth.idToken != null} accessToken=${gAuth.accessToken != null}');
      final credential = GoogleAuthProvider.credential(
        idToken: gAuth.idToken,
        accessToken: gAuth.accessToken,
      );
      final userCred = await FirebaseAuth.instance.signInWithCredential(credential);
      AppLogger.info('AUTH', 'Firebase sign-in done');
      final idToken = await userCred.user?.getIdToken();
      if (idToken == null) throw Exception('Could not get Firebase ID token');

      final deviceId = await _storage.getOrCreateDeviceId();
      final fcmToken = await PushNotificationService.getToken();
      final res = await _api.post<Map<String, dynamic>>(
        '/auth/session',
        data: {
          'id_token': idToken,
          'device_id': deviceId,
          'device_type': 'android',
          'fcm_token': fcmToken,
          'app_version': AppEnv.appVersion,
        },
        fromJson: (d) => (d as Map).cast<String, dynamic>(),
      );

      if (!res.isSuccess) {
        final err = (res as dynamic).message ?? AppStrings.current.signInFailed;
        throw Exception(err);
      }
      final data = (res as dynamic).data as Map<String, dynamic>;

      if (data['onboarding_required'] == true) {
        await _storage.saveToken(data['temp_token'] as String);
        return AuthOutcome(AuthOutcomeType.onboarding, email: gUser.email, name: gUser.displayName);
      }
      await _storage.saveToken(data['session_token'] as String);
      return const AuthOutcome(AuthOutcomeType.authenticated);
    } catch (e, st) {
      AppLogger.error('AUTH', 'sign-in failed', e, st);
      rethrow;
    }
  }

  Future<void> completeSignup({
    required String name,
    required String username,
    required String language,
  }) async {
    final deviceId = await _storage.getOrCreateDeviceId();
    final fcmToken = await PushNotificationService.getToken();
    final res = await _api.post<Map<String, dynamic>>(
      '/auth/complete-signup',
      data: {
        'display_name': name,
        'username': username,
        'language_code': language,
        'device_id': deviceId,
        'device_type': 'android',
        'fcm_token': fcmToken,
        'app_version': AppEnv.appVersion,
      },
      fromJson: (d) => (d as Map).cast<String, dynamic>(),
    );
    if (!res.isSuccess) throw Exception((res as dynamic).message ?? 'Signup failed');
    final data = (res as dynamic).data as Map<String, dynamic>;
    await _storage.saveToken(data['session_token'] as String);
  }

  Future<AuthOutcome> checkSession() async {
    try {
      // 1. Local-first: a stored, unexpired session JWT means the user is already
      //    signed in. Trust it WITHOUT a network round-trip, so the app stays logged
      //    in across cold starts (and while offline / the backend is slow) until the
      //    user logs out or the token actually expires. This is what keeps the splash
      //    fast and stops the "log in on every launch" behaviour.
      //    Server-side revocation (block/suspend/logout-everywhere) is caught lazily:
      //    the first authenticated API call returns 401 and the app signs out then.
      final token = await _storage.getToken();
      if (token != null && token.isNotEmpty && _isTokenValid(token)) {
        // Asynchronously sync device FCM token so push notifications are active
        PushNotificationService.syncDeviceToken(api: _api, storage: _storage);
        return const AuthOutcome(AuthOutcomeType.authenticated);
      }

      // 2. No usable local token (missing/expired/malformed) → silent restore via
      //    Firebase Auth (persists natively on the device), which transparently mints
      //    a fresh backend session without showing the sign-in screen:
      // If user was previously logged in on this device, Firebase currentUser persists natively!
      final fbUser = FirebaseAuth.instance.currentUser;
      if (fbUser != null) {
        AppLogger.info('AUTH', 'no valid session on this phone · restoring from Firebase');
        final idToken = await fbUser.getIdToken();
        if (idToken != null) {
          final deviceId = await _storage.getOrCreateDeviceId();
          final fcmToken = await PushNotificationService.getToken();
          final res = await _api.post<Map<String, dynamic>>(
            '/auth/session',
            data: {
              'id_token': idToken,
              'device_id': deviceId,
              'device_type': 'android',
              'fcm_token': fcmToken,
              'app_version': AppEnv.appVersion,
            },
            fromJson: (d) => (d as Map).cast<String, dynamic>(),
          );

          if (res.isSuccess) {
            final data = (res as dynamic).data as Map<String, dynamic>;
            if (data['onboarding_required'] == true) {
              await _storage.saveToken(data['temp_token'] as String);
              return AuthOutcome(
                AuthOutcomeType.onboarding,
                email: fbUser.email,
                name: fbUser.displayName,
              );
            }
            await _storage.saveToken(data['session_token'] as String);
            return AuthOutcome(
              AuthOutcomeType.authenticated,
              email: fbUser.email,
              name: fbUser.displayName,
            );
          }
        }
      }
    } catch (e, st) {
      AppLogger.error('AUTH', 'could not restore the session', e, st);
    }

    return const AuthOutcome(AuthOutcomeType.cancelled);
  }

  Future<bool> hasSession() async {
    final outcome = await checkSession();
    return outcome.type == AuthOutcomeType.authenticated;
  }

  /// True when [token] is a well-formed JWT that has not expired (10s leeway).
  /// Decodes only the `exp` claim locally — no signature check (the server stays the
  /// final authority via 401 on real calls). A token with no `exp` is treated as
  /// valid; a malformed token is invalid so we fall back to Firebase silent restore.
  bool _isTokenValid(String token) {
    try {
      final parts = token.split('.');
      if (parts.length != 3) return false;
      var payload = parts[1].replaceAll('-', '+').replaceAll('_', '/');
      while (payload.length % 4 != 0) {
        payload += '=';
      }
      final map =
          jsonDecode(utf8.decode(base64.decode(payload))) as Map<String, dynamic>;
      final exp = map['exp'];
      if (exp is! num) return true; // no exp claim → let the server decide
      final expiryMs = exp.toInt() * 1000;
      return DateTime.now().millisecondsSinceEpoch < (expiryMs - 10000);
    } catch (e) {
      AppLogger.warn('AUTH', 'saved token is malformed', e);
      return false;
    }
  }

  Future<void> signOut() async {
    // Remove this device first, while the token still works, so the old
    // account's pushes stop arriving here. Offline or slow: sign out anyway.
    try {
      await _api.delete<void>('/auth/session/current').timeout(const Duration(seconds: 6));
    } catch (e) {
      AppLogger.warn('AUTH', 'server did not confirm the logout', e);
    }
    _onSignedOut?.call();
    await _storage.clearSession();
    try {
      await _google.signOut();
      await FirebaseAuth.instance.signOut();
    } catch (e) {
      AppLogger.warn('AUTH', 'Google/Firebase sign-out failed', e);
    }
  }
}
