import 'package:flutter/material.dart';
import '../../../../core/ads/screen_route.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/result/result.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_shadows.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_button.dart';
import '../../data/records_repository.dart';
import '../widgets/add_landing_sheet.dart';
import 'live_record_screen.dart';
import '../../../../core/localization/app_strings.dart';

/// The owner's view of a record that is not live: private, or already ended.
class PrivateRecordDetailScreen extends StatefulWidget {
  final String recordId;

  const PrivateRecordDetailScreen({super.key, required this.recordId});

  @override
  State<PrivateRecordDetailScreen> createState() => _PrivateRecordDetailScreenState();
}

class _PrivateRecordDetailScreenState extends State<PrivateRecordDetailScreen> {
  AppStrings get s => AppStrings.current;

  final RecordsRepository _repo = sl<RecordsRepository>();

  RecordDetailModel? _record;
  String? _error;
  bool _goingLive = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final result = await _repo.getRecordDetail(widget.recordId);
    if (!mounted) return;
    setState(() {
      switch (result) {
        case Success(:final data):
          _record = data;
          _error = null;
        case FailureResult(:final message):
          _error = message;
      }
    });
  }

  void _showMessage(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _addLanding(RecordDetailModel record) async {
    final landing = await showAddLandingSheet(context);
    if (landing == null) return;
    final result = await _repo.addPigeon(
      record.id,
      pigeonName: landing.name,
      landingTime: record.landingAt(landing.time.hour, landing.time.minute),
    );
    if (!mounted) return;
    if (result case FailureResult(:final message)) {
      _showMessage(message);
      return;
    }
    await _load();
  }

  Future<void> _goLive(RecordDetailModel record) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.makeRecordLiveQuestion),
        content: Text(s.makeRecordLiveExplain),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(s.cancel)),
          TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: Text(s.goLive)),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _goingLive = true);
    final result = await _repo.goLive(record.id);
    if (!mounted) return;
    if (result case FailureResult(:final message)) {
      setState(() => _goingLive = false);
      _showMessage(message);
      return;
    }
    Navigator.of(context).pushReplacement(
      ScreenRoute('/records/live/:id', banner: 'live_record', builder: (_) => LiveRecordScreen(recordId: record.id, isOwner: true)),
    );
  }

  @override
  Widget build(BuildContext context) {
    AppStrings.of(context); // rebuild when the language changes
    final record = _record;
    return Scaffold(
      backgroundColor: AppColors.card,
      appBar: AppBar(
        backgroundColor: AppColors.card,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20, color: AppColors.ink),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: Text(record?.recordDate ?? '', style: AppTextStyles.h3),
        centerTitle: true,
      ),
      body: record != null
          ? _buildRecord(record)
          : _error != null
              ? _buildError(_error!)
              : const Center(child: CircularProgressIndicator(color: AppColors.brand)),
    );
  }

  Widget _buildError(String message) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline_rounded, size: 48, color: AppColors.mut),
              const SizedBox(height: 12),
              Text(message, textAlign: TextAlign.center, style: AppTextStyles.bodyBold),
              const SizedBox(height: 16),
              AppButton(text: s.retry, isFullWidth: false, onPressed: _load),
            ],
          ),
        ),
      );

  Widget _buildRecord(RecordDetailModel record) {
    final isOpen = record.status == 'open';
    final isPrivate = record.privacy == 'private';
    return RefreshIndicator(
      color: AppColors.brand,
      onRefresh: _load,
      child: ListView(
        padding: EdgeInsets.fromLTRB(20, 8, 20, 24 + MediaQuery.of(context).viewPadding.bottom),
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: AppColors.soft,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Icon(isPrivate ? Icons.lock_outline_rounded : Icons.flag_outlined,
                    size: 16, color: AppColors.sub),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    isPrivate ? s.privateOnlyYou : s.endedSaved,
                    style: AppTextStyles.captionBold.copyWith(color: AppColors.sub),
                  ),
                ),
                Text(s.flyAt(record.formattedFlyTime),
                    style: AppTextStyles.captionBold.copyWith(color: AppColors.sub)),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _buildTable(record),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: AppColors.brandGradient,
              borderRadius: BorderRadius.circular(16),
              boxShadow: AppShadows.brandButton,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(s.totalAverageLanded(record.returnedCount, record.totalPigeons),
                          style: AppTextStyles.caption.copyWith(color: AppColors.white90)),
                      const SizedBox(height: 2),
                      Text(record.formattedAverage, style: AppTextStyles.h2.copyWith(color: Colors.white)),
                    ],
                  ),
                ),
                const Icon(Icons.emoji_events_rounded, color: Colors.white, size: 36),
              ],
            ),
          ),
          if (isOpen && record.isOwner) ...[
            const SizedBox(height: 16),
            AppButton(
              text: s.addLanding,
              icon: Icons.add,
              variant: AppButtonVariant.soft,
              onPressed: () => _addLanding(record),
            ),
            const SizedBox(height: 10),
            AppButton(
              text: _goingLive ? s.goingLive : s.makeLive,
              icon: Icons.remove_red_eye_outlined,
              onPressed: _goingLive ? null : () => _goLive(record),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildTable(RecordDetailModel record) {
    final header = AppTextStyles.captionBold.copyWith(color: AppColors.mut);
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        children: [
          Container(
            color: AppColors.soft,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: _row(
              Text(s.pigeonLabel, style: header),
              Text(s.landedLabel, style: header),
              Text(s.durationLabel, textAlign: TextAlign.right, style: header),
            ),
          ),
          if (record.pigeons.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
              child: Text(s.noLandingsRecorded,
                  style: AppTextStyles.caption.copyWith(color: AppColors.mut)),
            ),
          for (final p in record.pigeons)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: const BoxDecoration(border: Border(top: BorderSide(color: AppColors.hair))),
              child: _row(
                Text(p.pigeonName, style: AppTextStyles.bodyBold),
                Text(p.formattedLandingTime, style: AppTextStyles.body),
                Text(p.formattedDuration,
                    textAlign: TextAlign.right,
                    style: AppTextStyles.bodyBold.copyWith(color: AppColors.brand)),
              ),
            ),
        ],
      ),
    );
  }

  Widget _row(Widget name, Widget landed, Widget duration) => Row(
        children: [
          Expanded(flex: 3, child: name),
          Expanded(flex: 3, child: landed),
          Expanded(flex: 2, child: duration),
        ],
      );
}
