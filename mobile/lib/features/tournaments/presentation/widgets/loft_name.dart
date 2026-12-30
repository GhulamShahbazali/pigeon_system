import 'package:flutter/material.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';

/// A participant's name with their loft number: the order in which they joined
/// the tournament, not their position.
class LoftName extends StatelessWidget {
  final String name;

  /// Null when the server is too old to send it.
  final int? number;

  const LoftName({super.key, required this.name, required this.number});

  @override
  Widget build(BuildContext context) => Wrap(
        spacing: 8,
        runSpacing: 3,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(name, style: AppTextStyles.bodyBold),
          if (number != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(color: AppColors.brand50, borderRadius: BorderRadius.circular(8)),
              child: Text(
                AppStrings.of(context).loftNumber(number!),
                style: AppTextStyles.captionBold.copyWith(color: AppColors.brand),
              ),
            ),
        ],
      );
}
