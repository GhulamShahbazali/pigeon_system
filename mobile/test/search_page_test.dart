import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pigeon_system/core/local_storage/secure_storage_service.dart';
import 'package:pigeon_system/core/localization/locale_cubit.dart';
import 'package:pigeon_system/core/result/result.dart';
import 'package:pigeon_system/core/widgets/search_page.dart';

void main() {
  late List<String> queries;
  late Map<String, Completer<Result<String>>> replies;

  Widget page() => BlocProvider(
        create: (_) => LocaleCubit(SecureStorageService()),
        child: MaterialApp(
          home: SearchPage<String>(
            title: 'Search',
            hint: 'hint',
            load: (q) {
              queries.add(q);
              return (replies[q] = Completer<Result<String>>()).future;
            },
            builder: (_, query, data) => Text('[$query] $data'),
          ),
        ),
      );

  setUp(() {
    queries = [];
    replies = {};
  });

  testWidgets('waits for typing to pause and drops a leading @', (tester) async {
    await tester.pumpWidget(page());
    await tester.enterText(find.byType(TextField), '@a');
    await tester.pump(const Duration(milliseconds: 100));
    await tester.enterText(find.byType(TextField), '@ali');
    await tester.pump(const Duration(milliseconds: 400));
    expect(queries, ['', 'ali']);
  });

  testWidgets('ignores a slow answer to an older query', (tester) async {
    await tester.pumpWidget(page());
    await tester.enterText(find.byType(TextField), 'ali');
    await tester.pump(const Duration(milliseconds: 400));
    replies['ali']!.complete(const Success('new'));
    await tester.pump();
    replies['']!.complete(const Success('old'));
    await tester.pump();
    expect(find.text('[ali] new'), findsOneWidget);
  });

  testWidgets('shows a failure and can retry', (tester) async {
    await tester.pumpWidget(page());
    replies['']!.complete(const FailureResult(message: 'offline'));
    await tester.pump();
    expect(find.text('offline'), findsOneWidget);
    await tester.tap(find.byType(TextButton));
    await tester.pump();
    expect(queries, ['', '']);
  });
}
