import 'package:flutter/foundation.dart';
import 'package:dio/dio.dart';
import '../../config/env/app_env.dart';
import '../local_storage/secure_storage_service.dart';
import '../result/result.dart';
import '../../core/localization/app_strings.dart';
import '../logging/api_log_interceptor.dart';
import '../logging/app_logger.dart';

class ApiClient {
  late final Dio _dio;
  final SecureStorageService _storage;

  /// The server refused the account itself: suspended, blocked or signed out.
  void Function()? onAccountRefused;

  ApiClient({required SecureStorageService storage, Dio? dio})
      : _storage = storage {
    _dio = dio ??
        Dio(
          BaseOptions(
            baseUrl: AppEnv.baseUrl,
            // Generous timeouts: the free Render instance can cold-start (~30–50s)
            // on the first request after it has been idle.
            connectTimeout: const Duration(seconds: 60),
            receiveTimeout: const Duration(seconds: 60),
            headers: {
              'Content-Type': 'application/json; charset=utf-8',
              'Accept': 'application/json',
            },
          ),
        );

    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final token = await _storage.getToken();
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          return handler.next(options);
        },
      ),
    );
    _dio.interceptors.add(ApiLogInterceptor());
  }

  Future<Result<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    T Function(dynamic data)? fromJson,
  }) async {
    try {
      final response = await _dio.get(path, queryParameters: queryParameters);
      return _handleResponse<T>(response, fromJson);
    } on DioException catch (e) {
      if (e.type == DioExceptionType.connectionError && _canFallback()) {
        _switchBaseUrl();
        try {
          final res = await _dio.get(path, queryParameters: queryParameters);
          return _handleResponse<T>(res, fromJson);
        } catch (_) {}
      }
      return _handleError<T>(e);
    } catch (e, stack) {
      return _unreadable<T>('GET', path, e, stack);
    }
  }

  Future<Result<T>> post<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    T Function(dynamic data)? fromJson,
  }) async {
    try {
      final response = await _dio.post(path, data: data, queryParameters: queryParameters);
      return _handleResponse<T>(response, fromJson);
    } on DioException catch (e) {
      if (e.type == DioExceptionType.connectionError && _canFallback()) {
        _switchBaseUrl();
        try {
          final res = await _dio.post(path, data: data, queryParameters: queryParameters);
          return _handleResponse<T>(res, fromJson);
        } catch (_) {}
      }
      return _handleError<T>(e);
    } catch (e, stack) {
      return _unreadable<T>('POST', path, e, stack);
    }
  }

  /// Upload a single file as multipart/form-data (e.g. chat voice/image/video).
  /// Returns the parsed `{data}` envelope via [fromJson].
  Future<Result<T>> upload<T>(
    String path, {
    required String filePath,
    String field = 'file',
    Map<String, dynamic>? fields,
    T Function(dynamic data)? fromJson,
  }) async {
    try {
      final form = FormData.fromMap({
        ...?fields,
        field: await MultipartFile.fromFile(filePath),
      });
      final response = await _dio.post(
        path,
        data: form,
        options: Options(headers: {'Content-Type': 'multipart/form-data'}),
      );
      return _handleResponse<T>(response, fromJson);
    } on DioException catch (e) {
      return _handleError<T>(e);
    } catch (e, stack) {
      return _unreadable<T>('POST', path, e, stack);
    }
  }

  // Only toggle localhost↔LAN-IP for LOCAL dev. On the live backend there is no
  // localhost to fall back to, so never rewrite the base URL.
  bool _canFallback() => !kIsWeb && !AppEnv.useLiveBackend;

  void _switchBaseUrl() {
    final current = _dio.options.baseUrl;
    if (current.contains('127.0.0.1') || current.contains('localhost')) {
      _dio.options.baseUrl = 'http://${AppEnv.machineIp}:3000/v1';
    } else {
      _dio.options.baseUrl = 'http://127.0.0.1:3000/v1';
    }
  }

  Future<Result<T>> patch<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    T Function(dynamic data)? fromJson,
  }) async {
    try {
      final response = await _dio.patch(path, data: data, queryParameters: queryParameters);
      return _handleResponse<T>(response, fromJson);
    } on DioException catch (e) {
      if (e.type == DioExceptionType.connectionError && _canFallback()) {
        _switchBaseUrl();
        try {
          final res = await _dio.patch(path, data: data, queryParameters: queryParameters);
          return _handleResponse<T>(res, fromJson);
        } catch (_) {}
      }
      return _handleError<T>(e);
    } catch (e, stack) {
      return _unreadable<T>('PATCH', path, e, stack);
    }
  }

  Future<Result<T>> delete<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    T Function(dynamic data)? fromJson,
  }) async {
    try {
      final response = await _dio.delete(path, data: data, queryParameters: queryParameters);
      return _handleResponse<T>(response, fromJson);
    } on DioException catch (e) {
      return _handleError<T>(e);
    } catch (e, stack) {
      return _unreadable<T>('DELETE', path, e, stack);
    }
  }

  Result<T> _handleResponse<T>(Response response, T Function(dynamic data)? fromJson) {
    final body = response.data;
    if (body is Map<String, dynamic> && body.containsKey('data')) {
      final payload = body['data'];
      if (fromJson != null) {
        return Success(fromJson(payload));
      }
      return Success(payload as T);
    }

    if (fromJson != null) {
      return Success(fromJson(body));
    }
    return Success(body as T);
  }

  /// The server answered, but not in the shape the app expects (or, for an
  /// upload, the file could not be read).
  Result<T> _unreadable<T>(String method, String path, Object e, StackTrace stack) {
    AppLogger.error('DATA', '$method $path · could not read the data', e, stack);
    return FailureResult(message: AppStrings.current.errorGeneric);
  }

  Result<T> _handleError<T>(DioException e) {
    final s = AppStrings.current;
    String message = s.errorGeneric;
    String? code;

    if (e.response != null && e.response?.data is Map<String, dynamic>) {
      final err = e.response!.data['error'];
      if (err is Map<String, dynamic>) {
        code = err['code']?.toString();
        message = s.serverError(code, err['message']?.toString() ?? message);
        final path = e.requestOptions.path;
        final own = path.startsWith('/app/') || path.startsWith('/auth/');
        if (!own && (code == 'account_suspended' || e.response!.statusCode == 401)) onAccountRefused?.call();
      }
    } else if (e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.receiveTimeout) {
      message = s.errorTimeout;
    } else if (e.type == DioExceptionType.connectionError) {
      message = s.errorNoConnection;
    }

    return FailureResult<T>(
      message: message,
      code: code,
      statusCode: e.response?.statusCode,
    );
  }
}
