import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// One-line logs for the debug console, silent in release builds:
///
///     12:30:01 ✅ [API] GET /tournaments?tab=all → 200 in 312ms · 20 items
///     12:30:02 ❌ [API] GET /posts → 401 in 90ms · unauthenticated: Missing token
///
/// Never log tokens, passwords, emails or what people write to each other.
class AppLogger {
  AppLogger._();

  static final Set<String> _alreadySaid = {};

  static void ok(String tag, String message) => _write('✅', tag, message);
  static void info(String tag, String message) => _write('🔹', tag, message);
  static void warn(String tag, String message, [Object? error]) =>
      _write('⚠️', tag, error == null ? message : '$message · $error');

  static void error(String tag, String message, [Object? error, StackTrace? stack]) {
    _write('❌', tag, error == null ? message : '$message · $error');
    if (stack == null || kReleaseMode) return;
    final frames = stack.toString().trim().split('\n');
    // Our own code is what helps; fall back to the top when none of it is there.
    final ours = frames.where((f) => f.contains('package:pigeon_system/')).toList();
    for (final frame in (ours.isEmpty ? frames : ours).take(6)) {
      debugPrint('            ↳ ${frame.trim()}');
    }
  }

  /// A picture that did not load.
  static void image(String url, Object error) => _once('IMAGE', url, error);

  /// A value from the server that could not be shown as it should.
  static void badValue(String name, Object? value, Object error) => _once('DATA', 'bad $name "$value"', error);

  /// Said once: these come from build methods, which run again and again.
  static void _once(String tag, String message, Object error) {
    if (_alreadySaid.add('$tag $message')) warn(tag, message, error);
  }

  static void _write(String mark, String tag, String message) {
    if (kReleaseMode) return;
    debugPrint('${DateTime.now().toIso8601String().substring(11, 19)} $mark [$tag] $message');
  }

  /// Catches everything nobody else caught: widget errors, async errors and
  /// errors inside blocs.
  static void catchUnhandled() {
    final showDetails = FlutterError.onError;
    FlutterError.onError = (details) {
      error('UI', details.context?.toDescription() ?? 'error in a widget', details.exception, details.stack);
      showDetails?.call(details);
    };
    PlatformDispatcher.instance.onError = (e, stack) {
      error('APP', 'unhandled error', e, stack);
      return true;
    };
    Bloc.observer = _BlocErrors();
  }
}

class _BlocErrors extends BlocObserver {
  @override
  void onError(BlocBase<dynamic> bloc, Object error, StackTrace stackTrace) {
    AppLogger.error('STATE', '${bloc.runtimeType} failed', error, stackTrace);
    super.onError(bloc, error, stackTrace);
  }
}

/// Logs which screen is open, so the lines after it have a place.
class ScreenLogger extends NavigatorObserver {
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) => _log('opened', route);

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) => _log('closed', route);

  void _log(String what, Route<dynamic> route) {
    final name = route.settings.name;
    if (name != null) AppLogger.info('SCREEN', '$what $name');
  }
}
