import 'package:go_router/go_router.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../features/auth/presentation/bloc/auth_bloc.dart';
import '../../features/auth/presentation/bloc/auth_event.dart';
import '../../features/auth/presentation/bloc/auth_state.dart';
import '../../features/auth/presentation/pages/splash_screen.dart';
import '../../features/auth/presentation/pages/sign_in_screen.dart';
import '../../features/auth/presentation/pages/profile_setup_screen.dart';
import '../pages/main_shell_page.dart';
import '../../features/tournaments/presentation/pages/create_tournament_screen.dart';
import '../../features/tournaments/presentation/pages/tournament_detail_screen.dart';
import '../../features/tournaments/presentation/pages/tournament_winner_screen.dart';
import '../../features/posts/data/posts_repository.dart';
import '../../features/posts/presentation/pages/create_post_screen.dart';
import '../../features/posts/presentation/pages/post_detail_screen.dart';
import '../../features/posts/presentation/pages/post_loader_screen.dart';
import '../../features/records/presentation/pages/add_record_screen.dart';
import '../../features/records/presentation/pages/live_record_screen.dart';
import '../../features/settings/presentation/pages/settings_screen.dart';
import '../../features/settings/presentation/pages/edit_profile_screen.dart';
import '../../features/settings/presentation/pages/language_settings_screen.dart';
import '../../features/settings/presentation/pages/notification_privacy_settings_screen.dart';
import '../../features/settings/presentation/pages/other_user_profile_screen.dart';
import '../../features/notifications/presentation/pages/notifications_screen.dart';
import '../../features/chat/presentation/pages/inbox_screen.dart';
import '../../features/chat/presentation/pages/message_requests_screen.dart';
import '../../features/chat/presentation/pages/chat_screen.dart';
import '../../features/tournaments/presentation/pages/tournament_search_screen.dart';
import '../../features/tournaments/presentation/pages/user_tournaments_screen.dart';
import '../../features/records/presentation/pages/records_search_screen.dart';
import '../../features/chat/presentation/pages/chat_search_screen.dart';
import '../../features/home/presentation/pages/find_friends_screen.dart';
import '../../core/ads/google_ad_widgets.dart';
import '../../core/ads/google_ads.dart';
import '../../core/di/injection_container.dart';
import '../../core/localization/app_strings.dart';
import '../../core/logging/app_logger.dart';

/// A screen without the bottom menu. The panel decides by [name] whether a
/// banner shows under it (backend: modules/ads/google-ads.ts).
GoRoute _withBanner(String name, {required String path, required GoRouterWidgetBuilder builder}) => GoRoute(
      path: path,
      builder: (context, state) => WithBanner(screen: name, child: builder(context, state)),
    );

final GoRouter appRouter = GoRouter(
  initialLocation: '/',
  observers: [ScreenLogger(), GoogleAdsObserver(sl.call<GoogleAds>)],
  routes: [
    GoRoute(
      path: '/',
      builder: (context, state) => const SplashScreen(),
    ),
    GoRoute(
      path: '/auth/sign-in',
      builder: (context, state) => BlocListener<AuthBloc, AuthState>(
        listener: (context, s) {
          if (s.status == AuthStatus.authenticated) {
            context.go('/home');
          } else if (s.status == AuthStatus.needsProfileSetup) {
            context.go('/auth/profile-setup');
          } else if (s.status == AuthStatus.error) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(s.errorMessage ?? AppStrings.current.signInFailed)),
            );
          }
        },
        child: SignInScreen(
          // Trigger the REAL Google sign-in (native picker -> Firebase -> backend).
          onGoogleSignIn: () => context.read<AuthBloc>().add(AuthGoogleSignInRequestedEvent()),
          onAppleSignIn: () => context.read<AuthBloc>().add(AuthAppleSignInRequestedEvent()),
        ),
      ),
    ),
    GoRoute(
      path: '/auth/profile-setup',
      // The screen dispatches AuthProfileSubmittedEvent itself and calls onContinue
      // once the backend completes signup (status = authenticated).
      builder: (context, state) => ProfileSetupScreen(
        onContinue: () => context.go('/home'),
      ),
    ),
    GoRoute(
      path: '/home',
      builder: (context, state) => const MainShellPage(),
    ),
    // Tournaments routes
    _withBanner(
      'create_tournament',
      path: '/tournaments/create',
      builder: (context, state) => const CreateTournamentScreen(),
    ),
    _withBanner(
      'tournament',
      path: '/tournaments/detail/:id',
      builder: (context, state) {
        final id = state.pathParameters['id'] ?? 'city-loft';
        final isOwner = state.uri.queryParameters['isOwner'] == 'true';
        return TournamentDetailScreen(
          tournamentId: id,
          isOwner: isOwner,
        );
      },
    ),
    _withBanner(
      'winner',
      path: '/tournaments/winner/:id',
      builder: (context, state) {
        final id = state.pathParameters['id'] ?? '';
        final title = state.uri.queryParameters['title'];
        return TournamentWinnerScreen(
          tournamentId: id,
          tournamentTitle: title,
        );
      },
    ),
    _withBanner(
      'my_tournaments',
      path: '/profile/tournaments',
      builder: (context, state) {
        final initialTab = state.uri.queryParameters['tab'];
        return UserTournamentsScreen(initialTab: initialTab);
      },
    ),
    // Posts routes
    _withBanner(
      'create_post',
      path: '/posts/create',
      builder: (context, state) => const CreatePostScreen(),
    ),
    _withBanner(
      'create_post',
      path: '/posts/edit',
      builder: (context, state) => CreatePostScreen(post: state.extra! as PostContent),
    ),
    _withBanner(
      'post',
      path: '/posts/detail',
      builder: (context, state) {
        return PostDetailScreen.of(context, state.extra! as PostModel);
      },
    ),
    _withBanner(
      'post',
      path: '/posts/detail/:id',
      builder: (context, state) => PostLoaderScreen(postId: state.pathParameters['id']!),
    ),
    // Records routes
    _withBanner(
      'add_record',
      path: '/records/create',
      builder: (context, state) => const AddRecordScreen(),
    ),
    _withBanner(
      'live_record',
      path: '/records/live',
      builder: (context, state) => const LiveRecordScreen(),
    ),
    _withBanner(
      'live_record',
      path: '/records/live/:id',
      builder: (context, state) {
        final id = state.pathParameters['id'];
        final isOwner = state.uri.queryParameters['isOwner'] == 'true';
        final loftName = state.uri.queryParameters['loftName'];
        return LiveRecordScreen(
          recordId: id,
          isOwner: isOwner,
          loftName: loftName,
        );
      },
    ),
    // Settings routes
    _withBanner(
      'settings',
      path: '/settings',
      builder: (context, state) => const SettingsScreen(),
    ),
    _withBanner(
      'edit_profile',
      path: '/settings/edit-profile',
      builder: (context, state) => const EditProfileScreen(),
    ),
    _withBanner(
      'language',
      path: '/settings/language',
      builder: (context, state) => const LanguageSettingsScreen(),
    ),
    _withBanner(
      'notification_settings',
      path: '/settings/notifications',
      builder: (context, state) => const NotificationPrivacySettingsScreen(),
    ),
    _withBanner(
      'profile',
      path: '/user/:id',
      builder: (context, state) {
        final id = state.pathParameters['id'] ?? '';
        final extra = state.extra;
        // extra may be a PostAuthorModel (from a post's author tap) for an instant
        // name/photo before the full profile loads; else fall back to a query param.
        String? initialName = state.uri.queryParameters['name'];
        String? initialPhoto;
        try {
          initialName ??= (extra as dynamic)?.displayName as String?;
          initialPhoto = (extra as dynamic)?.photoUrl as String?;
        } catch (_) {}
        return OtherUserProfileScreen(
          userId: id,
          initialName: initialName,
          initialPhotoUrl: initialPhoto,
        );
      },
    ),
    // Notifications & Chat routes
    _withBanner(
      'notifications',
      path: '/notifications',
      builder: (context, state) => const NotificationsScreen(),
    ),
    _withBanner(
      'inbox',
      path: '/messages',
      builder: (context, state) => const InboxScreen(),
    ),
    _withBanner(
      'requests',
      path: '/messages/requests',
      builder: (context, state) => const MessageRequestsScreen(),
    ),
    _withBanner(
      'chat',
      path: '/messages/chat/:name',
      builder: (context, state) => ChatScreen(
        contactName: state.pathParameters['name'] ?? 'Chat',
        conversationId: state.uri.queryParameters['conversationId'],
        otherUserId: state.uri.queryParameters['otherUserId'],
        contactPhotoUrl: state.uri.queryParameters['photo'],
      ),
    ),
    _withBanner(
      'search',
      path: '/tournaments/search',
      builder: (context, state) => const TournamentSearchScreen(),
    ),
    _withBanner(
      'search',
      path: '/records/search',
      builder: (context, state) => const RecordsSearchScreen(),
    ),
    _withBanner(
      'search',
      path: '/messages/search',
      builder: (context, state) => const ChatSearchScreen(),
    ),
    _withBanner(
      'find_friends',
      path: '/discovery/find-friends',
      builder: (context, state) => const FindFriendsScreen(),
    ),
  ],
);
