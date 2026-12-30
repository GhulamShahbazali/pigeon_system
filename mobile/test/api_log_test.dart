import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pigeon_system/core/local_storage/secure_storage_service.dart';
import 'package:pigeon_system/core/network/api_client.dart';

class _Token extends SecureStorageService {
  @override
  Future<String?> getToken() async => 'secret-token';
}

class _Server implements HttpClientAdapter {
  final ResponseBody Function() answer;
  _Server(this.answer);

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? body, Future<void>? cancel) async =>
      answer();

  @override
  void close({bool force = false}) {}
}

ApiClient _api(int status, Object body) => ApiClient(
      storage: _Token(),
      dio: Dio(BaseOptions(baseUrl: 'https://example.test/v1'))
        ..httpClientAdapter = _Server(() => ResponseBody.fromString(
              jsonEncode(body),
              status,
              headers: {
                Headers.contentTypeHeader: [Headers.jsonContentType],
              },
            )),
    );

void main() {
  final lines = <String>[];
  final original = debugPrint;

  setUp(() {
    lines.clear();
    debugPrint = (message, {wrapWidth}) => lines.add(message ?? '');
  });
  tearDown(() => debugPrint = original);

  test('a good call says what came back', () async {
    await _api(200, {'data': [1, 2]}).get<List<dynamic>>('/tournaments', queryParameters: {'tab': 'all'});
    expect(lines.single, contains('✅ [API] GET /tournaments?tab=all → 200'));
    expect(lines.single, contains('2 items'));
  });

  test('a refused call says why, without the token or what was typed', () async {
    final result = await _api(422, {
      'error': {'code': 'validation_failed', 'message': 'Invalid request', 'request_id': 'r-1'},
    }).post<void>('/posts', data: {'caption': 'my private words'});

    expect(result.isSuccess, isFalse);
    final log = lines.join('\n');
    expect(log, contains('❌ [API] POST /posts → 422'));
    expect(log, contains('validation_failed: Invalid request · request r-1'));
    expect(log, contains('sent fields: caption'));
    expect(log, isNot(contains('secret-token')));
    expect(log, isNot(contains('my private words')));
  });

  test('data in an unexpected shape is logged with where it broke', () async {
    final result = await _api(200, {
      'data': {'count': 'many'},
    }).get<int>('/unread', fromJson: (d) => (d as Map)['count'] as int);

    expect(result.isSuccess, isFalse);
    final log = lines.join('\n');
    expect(log, contains('❌ [DATA] GET /unread · could not read the data'));
    expect(log, contains("type 'String' is not a subtype of type 'int'"));
    expect(log, contains('↳'));
  });
}
