import 'package:flutter_test/flutter_test.dart';
import 'package:pigeon_system/features/settings/presentation/widgets/profile_view.dart';

void main() {
  test('compactCount shortens views and likes', () {
    expect(
      [0, 999, 1000, 1234, 12800, 152300, 999499, 999500, 2500000].map(compactCount),
      ['0', '999', '1K', '1.2K', '12.8K', '152K', '999K', '1M', '2.5M'],
    );
  });
}
