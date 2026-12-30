import 'dart:async';
import 'package:flutter/foundation.dart';
import '../../config/env/app_env.dart';
import '../logging/app_logger.dart';
import '../network/api_client.dart';
import '../result/result.dart';
import 'app_dialog.dart';

/// Asks the server which dialogs to show: warnings, updates, suspension and
/// maintenance. When the server cannot be reached nothing changes on screen.
class AppStatusService extends ChangeNotifier {
  final ApiClient _api;
  final String version;

  AppStatusService(this._api, {this.version = AppEnv.appVersion});

  /// The server no longer accepts this session (signed out from the panel, or deleted).
  VoidCallback? onSessionEnded;

  AppInfo info = const AppInfo();

  /// The server has answered at least once.
  bool loaded = false;
  List<AppDialog> _dialogs = const [];
  final Set<String> _closed = {};
  bool _updateLater = false;
  bool _signedIn = false;
  int _request = 0;
  Timer? _untilTimer;

  /// The one to show now, or null.
  AppDialog? get current {
    for (final d in _dialogs) {
      if (_closed.contains(d.id)) continue;
      if (_updateLater && d.type == AppDialogType.update && d.dismissible) continue;
      return d;
    }
    return null;
  }

  /// Someone signed in or out: the old person's dialogs go away at once.
  Future<void> setSignedIn(bool signedIn) {
    if (_signedIn != signedIn) {
      _signedIn = signedIn;
      _dialogs = const [];
      notifyListeners();
    }
    return refresh();
  }

  Future<void> refresh() async {
    final request = ++_request;
    final result = await _api.get<Map<String, dynamic>>(
      _signedIn ? '/app/me/status' : '/app/status',
      queryParameters: {
        'platform': defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android',
        'version': version,
      },
      fromJson: (d) => (d as Map).cast<String, dynamic>(),
    );
    if (request != _request) return; // a newer answer is on its way
    switch (result) {
      case Success(data: final data):
        info = AppInfo.fromJson(data);
        loaded = true;
        _dialogs = [
          for (final d in data['dialogs'] as List? ?? const [])
            if (AppDialog.fromJson((d as Map).cast<String, dynamic>()) case final dialog?) dialog,
        ];
        _openAgainWhenOver();
        notifyListeners();
      case FailureResult(statusCode: 401) when _signedIn:
        AppLogger.warn('APP', 'the server ended this session');
        onSessionEnded?.call();
      case FailureResult(message: final message):
        AppLogger.warn('APP', 'app status not loaded', message);
    }
  }

  /// They tapped "I understand", "OK" or "Later".
  Future<void> close(AppDialog dialog) async {
    if (!dialog.dismissible) return;
    if (dialog.type == AppDialogType.update) _updateLater = true;
    final id = dialog.id;
    if (id != null) _closed.add(id);
    notifyListeners();
    // Not received: the dialog simply comes back the next time the app starts.
    if (id != null) await _api.post<dynamic>('/app/notices/$id/ack');
  }

  /// A suspension ends while the app is open.
  void _openAgainWhenOver() {
    _untilTimer?.cancel();
    final until = _dialogs.firstOrNull?.until;
    if (until == null) return;
    final left = until.difference(DateTime.now());
    if (left > const Duration(days: 1)) return; // asked again on resume anyway
    _untilTimer = Timer((left.isNegative ? Duration.zero : left) + const Duration(seconds: 2), refresh);
  }

  @override
  void dispose() {
    _untilTimer?.cancel();
    super.dispose();
  }
}
