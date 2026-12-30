import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_shadows.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_button.dart';

import 'dart:io';
import '../../../../core/widgets/image_picker_helper.dart';
import '../../../../config/env/app_env.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/result/result.dart';
import '../../data/tournaments_repository.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/logging/app_logger.dart';

class CreateTournamentScreen extends StatefulWidget {
  final bool isEditing;
  final String? tournamentId; // required when isEditing
  final String? initialTitle;
  final String? initialRules;
  final int? initialDays;
  final int? initialPigeons;
  final int? initialScheduleIndex;
  final String? initialFlyTime;
  final String? initialEndTime;
  final String? initialStartDate;
  final String? initialContact;
  final String? initialCoverUrl;

  const CreateTournamentScreen({
    super.key,
    this.isEditing = false,
    this.tournamentId,
    this.initialTitle,
    this.initialRules,
    this.initialDays,
    this.initialPigeons,
    this.initialScheduleIndex,
    this.initialFlyTime,
    this.initialEndTime,
    this.initialStartDate,
    this.initialContact,
    this.initialCoverUrl,
  });

  @override
  State<CreateTournamentScreen> createState() => _CreateTournamentScreenState();
}

class _CreateTournamentScreenState extends State<CreateTournamentScreen> {
  AppStrings get s => AppStrings.current;

  File? _coverFile;
  late int _days;
  late int _pigeons;
  late int _scheduleIndex; // 0 = Every day, 1 = Alternate days
  bool _isCreating = false;
  final TournamentsRepository _tournamentsRepo = sl<TournamentsRepository>();

  late final TextEditingController _titleController;
  late final TextEditingController _rulesController;
  late final TextEditingController _flyTimeController;
  late final TextEditingController _endTimeController;
  late final TextEditingController _startDateController;
  late final TextEditingController _contactController;

  DateTime _startDate = DateTime.now().add(const Duration(days: 1));
  TimeOfDay _flyTime = const TimeOfDay(hour: 6, minute: 0);
  TimeOfDay _endTime = const TimeOfDay(hour: 18, minute: 0);

  @override
  void initState() {
    super.initState();
    _days = widget.initialDays ?? 1;
    _pigeons = widget.initialPigeons ?? 7;
    _scheduleIndex = widget.initialScheduleIndex ?? 1;
    _titleController = TextEditingController(text: widget.initialTitle ?? '');
    _rulesController = TextEditingController(text: widget.initialRules ?? '');

    // When editing, the screen receives raw backend formats (start_date as
    // YYYY-MM-DD, times as HH:MM) — parse them into the typed values so the
    // pickers AND the saved payload reflect the real tournament.
    final parsedDate = _parseYmd(widget.initialStartDate);
    if (parsedDate != null) _startDate = parsedDate;
    final parsedFly = _parseHm(widget.initialFlyTime);
    if (parsedFly != null) _flyTime = parsedFly;
    final parsedEnd = _parseHm(widget.initialEndTime);
    if (parsedEnd != null) _endTime = parsedEnd;

    _startDateController = TextEditingController(text: _formatDate(_startDate));
    _flyTimeController = TextEditingController(text: _format12(_flyTime));
    _endTimeController = TextEditingController(text: _format12(_endTime));
    _contactController = TextEditingController(text: widget.initialContact ?? '');
  }

  static DateTime? _parseYmd(String? s) {
    if (s == null || s.isEmpty) return null;
    final parts = s.split('-');
    if (parts.length != 3) return null;
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y == null || m == null || d == null) return null;
    return DateTime(y, m, d);
  }

  static TimeOfDay? _parseHm(String? s) {
    if (s == null || s.isEmpty) return null;
    final parts = s.split(':');
    if (parts.length < 2) return null;
    final h = int.tryParse(parts[0]);
    final mi = int.tryParse(parts[1]);
    if (h == null || mi == null) return null;
    return TimeOfDay(hour: h, minute: mi);
  }

  String _formatDate(DateTime d) => '${s.dayMonth(d)} ${d.year}';

  String _format12(TimeOfDay t) {
    final hour = t.hourOfPeriod == 0 ? 12 : t.hourOfPeriod;
    final minute = t.minute.toString().padLeft(2, '0');
    final period = t.period == DayPeriod.am ? 'AM' : 'PM';
    return '${hour.toString().padLeft(2, '0')}:$minute $period';
  }

  @override
  void dispose() {
    _titleController.dispose();
    _rulesController.dispose();
    _flyTimeController.dispose();
    _endTimeController.dispose();
    _startDateController.dispose();
    _contactController.dispose();
    super.dispose();
  }

  Future<void> _pickTime({required bool isFlyTime}) async {
    final initial = isFlyTime ? _flyTime : _endTime;
    final picked = await showTimePicker(
      context: context,
      initialTime: initial,
    );
    if (picked != null) {
      final hour = picked.hourOfPeriod == 0 ? 12 : picked.hourOfPeriod;
      final minute = picked.minute.toString().padLeft(2, '0');
      final period = picked.period == DayPeriod.am ? 'AM' : 'PM';
      final formatted = '${hour.toString().padLeft(2, '0')}:$minute $period';
      setState(() {
        if (isFlyTime) {
          _flyTime = picked;
          _flyTimeController.text = formatted;
        } else {
          _endTime = picked;
          _endTimeController.text = formatted;
        }
      });
    }
  }

  Future<void> _pickStartDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _startDate,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) {
      final formatted = _formatDate(picked);
      setState(() {
        _startDate = picked;
        _startDateController.text = formatted;
      });
    }
  }

  Future<void> _handleCreate() async {
    final title = _titleController.text.trim();
    if (title.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.enterTournamentTitle)),
      );
      return;
    }

    final flyHour = _flyTime.hour.toString().padLeft(2, '0');
    final flyMin = _flyTime.minute.toString().padLeft(2, '0');
    final endHour = _endTime.hour.toString().padLeft(2, '0');
    final endMin = _endTime.minute.toString().padLeft(2, '0');
    final startYear = _startDate.year.toString();
    final startMonth = _startDate.month.toString().padLeft(2, '0');
    final startDay = _startDate.day.toString().padLeft(2, '0');

    final payload = <String, dynamic>{
      'title': title,
      'num_days': _days,
      'pigeon_count': _pigeons,
      'schedule_type': _scheduleIndex == 0 ? 'every_day' : 'alternate_days',
      'fly_time': '$flyHour:$flyMin',
      'end_time': '$endHour:$endMin',
      'start_date': '$startYear-$startMonth-$startDay',
    };

    if (widget.isEditing) {
      // Send rules/contact even when empty so the organizer can clear them.
      payload['rules'] = _rulesController.text.trim();
      payload['organizer_contact'] = _contactController.text.trim();
    } else {
      if (_rulesController.text.trim().isNotEmpty) {
        payload['rules'] = _rulesController.text.trim();
      }
      if (_contactController.text.trim().isNotEmpty) {
        payload['organizer_contact'] = _contactController.text.trim();
      }
    }

    setState(() => _isCreating = true);

    final cover = _coverFile;
    if (cover != null) {
      final upload = await _tournamentsRepo.uploadPhoto(cover.path);
      if (!mounted) return;
      switch (upload) {
        case Success(:final data):
          payload['cover_url'] = data;
        case FailureResult(:final message):
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
          setState(() => _isCreating = false);
          return;
      }
    }

    if (widget.isEditing) {
      await _handleUpdate(payload);
      return;
    }

    try {
      final res = await _tournamentsRepo.createTournament(payload);
      if (res is FailureResult<Map<String, dynamic>>) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(res.message)),
          );
          setState(() => _isCreating = false);
        }
        return;
      }

      final data = (res as Success<Map<String, dynamic>>).data;
      final createdId = (data['id'] ?? data['data']?['id'] ?? '').toString();

      if (createdId.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(s.tournamentNotOpened)),
          );
          setState(() => _isCreating = false);
        }
        return;
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(data['is_hidden'] == true ? s.underReview : s.tournamentCreated)),
        );
        context.pushReplacement('/tournaments/detail/$createdId?isOwner=true');
      }
    } catch (e, stack) {
      AppLogger.error('TOURNAMENT', 'could not save', e, stack);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(s.errorWith(e))),
        );
        setState(() => _isCreating = false);
      }
    }
  }

  Future<void> _handleUpdate(Map<String, dynamic> payload) async {
    final id = widget.tournamentId ?? '';
    if (id.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(s.tournamentMissing)),
        );
        setState(() => _isCreating = false);
      }
      return;
    }
    try {
      final res = await _tournamentsRepo.updateTournament(id, payload);
      if (!mounted) return;
      if (res is FailureResult<Map<String, dynamic>>) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(res.message)));
        setState(() => _isCreating = false);
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.tournamentUpdated)),
      );
      Navigator.of(context).pop(true); // signal the detail screen to reload
    } catch (e, stack) {
      AppLogger.error('TOURNAMENT', 'could not save', e, stack);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(s.errorWith(e))),
        );
        setState(() => _isCreating = false);
      }
    }
  }

  String get _savedCoverUrl => AppEnv.resolveMediaUrl(widget.initialCoverUrl) ?? '';
  bool get _hasCover => _coverFile != null || _savedCoverUrl.isNotEmpty;

  Widget _coverThumbnail() {
    if (_coverFile != null) return Image.file(_coverFile!, fit: BoxFit.cover);
    if (_savedCoverUrl.isNotEmpty) {
      return Image.network(
        _savedCoverUrl,
        fit: BoxFit.cover,
        errorBuilder: (_, e, __) {
          AppLogger.image(_savedCoverUrl, e);
          return const Icon(Icons.image_outlined, color: AppColors.mut, size: 28);
        },
      );
    }
    return const Icon(Icons.flight_takeoff_rounded, color: Colors.white, size: 28);
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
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
        title: Text(widget.isEditing ? s.editTournament : s.newTournament, style: AppTextStyles.h3),
        centerTitle: true,
        actions: [
          if (widget.isEditing)
            Padding(
              padding: const EdgeInsets.only(right: 20),
              child: Center(
                child: Text(
                  s.save,
                  style: AppTextStyles.caption.copyWith(
                    fontWeight: FontWeight.w700,
                    color: AppColors.brand,
                  ),
                ),
              ),
            ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Cover picker
                    Text(s.coverOptional, style: AppTextStyles.labelUppercase),
                    const SizedBox(height: 8),
                    InkWell(
                      onTap: () async {
                        final file = await ImagePickerHelper.showImageSourceSheet(context);
                        if (file != null) {
                          setState(() => _coverFile = file);
                        }
                      },
                      borderRadius: BorderRadius.circular(16),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.soft,
                          border: Border.all(color: AppColors.line),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 64,
                              height: 64,
                              decoration: BoxDecoration(
                                gradient: _hasCover ? null : AppColors.duskMesh,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: _coverThumbnail(),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _hasCover ? s.coverSelected : s.addCover,
                                    style: AppTextStyles.bodyBold,
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    _hasCover
                                        ? s.tapToChangePhoto
                                        : s.noCoverHint,
                                    style: AppTextStyles.caption.copyWith(color: AppColors.mut),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: AppColors.card,
                                borderRadius: BorderRadius.circular(10),
                                boxShadow: AppShadows.xs,
                              ),
                              child: Icon(
                                _hasCover ? Icons.check_circle_rounded : Icons.camera_alt_outlined,
                                size: 18,
                                color: _hasCover ? AppColors.ok : AppColors.ink2,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Title
                    Text(s.titleLabel, style: AppTextStyles.labelUppercase),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _titleController,
                      style: AppTextStyles.bodyBold,
                      decoration: InputDecoration(
                        fillColor: AppColors.card,
                        filled: true,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(color: AppColors.line),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(color: AppColors.brand, width: 1.5),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Rules
                    Text(s.rules, style: AppTextStyles.labelUppercase),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _rulesController,
                      maxLines: 3,
                      style: AppTextStyles.body,
                      decoration: InputDecoration(
                        hintText: s.rulesHint,
                        hintStyle: AppTextStyles.body.copyWith(color: AppColors.mut),
                        fillColor: AppColors.card,
                        filled: true,
                        contentPadding: const EdgeInsets.all(16),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(color: AppColors.line),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(color: AppColors.brand, width: 1.5),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Steppers Row
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(s.numberOfDays, style: AppTextStyles.labelUppercase),
                              const SizedBox(height: 8),
                              _StepperBox(
                                value: _days,
                                onDecrement: () => setState(() { if (_days > 1) _days--; }),
                                onIncrement: () => setState(() => _days++),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(s.pigeons, style: AppTextStyles.labelUppercase),
                              const SizedBox(height: 8),
                              _StepperBox(
                                value: _pigeons,
                                onDecrement: () => setState(() { if (_pigeons > 1) _pigeons--; }),
                                onIncrement: () => setState(() => _pigeons++),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),

                    // Schedule
                    Text(s.scheduleLabel, style: AppTextStyles.labelUppercase),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: AppColors.soft,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.line),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: _ScheduleTab(
                              title: s.everyDay,
                              isSelected: _scheduleIndex == 0,
                              onTap: () => setState(() => _scheduleIndex = 0),
                            ),
                          ),
                          Expanded(
                            child: _ScheduleTab(
                              title: s.alternateDays,
                              isSelected: _scheduleIndex == 1,
                              onTap: () => setState(() => _scheduleIndex = 1),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Fly Time & End Time
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(s.flyTimeLabel, style: AppTextStyles.labelUppercase),
                              const SizedBox(height: 8),
                              _ReadOnlyPicker(
                                icon: Icons.access_time_rounded,
                                text: _flyTimeController.text,
                                onTap: () => _pickTime(isFlyTime: true),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(s.endingTime, style: AppTextStyles.labelUppercase),
                              const SizedBox(height: 8),
                              _ReadOnlyPicker(
                                icon: Icons.access_time_rounded,
                                text: _endTimeController.text,
                                onTap: () => _pickTime(isFlyTime: false),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),

                    // Start date
                    Text(s.startDate, style: AppTextStyles.labelUppercase),
                    const SizedBox(height: 8),
                    _ReadOnlyPicker(
                      icon: Icons.calendar_today_rounded,
                      text: _startDateController.text,
                      onTap: _pickStartDate,
                    ),
                    const SizedBox(height: 20),

                    // Contact number
                    Text(s.yourContactNumber, style: AppTextStyles.labelUppercase),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _contactController,
                      style: AppTextStyles.bodyBold,
                      decoration: InputDecoration(
                        prefixIcon: const Icon(Icons.phone_rounded, color: AppColors.brand, size: 20),
                        fillColor: AppColors.card,
                        filled: true,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(color: AppColors.line),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(color: AppColors.brand, width: 1.5),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      s.contactNumberHint,
                      style: AppTextStyles.caption.copyWith(color: AppColors.mut),
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
              decoration: const BoxDecoration(
                color: AppColors.card,
                border: Border(top: BorderSide(color: AppColors.line)),
              ),
              child: AppButton(
                text: widget.isEditing ? s.saveChanges : s.createTournamentAction,
                icon: widget.isEditing ? Icons.check_rounded : Icons.check_rounded,
                isLoading: _isCreating,
                isFullWidth: true,
                onPressed: _isCreating ? null : _handleCreate,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StepperBox extends StatelessWidget {
  final int value;
  final VoidCallback onDecrement;
  final VoidCallback onIncrement;

  const _StepperBox({
    required this.value,
    required this.onDecrement,
    required this.onIncrement,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 50,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: AppColors.card,
        border: Border.all(color: AppColors.line),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            icon: const Icon(Icons.remove, size: 18, color: AppColors.ink2),
            onPressed: onDecrement,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
          ),
          Text('$value', style: AppTextStyles.h4),
          IconButton(
            icon: const Icon(Icons.add, size: 18, color: AppColors.ink2),
            onPressed: onIncrement,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
          ),
        ],
      ),
    );
  }
}

class _ScheduleTab extends StatelessWidget {
  final String title;
  final bool isSelected;
  final VoidCallback onTap;

  const _ScheduleTab({
    required this.title,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.card : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          boxShadow: isSelected ? AppShadows.xs : null,
        ),
        alignment: Alignment.center,
        child: Text(
          title,
          style: AppTextStyles.captionBold.copyWith(
            color: isSelected ? AppColors.brand : AppColors.sub,
          ),
        ),
      ),
    );
  }
}

class _ReadOnlyPicker extends StatelessWidget {
  final IconData icon;
  final String text;
  final VoidCallback? onTap;

  const _ReadOnlyPicker({
    required this.icon,
    required this.text,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        height: 50,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: AppColors.card,
          border: Border.all(color: AppColors.line),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            Icon(icon, size: 18, color: AppColors.mut),
            const SizedBox(width: 10),
            Text(text, style: AppTextStyles.bodyBold),
          ],
        ),
      ),
    );
  }
}
