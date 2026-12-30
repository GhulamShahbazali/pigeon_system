import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pigeon_system/core/localization/locale_cubit.dart';
import 'package:pigeon_system/core/widgets/twelve_hour_clock.dart';

void main() {
  for (final lang in AppLanguage.values) {
    testWidgets('a phone set to 24 hours gets the AM and PM clock in ${lang.name}', (tester) async {
      tester.platformDispatcher.alwaysUse24HourFormatTestValue = true;
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      TimeOfDay? picked;
      await tester.pumpWidget(MaterialApp(
        locale: lang.locale,
        supportedLocales: [for (final l in AppLanguage.values) l.locale],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        builder: (_, child) => TwelveHourClock(child: child!),
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async =>
                picked = await showTimePicker(context: context, initialTime: const TimeOfDay(hour: 20, minute: 44)),
            child: const Text('open'),
          ),
        ),
      ));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      final words = MaterialLocalizations.of(tester.element(find.byType(TimePickerDialog)));
      expect(find.text(words.anteMeridiemAbbreviation), findsOneWidget);
      expect(find.text(words.postMeridiemAbbreviation), findsOneWidget);

      await tester.tap(find.text(words.okButtonLabel));
      await tester.pumpAndSettle();
      expect(picked, const TimeOfDay(hour: 20, minute: 44)); // 8:44 PM stays the evening
    });
  }
}
