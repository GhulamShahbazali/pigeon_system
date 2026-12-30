import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:pigeon_system/config/env/app_env.dart';
import 'package:pigeon_system/core/app_status/app_status_gate.dart';
import 'package:pigeon_system/core/app_status/app_status_service.dart';
import 'package:pigeon_system/core/localization/app_strings.dart';
import 'package:pigeon_system/core/localization/locale_cubit.dart';
import 'package:pigeon_system/core/local_storage/secure_storage_service.dart';
import 'package:pigeon_system/core/network/api_client.dart';
import 'package:pigeon_system/core/result/result.dart';

class _Api implements ApiClient {
  Result<Map<String, dynamic>> answer = const FailureResult(message: 'offline');
  final asked = <String>[];
  final posted = <String>[];
  Completer<void>? hold;

  void dialogs(List<Map<String, dynamic>> list, {Map<String, dynamic> more = const {}}) =>
      answer = Success({'dialogs': list, ...more});

  @override
  Future<Result<T>> get<T>(String path,
      {Map<String, dynamic>? queryParameters, T Function(dynamic data)? fromJson}) async {
    asked.add('$path ${queryParameters?['version']}');
    final now = answer;
    await hold?.future;
    return switch (now) {
      Success(data: final d) => Success(fromJson!(d)),
      FailureResult(message: final m, statusCode: final c) => FailureResult(message: m, statusCode: c),
    };
  }

  @override
  Future<Result<T>> post<T>(String path,
      {dynamic data, Map<String, dynamic>? queryParameters, T Function(dynamic data)? fromJson}) async {
    posted.add(path);
    return FailureResult(message: 'offline');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Map<String, dynamic> dialog(String type, {String? id, bool dismissible = true, String? message, String? until}) =>
    {'type': type, 'id': id, 'title': null, 'message': message, 'dismissible': dismissible, 'until': until, 'url': null};

void main() {
  late _Api api;
  late AppStatusService status;
  var signedOut = 0;
  var tapped = 0;

  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  setUp(() {
    api = _Api();
    status = AppStatusService(api);
    signedOut = tapped = 0;
  });

  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(BlocProvider(
      create: (_) => LocaleCubit(SecureStorageService()),
      child: MaterialApp(
        builder: (_, child) => AppStatusGate(status: status, onSignOut: () => signedOut++, child: child!),
        home: Scaffold(body: TextButton(onPressed: () => tapped++, child: const Text('under'))),
      ),
    ));
    await status.setSignedIn(true);
    await tester.pump();
  }

  testWidgets('a warning blocks the app until "I understand"', (tester) async {
    api.dialogs([dialog('warning', id: 'w1', message: 'Please stop')]);
    await open(tester);
    expect(find.text('Please stop'), findsOneWidget);
    await tester.tap(find.text('under'), warnIfMissed: false);
    expect(tapped, 0);

    await tester.tap(find.text('I understand'));
    await tester.pump();
    expect(find.text('Please stop'), findsNothing);
    expect(api.posted, ['/app/notices/w1/ack']);
    await tester.tap(find.text('under'));
    expect(tapped, 1);

    // The acknowledgement never arrived: it does not come back in this session.
    await status.refresh();
    await tester.pump();
    expect(find.text('Please stop'), findsNothing);
  });

  testWidgets('two notices show one after the other', (tester) async {
    api.dialogs([dialog('warning', id: 'a', message: 'First'), dialog('message', id: 'b', message: 'Second')]);
    await open(tester);
    expect(find.text('Second'), findsNothing);
    await tester.tap(find.text('I understand'));
    await tester.pump();
    expect(find.text('Second'), findsOneWidget);
  });

  testWidgets('an optional update can wait, a forced one cannot', (tester) async {
    api.dialogs([dialog('update')]);
    await open(tester);
    await tester.tap(find.text('Later'));
    await tester.pump();
    await status.refresh();
    await tester.pump();
    expect(find.text('Update now'), findsNothing);

    api.dialogs([dialog('update', dismissible: false)]);
    await status.refresh();
    await tester.pump();
    expect(find.text('Update now'), findsOneWidget);
    expect(find.text('Later'), findsNothing);
  });

  testWidgets('a suspended person sees until when and can only sign out', (tester) async {
    api.dialogs([dialog('suspended', dismissible: false, until: '2999-01-05T10:00:00.000Z')]);
    await open(tester);
    expect(find.textContaining('You can come back on'), findsOneWidget);
    expect(find.text('Contact us'), findsNothing); // no support number set
    await tester.tap(find.text('Log out'));
    expect(signedOut, 1);
  });

  testWidgets('a long message on a small phone scrolls instead of overflowing', (tester) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    api.dialogs([dialog('warning', id: 'w', message: 'Bohat lamba paigham. ' * 60)]);
    await open(tester);
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.text('I understand'));
    await tester.tap(find.text('I understand'));
    await tester.pump();
    expect(status.current, isNull);
  });

  test('no answer from the server shows nothing and keeps what is there', () async {
    await status.setSignedIn(true);
    expect(status.current, isNull);
    api.dialogs([dialog('blocked', dismissible: false)]);
    await status.refresh();
    api.answer = const FailureResult(message: 'offline');
    await status.refresh();
    expect(status.current, isNotNull);
  });

  test('a session the server ended signs out, a visitor is left alone', () async {
    var ended = 0;
    status.onSessionEnded = () => ended++;
    api.answer = const FailureResult(message: 'no', statusCode: 401);
    await status.refresh();
    expect(ended, 0);
    await status.setSignedIn(true);
    expect(ended, 1);
  });

  test('the next person does not see the last one\'s dialog, even from a late answer', () async {
    api.dialogs([dialog('warning', id: 'w1', message: 'For the first')]);
    api.hold = Completer();
    final late = status.setSignedIn(true);
    api.dialogs([]);
    final next = status.setSignedIn(false);
    api.hold!.complete();
    await Future.wait([late, next]);
    expect(status.current, isNull);
    expect(api.asked, ['/app/me/status ${AppEnv.appVersion}', '/app/status ${AppEnv.appVersion}']);
  });

  test('a kind of dialog this version does not know is skipped', () async {
    api.dialogs([dialog('something_new'), dialog('message', id: 'm', message: 'Hi')]);
    await status.refresh();
    expect(status.current?.id, 'm');
  });

  test('the version sent to the server is the version of the app', () {
    final line = File('pubspec.yaml').readAsLinesSync().firstWhere((l) => l.startsWith('version:'));
    expect(line, startsWith('version: ${AppEnv.appVersion}+'));
  });

  test('server refusals are explained in every language', () {
    for (final lang in AppLanguage.values) {
      final s = AppStrings(lang);
      for (final code in ['account_suspended', 'account_deleted', 'feature_off']) {
        expect(s.serverError(code, 'raw'), isNot(anyOf('raw', s.errorGeneric)));
      }
    }
  });
}
