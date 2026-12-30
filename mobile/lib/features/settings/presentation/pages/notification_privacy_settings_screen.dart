import 'package:flutter/material.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/result/result.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/widgets/app_button.dart';
import '../../data/user_repository.dart';

class NotificationPrivacySettingsScreen extends StatefulWidget {
  const NotificationPrivacySettingsScreen({super.key});

  @override
  State<NotificationPrivacySettingsScreen> createState() => _NotificationPrivacySettingsScreenState();
}

class _NotificationPrivacySettingsScreenState extends State<NotificationPrivacySettingsScreen> {
  final UserRepository _repo = sl<UserRepository>();

  UserSettings? _settings;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    final result = await _repo.getSettings();
    if (!mounted) return;
    setState(() {
      _settings = result.dataOrNull;
      _failed = result.isFailure;
    });
  }

  /// Flips a switch at once and puts it back if the server refuses.
  Future<void> _change(
    UserSettings Function(UserSettings current, bool on) apply,
    bool on,
    Future<Result<void>> Function() save,
  ) async {
    setState(() => _settings = apply(_settings!, on));
    final result = await save();
    if (!mounted) return;
    if (result case FailureResult(:final message)) {
      setState(() => _settings = apply(_settings!, !on));
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final settings = _settings;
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
        title: Text(s.notifPrivacyTitle, style: AppTextStyles.h3),
        centerTitle: true,
      ),
      body: settings != null
          ? _buildSwitches(s, settings)
          : Center(
              child: _failed
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(s.couldNotLoad, style: AppTextStyles.bodyBold),
                        const SizedBox(height: 12),
                        AppButton(text: s.retry, isFullWidth: false, onPressed: _load),
                      ],
                    )
                  : const CircularProgressIndicator(color: AppColors.brand),
            ),
    );
  }

  Widget _buildSwitches(AppStrings s, UserSettings settings) {
    final pushOn = settings.notification('pushEnabled');
    Widget notification(String key, String title, {String? subtitle}) {
      final enabled = key == 'pushEnabled' || pushOn;
      return _ToggleTile(
        title: title,
        subtitle: subtitle,
        value: enabled && settings.notification(key),
        onChanged: enabled
            ? (on) => _change(
                  (current, value) => current.withNotification(key, value),
                  on,
                  () => _repo.setNotification(key, on),
                )
            : null,
      );
    }

    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 8),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
          child: Text(s.pushNotifications, style: AppTextStyles.labelUppercase),
        ),
        notification('pushEnabled', s.allowPush, subtitle: s.masterSwitch),
        notification('notifyMessages', s.messagesToggle),
        notification('notifyNewFollower', s.newFollowerToggle),
        notification('notifyLikes', s.likesOnContent),
        notification('notifyFollowedTournament', s.tournamentUpdates),
        notification('notifyLiveRecord', s.liveRecordFollow),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 6),
          child: Text(s.privacy, style: AppTextStyles.labelUppercase),
        ),
        _ToggleTile(
          title: s.showOnlineStatus,
          subtitle: s.showOnlineStatusSubtitle,
          icon: Icons.circle,
          value: settings.showOnlineStatus,
          onChanged: (on) => _change(
            (current, value) => current.withOnlineStatus(value),
            on,
            () => _repo.setOnlineStatus(on),
          ),
        ),
      ],
    );
  }
}

class _ToggleTile extends StatelessWidget {
  final String title;
  final String? subtitle;
  final IconData? icon;
  final bool value;
  final ValueChanged<bool>? onChanged;

  const _ToggleTile({
    required this.title,
    this.subtitle,
    this.icon,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.hair)),
      ),
      child: Row(
        children: [
          if (icon != null) ...[
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: AppColors.ok50,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: AppColors.ok, size: 18),
            ),
            const SizedBox(width: 14),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppTextStyles.bodyBold),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(subtitle!, style: AppTextStyles.caption.copyWith(color: AppColors.mut)),
                ],
              ],
            ),
          ),
          Switch.adaptive(
            value: value,
            activeColor: AppColors.brand,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}
