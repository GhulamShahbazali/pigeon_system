import 'package:flutter/material.dart';
import '../../../../config/env/app_env.dart';
import '../../../../core/logging/app_logger.dart';

/// Fills its [Stack] with the tournament's cover photo, darkened so white text
/// stays readable, or with [fallback] when there is no photo or it fails to load.
class TournamentCover extends StatelessWidget {
  final String? url;
  final Widget fallback;

  const TournamentCover({super.key, required this.url, required this.fallback});

  @override
  Widget build(BuildContext context) {
    final resolved = AppEnv.resolveMediaUrl(url) ?? '';
    return Positioned.fill(
      child: resolved.isEmpty
          ? fallback
          : Image.network(
              resolved,
              fit: BoxFit.cover,
              color: const Color(0x73000000),
              colorBlendMode: BlendMode.darken,
              errorBuilder: (_, e, __) {
                AppLogger.image(resolved, e);
                return fallback;
              },
            ),
    );
  }
}
