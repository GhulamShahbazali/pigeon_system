import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'core/photo_credits.dart';
import 'core/theme/app_theme.dart';
import 'app/router/app_router.dart';
import 'features/auth/presentation/bloc/auth_bloc.dart';
import 'features/auth/presentation/bloc/auth_event.dart';
import 'features/auth/data/auth_repository.dart';
import 'core/notifications/push_notification_service.dart';

import 'core/di/injection_container.dart';
import 'core/ads/ad_widgets.dart';
import 'core/ads/ads_service.dart';
import 'core/ads/google_ad_widgets.dart';
import 'core/ads/google_ads.dart';
import 'core/app_status/app_status_gate.dart';
import 'core/app_status/app_status_service.dart';
import 'core/widgets/twelve_hour_clock.dart';
import 'features/auth/presentation/bloc/auth_state.dart';

import 'core/localization/locale_cubit.dart';
import 'core/logging/app_logger.dart';
import 'config/env/app_env.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  AppLogger.catchUnhandled();
  registerPhotoCredits();
  AppLogger.info('APP', 'started · server ${AppEnv.baseUrl}');
  // Android reads config from google-services.json via the Google Services plugin.
  try {
    await Firebase.initializeApp();
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
    await PushNotificationService.init();
  } catch (e, stack) {
    AppLogger.error('APP', 'Firebase did not start', e, stack);
  }
  await initDependencies();
  runApp(const PigeonFlyApp());
}

class PigeonFlyApp extends StatelessWidget {
  const PigeonFlyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<AuthBloc>(
          create: (_) => AuthBloc(sl<AuthRepository>())..add(AuthCheckRequestedEvent()),
        ),
        BlocProvider<LocaleCubit>(
          create: (_) => sl<LocaleCubit>(),
        ),
      ],
      child: BlocBuilder<LocaleCubit, AppLanguage>(
        builder: (context, lang) {
          return MaterialApp.router(
            title: 'PigeonFly',
            debugShowCheckedModeBanner: false,
            scaffoldMessengerKey: PushNotificationService.scaffoldMessengerKey,
            theme: AppTheme.lightTheme,
            routerConfig: appRouter,
            locale: lang.locale,
            supportedLocales: [for (final l in AppLanguage.values) l.locale],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            builder: (context, child) {
              return Directionality(
                textDirection: lang.direction,
                child: TwelveHourClock(
                  child: _WithAppStatus(child: child ?? const SizedBox.shrink()),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

/// Connects the dialogs from the admin panel to who is signed in.
class _WithAppStatus extends StatefulWidget {
  final Widget child;
  const _WithAppStatus({required this.child});

  @override
  State<_WithAppStatus> createState() => _WithAppStatusState();
}

class _WithAppStatusState extends State<_WithAppStatus> {
  final _status = sl<AppStatusService>();

  @override
  void initState() {
    super.initState();
    _status.onSessionEnded = _signOut;
    _follow(context.read<AuthBloc>().state);
  }

  @override
  void dispose() {
    _status.onSessionEnded = null;
    super.dispose();
  }

  void _follow(AuthState state) => _status.setSignedIn(state.status == AuthStatus.authenticated);

  Future<void> _signOut() async {
    final auth = context.read<AuthBloc>();
    if (auth.state.status != AuthStatus.authenticated) return;
    final signedOut = auth.stream.firstWhere((s) => s.status == AuthStatus.unauthenticated);
    auth.add(AuthLogoutRequestedEvent());
    await signedOut;
    appRouter.go('/auth/sign-in');
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<AuthBloc, AuthState>(
      listenWhen: (before, now) =>
          before.status != now.status &&
          (now.status == AuthStatus.authenticated || now.status == AuthStatus.unauthenticated),
      listener: (_, state) => _follow(state),
      child: AppStatusGate(
        status: _status,
        onSignOut: _signOut,
        child: FullScreenAdHost(
          ads: sl<AdsService>(),
          child: RewardOfferHost(ads: sl<GoogleAds>(), child: widget.child),
        ),
      ),
    );
  }
}
