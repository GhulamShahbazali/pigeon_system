import 'package:flutter/material.dart';
import '../localization/app_strings.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../utils/contact_launcher.dart';
import '../widgets/app_button.dart';
import 'app_dialog.dart';
import 'app_status_service.dart';

/// Keeps the server's dialogs on top of every screen of the app.
class AppStatusGate extends StatefulWidget {
  final AppStatusService status;
  final VoidCallback onSignOut;
  final Widget child;

  const AppStatusGate({super.key, required this.status, required this.onSignOut, required this.child});

  @override
  State<AppStatusGate> createState() => _AppStatusGateState();
}

class _AppStatusGateState extends State<AppStatusGate> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) widget.status.refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.status,
      builder: (context, _) {
        final dialog = widget.status.current;
        return Stack(
          fit: StackFit.expand,
          children: [
            // Behind a dialog nothing can be tapped, typed in or read aloud.
            ExcludeFocus(
              excluding: dialog != null,
              child: ExcludeSemantics(excluding: dialog != null, child: widget.child),
            ),
            if (dialog != null) ...[
              const ColoredBox(color: Color(0x8C0B1020)),
              SafeArea(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: _DialogCard(dialog: dialog, status: widget.status, onSignOut: widget.onSignOut),
                  ),
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _DialogCard extends StatelessWidget {
  final AppDialog dialog;
  final AppStatusService status;
  final VoidCallback onSignOut;

  const _DialogCard({required this.dialog, required this.status, required this.onSignOut});

  static const _androidStore = 'https://play.google.com/store/apps/details?id=com.pegions_fly.app.pegions_fly';

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final message = dialog.messageIn(s);
    final until = dialog.until;
    final (icon, color, background) = switch (dialog.type) {
      AppDialogType.maintenance => (Icons.build_rounded, AppColors.brand, AppColors.brand50),
      AppDialogType.suspended || AppDialogType.blocked => (Icons.block_rounded, AppColors.danger, AppColors.danger50),
      AppDialogType.update => (Icons.arrow_upward_rounded, AppColors.brand, AppColors.brand50),
      AppDialogType.warning => (Icons.priority_high_rounded, AppColors.amberInk, AppColors.amber50),
      AppDialogType.message => (Icons.info_outline_rounded, AppColors.brand, AppColors.brand50),
    };
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 380),
      child: Material(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(22),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 26, 22, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(color: background, shape: BoxShape.circle),
                child: Icon(icon, color: color, size: 30),
              ),
              const SizedBox(height: 16),
              Text(dialog.titleIn(s), style: AppTextStyles.h3, textAlign: TextAlign.center),
              if (message.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(message, style: AppTextStyles.body, textAlign: TextAlign.center),
              ],
              if (until != null) ...[
                const SizedBox(height: 10),
                Text(
                  s.suspendedUntil(until, TimeOfDay.fromDateTime(until).format(context)),
                  style: AppTextStyles.bodyBold,
                  textAlign: TextAlign.center,
                ),
              ],
              const SizedBox(height: 20),
              ..._actions(context, s),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _actions(BuildContext context, AppStrings s) {
    switch (dialog.type) {
      case AppDialogType.maintenance:
        return [AppButton(text: s.tryAgain, onPressed: status.refresh)];
      case AppDialogType.suspended:
      case AppDialogType.blocked:
        final support = status.info.supportWhatsApp;
        return [
          if (support != null) ...[
            AppButton(text: s.contactUs, onPressed: () => openWhatsApp(support)),
            const SizedBox(height: 10),
          ],
          AppButton(text: s.logOut, variant: AppButtonVariant.ghost, onPressed: onSignOut),
        ];
      case AppDialogType.update:
        final url = dialog.url ?? (Theme.of(context).platform == TargetPlatform.iOS ? null : _androidStore);
        return [
          if (url != null) AppButton(text: s.updateNow, onPressed: () => openLink(url)),
          if (dialog.dismissible) ...[
            const SizedBox(height: 10),
            AppButton(text: s.later, variant: AppButtonVariant.ghost, onPressed: () => status.close(dialog)),
          ],
        ];
      case AppDialogType.warning:
        return [AppButton(text: s.iUnderstand, onPressed: () => status.close(dialog))];
      case AppDialogType.message:
        return [AppButton(text: s.ok, onPressed: () => status.close(dialog))];
    }
  }
}
