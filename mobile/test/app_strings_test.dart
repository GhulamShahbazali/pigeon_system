import 'package:flutter_test/flutter_test.dart';
import 'package:pigeon_system/core/localization/app_strings.dart';
import 'package:pigeon_system/core/localization/locale_cubit.dart';

void main() {
  const en = AppStrings(AppLanguage.english);
  const ur = AppStrings(AppLanguage.urdu);

  test('server errors are translated, English keeps the exact message', () {
    expect(en.serverError('forbidden', 'Only the owner can end'), 'Only the owner can end');
    expect(ur.serverError('forbidden', 'Only the owner can end'), ur.errorNotAllowed);
    expect(ur.serverError('conflict', 'Username already taken'), ur.errorUsernameTaken);
    expect(
      ur.serverError('unprocessable',
          'The tournament has started — participants can no longer be removed'),
      ur.errorTournamentStartedRemove,
    );
    expect(ur.serverError(null, 'boom'), ur.errorGeneric);
  });

  test('days and dates follow the language', () {
    expect([en.daysCount(1), en.daysCount(3), ur.daysCount(3)], ['1 day', '3 days', '3 دن']);
    expect([en.dayMonth(DateTime(2026, 12, 30)), ur.dayMonth(DateTime(2026, 12, 30))],
        ['30 Dec', '30 دسمبر']);
  });
}
