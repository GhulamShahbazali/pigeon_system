import 'package:dio/dio.dart';
import 'app_logger.dart';

/// Logs every API call once it ends: how long it took, how much came back, or
/// exactly why it failed.
class ApiLogInterceptor extends Interceptor {
  static const _startedAt = 'log_started_at';

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    options.extra[_startedAt] = DateTime.now();
    handler.next(options);
  }

  @override
  void onResponse(Response<dynamic> response, ResponseInterceptorHandler handler) {
    AppLogger.ok('API', '${_call(response.requestOptions, response.statusCode)} · ${_size(response.data)}');
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    final options = err.requestOptions;
    AppLogger.error('API', '${_call(options, err.response?.statusCode)} · ${_reason(err)}');
    // The names are enough to spot a missing field; the values can be private.
    final sent = options.data;
    if (sent is Map && sent.isNotEmpty) AppLogger.info('API', 'sent fields: ${sent.keys.join(', ')}');
    handler.next(err);
  }

  String _call(RequestOptions options, int? status) {
    final uri = options.uri;
    final path = uri.path.replaceFirst(RegExp('^/v1'), '');
    final query = uri.hasQuery ? '?${uri.query}' : '';
    final started = options.extra[_startedAt];
    final took = started is DateTime ? ' in ${DateTime.now().difference(started).inMilliseconds}ms' : '';
    return '${options.method} $path$query → ${status ?? 'no answer'}$took';
  }

  String _size(dynamic body) {
    final data = body is Map && body.containsKey('data') ? body['data'] : body;
    return switch (data) {
      final List<dynamic> list => '${list.length} items',
      null || '' => 'empty',
      _ => 'ok',
    };
  }

  String _reason(DioException e) {
    final body = e.response?.data;
    final error = body is Map ? body['error'] : null;
    if (error is Map) {
      final details = error['details'];
      final fields = details is Map ? details['fields'] : null;
      return [
        '${error['code']}: ${error['message']}',
        if (fields != null) 'fields: $fields',
        if (error['request_id'] != null) 'request ${error['request_id']}',
      ].join(' · ');
    }
    return switch (e.type) {
      DioExceptionType.connectionTimeout ||
      DioExceptionType.sendTimeout ||
      DioExceptionType.receiveTimeout =>
        'server too slow (${e.type.name})',
      DioExceptionType.connectionError => 'no connection to ${e.requestOptions.uri.host} · ${e.error}',
      _ => '${e.type.name} · ${e.error ?? e.message}',
    };
  }
}
