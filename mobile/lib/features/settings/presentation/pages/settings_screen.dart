import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../../../config/env/app_env.dart';
import '../../../../core/ads/google_ads.dart';
import '../../../../core/app_status/app_status_service.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/utils/contact_launcher.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../../auth/presentation/bloc/auth_event.dart';
import '../../../auth/presentation/bloc/auth_state.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Future<void> _logOut(BuildContext context, AppStrings s) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        content: Text(s.logOutConfirm),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(s.cancel)),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(s.logOut, style: const TextStyle(color: AppColors.danger)),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    // The router's sign-in page only follows sign-ins, so go there ourselves
    // once the session is really gone.
    final auth = context.read<AuthBloc>();
    final signedOut = auth.stream.firstWhere((state) => state.status == AuthStatus.unauthenticated);
    auth.add(AuthLogoutRequestedEvent());
    await signedOut;
    if (context.mounted) context.go('/auth/sign-in');
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final support = sl<AppStatusService>().info.supportWhatsApp ?? AppEnv.supportWhatsApp;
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
        title: Text(s.settings, style: AppTextStyles.h3),
        centerTitle: true,
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: 8),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
            child: Text(s.account, style: AppTextStyles.labelUppercase),
          ),
          _SettingsTile(
            icon: Icons.edit_outlined,
            iconBg: AppColors.soft,
            iconColor: AppColors.ink2,
            title: s.editProfile,
            onTap: () => context.push('/settings/edit-profile'),
          ),
          _SettingsTile(
            icon: Icons.language_rounded,
            iconBg: AppColors.amber50,
            iconColor: AppColors.amberInk,
            title: s.language,
            trailing: Text(s.lang.nativeName.split(' · ').first, style: AppTextStyles.body.copyWith(color: AppColors.sub)),
            onTap: () => context.push('/settings/language'),
          ),

          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 6),
            child: Text(s.preferences, style: AppTextStyles.labelUppercase),
          ),
          _SettingsTile(
            icon: Icons.notifications_none_rounded,
            iconBg: AppColors.brand50,
            iconColor: AppColors.brand,
            title: s.notifications,
            onTap: () => context.push('/settings/notifications'),
          ),
          _SettingsTile(
            icon: Icons.shield_outlined,
            iconBg: AppColors.ok50,
            iconColor: AppColors.ok,
            title: s.privacy,
            onTap: () => context.push('/settings/notifications'),
          ),

          const _AdTiles(),

          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 6),
            child: Text(s.support, style: AppTextStyles.labelUppercase),
          ),
          if (support.isNotEmpty)
            _SettingsTile(
              icon: Icons.chat_bubble_outline_rounded,
              iconBg: AppColors.soft,
              iconColor: AppColors.ink2,
              title: s.contactUs,
              onTap: () => openWhatsApp(support),
            ),
          _SettingsTile(
            icon: Icons.info_outline_rounded,
            iconBg: AppColors.soft,
            iconColor: AppColors.ink2,
            title: s.aboutApp,
            onTap: () => showAboutDialog(
              context: context,
              applicationName: 'PigeonFly',
              applicationVersion: AppEnv.appVersion,
              children: [Text(s.aboutText, style: AppTextStyles.body)],
            ),
          ),
          _SettingsTile(
            icon: Icons.logout_rounded,
            iconBg: AppColors.danger50,
            iconColor: AppColors.danger,
            title: s.logOut,
            isDanger: true,
            hasChevron: false,
            onTap: () => _logOut(context, s),
          ),
        ],
      ),
    );
  }
}

/// Watching an ad for some time without any, and the choices the law asks for.
class _AdTiles extends StatefulWidget {
  const _AdTiles();

  @override
  State<_AdTiles> createState() => _AdTilesState();
}

class _AdTilesState extends State<_AdTiles> {
  final _google = sl<GoogleAds>();
  bool _busy = false;
  bool _choices = false;

  @override
  void initState() {
    super.initState();
    if (_google.ready) {
      _google.network.hasPrivacyChoices().then((has) {
        if (mounted && has) setState(() => _choices = true);
      });
    }
  }

  Future<void> _watch() async {
    if (_busy) return;
    setState(() => _busy = true);
    final earned = await _google.earnAdFree();
    if (!mounted) return;
    setState(() => _busy = false);
    if (earned == null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppStrings.current.noAdNow)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return ListenableBuilder(
      listenable: _google,
      builder: (context, _) {
        final until = _google.own.adFreeUntil;
        return Column(
          children: [
            if (until != null)
              _SettingsTile(
                icon: Icons.check_rounded,
                iconBg: AppColors.ok50,
                iconColor: AppColors.ok,
                title: s.noAdsUntil(TimeOfDay.fromDateTime(until).format(context)),
                hasChevron: false,
                onTap: () {},
              )
            else if (_google.canEarnAdFree)
              _SettingsTile(
                icon: Icons.play_arrow_rounded,
                iconBg: AppColors.amber50,
                iconColor: AppColors.amberInk,
                title: s.noAdsFor(_google.reward),
                subtitle: s.watchOneAd,
                trailing: _busy
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : null,
                onTap: _watch,
              ),
            if (_choices)
              _SettingsTile(
                icon: Icons.tune_rounded,
                iconBg: AppColors.soft,
                iconColor: AppColors.ink2,
                title: s.adChoices,
                onTap: _google.network.showPrivacyChoices,
              ),
          ],
        );
      },
    );
  }
}

class _SettingsTile extends StatelessWidget {
  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final bool isDanger;
  final bool hasChevron;
  final VoidCallback onTap;

  const _SettingsTile({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.title,
    this.subtitle,
    this.trailing,
    this.isDanger = false,
    this.hasChevron = true,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: AppColors.hair)),
        ),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: iconColor, size: 18),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: AppTextStyles.bodyBold.copyWith(
                      color: isDanger ? AppColors.danger : AppColors.ink,
                    ),
                  ),
                  if (subtitle != null) Text(subtitle!, style: AppTextStyles.caption),
                ],
              ),
            ),
            const SizedBox(width: 10),
            if (trailing != null) ...[
              trailing!,
              const SizedBox(width: 6),
            ],
            if (hasChevron)
              const Icon(Icons.arrow_forward_ios_rounded, size: 14, color: AppColors.mut),
          ],
        ),
      ),
    );
  }
}
