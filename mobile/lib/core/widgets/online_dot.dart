import 'package:flutter/material.dart';
import '../localization/app_strings.dart';
import '../theme/app_colors.dart';

/// Small green circle shown beside the name of someone who is online.
class OnlineDot extends StatelessWidget {
  const OnlineDot({super.key});

  @override
  Widget build(BuildContext context) => Semantics(
        label: AppStrings.current.onlineLabel,
        child: Container(
          width: 9,
          height: 9,
          margin: const EdgeInsets.only(left: 6),
          decoration: const BoxDecoration(color: AppColors.ok, shape: BoxShape.circle),
        ),
      );
}
