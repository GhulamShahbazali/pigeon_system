import 'package:flutter/widgets.dart';

/// Shows every time and clock below it with AM and PM, also on phones that are
/// set to the 24-hour format.
class TwelveHourClock extends StatelessWidget {
  final Widget child;

  const TwelveHourClock({super.key, required this.child});

  @override
  Widget build(BuildContext context) =>
      MediaQuery(data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: false), child: child);
}
