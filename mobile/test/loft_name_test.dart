import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pigeon_system/core/local_storage/secure_storage_service.dart';
import 'package:pigeon_system/core/localization/locale_cubit.dart';
import 'package:pigeon_system/features/tournaments/presentation/widgets/loft_name.dart';

void main() {
  testWidgets('fits a narrow row, and an old server shows no number', (tester) async {
    for (final n in [null, 7, 128]) {
      await tester.pumpWidget(BlocProvider(
        create: (_) => LocaleCubit(SecureStorageService()),
        child: MaterialApp(
          home: Scaffold(
            body: Row(children: [
              SizedBox(width: 120, child: LoftName(name: 'Sohail Butt with a rather long loft name', number: n)),
            ]),
          ),
        ),
      ));
      expect(tester.takeException(), isNull);
      expect(find.byType(Text), findsNWidgets(n == null ? 1 : 2));
    }
    expect(find.text('Loft no. 128'), findsOneWidget);
  });
}
