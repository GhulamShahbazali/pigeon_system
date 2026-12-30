import 'dart:io';
import 'package:flutter/material.dart';
import '../../../../config/env/app_env.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/result/result.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/image_picker_helper.dart';
import '../../data/tournaments_repository.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/logging/app_logger.dart';

/// Adds a participant to a tournament, or edits [participant]. Pops `true` once
/// the server has saved it.
class AddParticipantScreen extends StatefulWidget {
  final String tournamentId;

  /// The `participant` object of the participant detail response.
  final Map<String, dynamic>? participant;

  const AddParticipantScreen({super.key, required this.tournamentId, this.participant});

  @override
  State<AddParticipantScreen> createState() => _AddParticipantScreenState();
}

class _AddParticipantScreenState extends State<AddParticipantScreen> {
  AppStrings get s => AppStrings.current;

  final TournamentsRepository _repo = sl<TournamentsRepository>();
  File? _photoFile;
  bool _saving = false;
  late final _nameController = _controllerFor('name');
  late final _contactController = _controllerFor('contact_no');
  late final _phoneController = _controllerFor('phone');
  late final _addressController = _controllerFor('address');

  TextEditingController _controllerFor(String field) =>
      TextEditingController(text: widget.participant?[field]?.toString() ?? '');

  bool get _isEditing => widget.participant != null;

  void _showMessage(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _save() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      _showMessage(s.enterParticipantName);
      return;
    }
    setState(() => _saving = true);
    final error = await _submit(name);
    if (!mounted) return;
    if (error == null) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() => _saving = false);
    _showMessage(error);
  }

  /// Null when saved, else what went wrong.
  Future<String?> _submit(String name) async {
    String? photoUrl;
    final photo = _photoFile;
    if (photo != null) {
      switch (await _repo.uploadPhoto(photo.path)) {
        case Success(:final data):
          photoUrl = data;
        case FailureResult(:final message):
          return message;
      }
    }
    final body = <String, dynamic>{'name': name, if (photoUrl != null) 'photo_url': photoUrl};
    for (final (field, controller) in [
      ('contact_no', _contactController),
      ('phone', _phoneController),
      ('address', _addressController),
    ]) {
      final value = controller.text.trim();
      if (value.isNotEmpty) {
        body[field] = value;
      } else if (_isEditing) {
        body[field] = null; // cleared
      }
    }
    final Result<dynamic> result = _isEditing
        ? await _repo.updateParticipant(widget.tournamentId, widget.participant!['id'].toString(), body)
        : await _repo.addParticipant(widget.tournamentId, body);
    return switch (result) {
      Success() => null,
      FailureResult(:final message) => message,
    };
  }

  @override
  void dispose() {
    _nameController.dispose();
    _contactController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    super.dispose();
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
          icon: const Icon(Icons.close_rounded, size: 22, color: AppColors.ink),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(_isEditing ? s.editParticipant : s.addParticipant, style: AppTextStyles.h3),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                child: Column(
                  children: [
                    // Photo picker
                    GestureDetector(
                      onTap: () async {
                        final file = await ImagePickerHelper.showImageSourceSheet(context);
                        if (file != null) {
                          setState(() => _photoFile = file);
                        }
                      },
                      child: Column(
                        children: [
                          Container(
                            width: 104,
                            height: 104,
                            decoration: BoxDecoration(
                              color: AppColors.soft,
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(color: AppColors.line),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: _photo(),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _photoFile != null || _savedPhotoUrl.isNotEmpty ? s.changePhoto : s.addPhoto,
                            style: AppTextStyles.captionBold.copyWith(color: AppColors.brand),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 22),

                    // Name
                    _FormField(
                      label: '${s.nameLabel} *',
                      child: TextField(
                        controller: _nameController,
                        style: AppTextStyles.bodyBold,
                        decoration: _inputDecoration(s.participantNameHint),
                      ),
                    ),
                    const SizedBox(height: 18),

                    // Contact no
                    _FormField(
                      label: s.contactOptional,
                      child: TextField(
                        controller: _contactController,
                        style: AppTextStyles.bodyBold,
                        decoration: _inputDecoration(
                          s.whatsAppNumberHint,
                          prefixIcon: const Icon(Icons.chat_bubble_outline_rounded, size: 18, color: AppColors.mut),
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),

                    // Phone
                    _FormField(
                      label: s.phoneOptional,
                      child: TextField(
                        controller: _phoneController,
                        style: AppTextStyles.bodyBold,
                        decoration: _inputDecoration(
                          s.phoneNumber,
                          prefixIcon: const Icon(Icons.phone_outlined, size: 18, color: AppColors.mut),
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),

                    // Address
                    _FormField(
                      label: s.addressOptional,
                      child: TextField(
                        controller: _addressController,
                        style: AppTextStyles.bodyBold,
                        decoration: _inputDecoration(
                          s.addressHint,
                          prefixIcon: const Icon(Icons.location_on_outlined, size: 18, color: AppColors.mut),
                        ),
                      ),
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
                text: _saving ? s.savingLabel : s.saveParticipant,
                isLoading: _saving,
                isFullWidth: true,
                onPressed: _saving ? null : _save,
              ),
            ),
          ],
        ),
      ),
    );
  }

  String get _savedPhotoUrl =>
      AppEnv.resolveMediaUrl(widget.participant?['photo_url']?.toString()) ?? '';

  Widget _photo() {
    const icon = Icon(Icons.camera_alt_outlined, size: 36, color: AppColors.ink2);
    if (_photoFile != null) return Image.file(_photoFile!, fit: BoxFit.cover);
    if (_savedPhotoUrl.isEmpty) return icon;
    return Image.network(_savedPhotoUrl, fit: BoxFit.cover, errorBuilder: (_, e, __) {
      AppLogger.image(_savedPhotoUrl, e);
      return icon;
    });
  }

  InputDecoration _inputDecoration(String hint, {Widget? prefixIcon}) {
    return InputDecoration(
      hintText: hint,
      hintStyle: AppTextStyles.body.copyWith(color: AppColors.mut),
      prefixIcon: prefixIcon,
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
    );
  }
}

class _FormField extends StatelessWidget {
  final String label;
  final Widget child;

  const _FormField({required this.label, required this.child});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppTextStyles.labelUppercase),
        const SizedBox(height: 8),
        child,
      ],
    );
  }
}
