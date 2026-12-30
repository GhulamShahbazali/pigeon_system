import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_avatar.dart';
import '../../../../core/widgets/search_page.dart';
import '../../data/records_repository.dart';

/// Finds live records by flyer; shows everyone live now until the user types.
class RecordsSearchScreen extends StatelessWidget {
  const RecordsSearchScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final repo = sl<RecordsRepository>();
    return SearchPage<List<LiveRecordPreviewModel>>(
      title: s.searchTitle,
      hint: s.searchNameHint,
      load: (q) => q.isEmpty ? repo.getLiveNow(limit: 50) : repo.searchLive(q),
      builder: (context, query, records) {
        if (records.isEmpty) return SearchEmpty(query.isEmpty ? s.noLiveFlyers : s.noLiveFlyersFound);
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
          children: [
            Text('${s.liveNow} (${records.length})', style: AppTextStyles.labelUppercase),
            const SizedBox(height: 10),
            for (final r in records) _LiveFlyerRow(r),
          ],
        );
      },
    );
  }
}

class _LiveFlyerRow extends StatelessWidget {
  final LiveRecordPreviewModel record;
  const _LiveFlyerRow(this.record);

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final owner = record.owner;
    final name = owner?.displayName ?? s.flyer;
    final username = owner?.username ?? '';
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: AppColors.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppColors.line),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.push('/records/live/${record.id}?loftName=${Uri.encodeQueryComponent(s.loftOf(name))}'),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                AppAvatar(name: name, imageUrl: owner?.photoUrl, size: 44),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(name,
                                maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.bodyBold),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            width: 7,
                            height: 7,
                            decoration: const BoxDecoration(color: AppColors.danger, shape: BoxShape.circle),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        [
                          if (username.isNotEmpty) '@$username',
                          s.landedOf(record.returnedCount, record.totalPigeons),
                        ].join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.caption.copyWith(color: AppColors.mut),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(formatRaceDuration(record.totalAvgSeconds), style: AppTextStyles.h4),
                    Text(s.average, style: AppTextStyles.caption.copyWith(color: AppColors.mut, fontSize: 10)),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
