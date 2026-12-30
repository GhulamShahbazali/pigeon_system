import 'package:flutter/material.dart';
import '../../../../core/ads/screen_route.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/result/result.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_shadows.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_avatar.dart';
import '../../../../core/widgets/app_button.dart';
import '../../data/models/tournament_detail_model.dart';
import '../../data/tournaments_repository.dart';
import '../widgets/loft_name.dart';
import 'add_participant_screen.dart';
import '../../../../core/localization/app_strings.dart';

/// Where the organizer adds, corrects and removes a tournament's participants.
class TournamentParticipantsScreen extends StatefulWidget {
  final String tournamentId;

  const TournamentParticipantsScreen({super.key, required this.tournamentId});

  @override
  State<TournamentParticipantsScreen> createState() => _TournamentParticipantsScreenState();
}

class _TournamentParticipantsScreenState extends State<TournamentParticipantsScreen> {
  AppStrings get s => AppStrings.current;

  final TournamentsRepository _repo = sl<TournamentsRepository>();

  List<ParticipantRowModel>? _participants;
  String? _error;

  /// The participant whose details are loading or who is being removed.
  String? _busyId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final result = await _repo.getStandings(widget.tournamentId);
    if (!mounted) return;
    setState(() {
      switch (result) {
        case Success(:final data):
          _participants = byLoftNumber(data);
          _error = null;
        case FailureResult(:final message):
          _error = message;
      }
    });
  }

  void _showMessage(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _openForm([Map<String, dynamic>? participant]) async {
    final saved = await Navigator.of(context).push<bool>(
      ScreenRoute(
        '/tournaments/participants/add',
        builder: (_) => AddParticipantScreen(
          tournamentId: widget.tournamentId,
          participant: participant,
        ),
      ),
    );
    if (saved == true && mounted) await _load();
  }

  Future<void> _edit(ParticipantRowModel p) async {
    setState(() => _busyId = p.id);
    // The list has no contact details; the form needs them.
    final result = await _repo.getParticipantDetail(widget.tournamentId, p.id);
    if (!mounted) return;
    setState(() => _busyId = null);
    switch (result) {
      case Success(:final data):
        await _openForm(data['participant'] as Map<String, dynamic>);
      case FailureResult(:final message):
        _showMessage(message);
    }
  }

  Future<void> _remove(ParticipantRowModel p) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        content: Text(s.removeParticipantQuestion(p.name)),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(s.cancel)),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(s.remove, style: TextStyle(color: AppColors.danger)),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busyId = p.id);
    final result = await _repo.removeParticipant(widget.tournamentId, p.id);
    if (!mounted) return;
    setState(() => _busyId = null);
    if (result case FailureResult(:final message)) {
      _showMessage(message);
      return;
    }
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final participants = _participants;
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
        title: Text(s.participants, style: AppTextStyles.h3),
        centerTitle: true,
      ),
      body: participants != null
          ? _buildList(participants)
          : Center(
              child: _error == null
                  ? const CircularProgressIndicator(color: AppColors.brand)
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_error!, style: AppTextStyles.bodyBold),
                        const SizedBox(height: 12),
                        AppButton(text: s.retry, isFullWidth: false, onPressed: _load),
                      ],
                    ),
            ),
    );
  }

  Widget _buildList(List<ParticipantRowModel> participants) => RefreshIndicator(
        color: AppColors.brand,
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(20, 12, 20, 24 + MediaQuery.of(context).viewPadding.bottom),
          children: [
            AppButton(
              text: s.addParticipant,
              icon: Icons.add_rounded,
              variant: AppButtonVariant.soft,
              onPressed: _openForm,
            ),
            const SizedBox(height: 20),
            Text(s.addedCount(participants.length), style: AppTextStyles.labelUppercase),
            const SizedBox(height: 12),
            if (participants.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 32),
                child: Column(
                  children: [
                    const Icon(Icons.group_add_outlined, size: 48, color: AppColors.mut),
                    const SizedBox(height: 12),
                    Text(s.noParticipants, style: AppTextStyles.bodyBold),
                  ],
                ),
              ),
            for (final p in participants) _buildRow(p),
          ],
        ),
      );

  Widget _buildRow(ParticipantRowModel p) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.card,
          border: Border.all(color: AppColors.line),
          borderRadius: BorderRadius.circular(16),
          boxShadow: AppShadows.xs,
        ),
        child: Row(
          children: [
            AppAvatar(name: p.name, imageUrl: p.photoUrl, size: 42),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  LoftName(name: p.name, number: p.loftNumber),
                  const SizedBox(height: 2),
                  Text(
                    s.birdsLanded(p.overallReturnedCount),
                    style: AppTextStyles.caption.copyWith(color: AppColors.mut),
                  ),
                ],
              ),
            ),
            if (_busyId == p.id)
              const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.brand),
              )
            else ...[
              _iconButton(Icons.edit_outlined, AppColors.soft, AppColors.ink2, () => _edit(p)),
              const SizedBox(width: 8),
              _iconButton(Icons.delete_outline_rounded, AppColors.danger50, AppColors.danger, () => _remove(p)),
            ],
          ],
        ),
      );

  Widget _iconButton(IconData icon, Color background, Color color, VoidCallback onTap) => InkWell(
        onTap: _busyId == null ? onTap : null,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(10)),
          child: Icon(icon, size: 16, color: color),
        ),
      );
}
