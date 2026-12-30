import 'dart:ui';
import 'package:flutter/material.dart';
import '../../../../core/logging/app_logger.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/pigeon_watermark.dart';

/// The photo of a post: never cut, and never higher than half the screen. Beside
/// a tall photo the same photo shows blurred. [name] says in the log which one
/// did not load.
class FullPhoto extends StatelessWidget {
  final ImageProvider image;
  final String name;

  const FullPhoto({super.key, required this.image, required this.name});

  static Widget _placeholder(Widget child) => Container(
        height: 240,
        width: double.infinity,
        decoration: const BoxDecoration(gradient: AppColors.heroMeshSky),
        child: Center(child: child),
      );

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Stack(
          children: [
            Positioned.fill(
              child: ImageFiltered(
                imageFilter: ImageFilter.blur(sigmaX: 24, sigmaY: 24, tileMode: TileMode.clamp),
                child: Image(image: image, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox.shrink()),
              ),
            ),
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height / 2),
              child: Image(
                image: image,
                width: double.infinity,
                fit: BoxFit.contain,
                loadingBuilder: (_, child, progress) => progress == null
                    ? child
                    : _placeholder(const SizedBox(
                        width: 26,
                        height: 26,
                        child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white),
                      )),
                errorBuilder: (_, error, __) {
                  AppLogger.image(name, error);
                  return _placeholder(const PigeonWatermark(width: 108, height: 108, color: Color(0xE6FFFFFF)));
                },
              ),
            ),
          ],
        ),
      );
}
