import 'package:flutter/material.dart';
import 'google_ad_widgets.dart';

/// For a screen opened without the router. Use it instead of MaterialPageRoute,
/// which has no name: the banner, the ads on the way and the log need one.
class ScreenRoute<T> extends MaterialPageRoute<T> {
  /// [path] as in the router. [banner] is the name the panel knows the screen
  /// by; null for a form or a video, which never have one.
  ScreenRoute(String path, {String? banner, required WidgetBuilder builder})
      : super(
          settings: RouteSettings(name: path),
          builder: banner == null ? builder : (context) => WithBanner(screen: banner, child: builder(context)),
        );
}
