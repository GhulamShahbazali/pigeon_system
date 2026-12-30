import 'package:get_it/get_it.dart';
import '../network/api_client.dart';
import '../network/socket_service.dart';
import '../ads/ads_service.dart';
import '../ads/google_ad_network.dart';
import '../ads/google_ads.dart';
import '../app_status/app_status_service.dart';
import '../local_storage/secure_storage_service.dart';
import '../local_storage/json_cache_service.dart';
import '../../features/tournaments/data/tournaments_repository.dart';
import '../../features/posts/data/posts_repository.dart';
import '../../features/records/data/records_repository.dart';
import '../../features/auth/data/auth_repository.dart';
import '../../features/settings/data/user_repository.dart';
import '../../features/chat/data/chat_repository.dart';
import '../../features/home/data/discovery_repository.dart';
import '../../features/notifications/data/notifications_repository.dart';
import '../../features/notifications/data/unread_badges.dart';
import '../localization/locale_cubit.dart';

final sl = GetIt.instance;

Future<void> initDependencies() async {
  // 1. Storage
  final storageService = SecureStorageService();
  sl.registerSingleton<SecureStorageService>(storageService);
  sl.registerSingleton<JsonCacheService>(JsonCacheService());

  // 2. ApiClient (attaches the real session token once the user logs in)
  final apiClient = ApiClient(storage: storageService);
  sl.registerSingleton<ApiClient>(apiClient);

  // 3. Auth (real Google sign-in -> Firebase -> backend session)
  sl.registerLazySingleton<AuthRepository>(
      () => AuthRepository(sl<ApiClient>(), storageService,
          onSignedOut: () {
            sl<SocketService>().disconnect();
            sl<UnreadBadges>().clear();
            // ignore: discarded_futures
            sl<JsonCacheService>().clear();
          }));

  // 3b. Real-time socket (connect in background; reconnects on its own)
  final socket = SocketService(storageService);
  sl.registerSingleton<SocketService>(socket);
  // ignore: discarded_futures
  socket.connect();

  // 3c. Dialogs from the admin panel (warning, update, suspension, maintenance)
  final appStatus = AppStatusService(apiClient);
  sl.registerSingleton<AppStatusService>(appStatus);
  apiClient.onAccountRefused = appStatus.refresh;
  socket.onAppStatus((_) => appStatus.refresh());

  // 3d. The SuperAdmin's own ads arrive with the same answer
  final ads = AdsService(apiClient, sl<JsonCacheService>());
  sl.registerSingleton<AdsService>(ads);
  appStatus.addListener(() {
    if (appStatus.loaded) ads.update(appStatus.info.ads);
  });
  sl.registerSingleton<GoogleAds>(GoogleAds(ads, const GoogleAdNetwork(), covered: () => appStatus.current != null));
  await ads.restore();

  // 4. Feature Repositories
  sl.registerLazySingleton<TournamentsRepository>(() => TournamentsRepository(sl<ApiClient>()));
  sl.registerLazySingleton<PostsRepository>(() => PostsRepository(sl<ApiClient>()));
  sl.registerLazySingleton<RecordsRepository>(() => RecordsRepository(sl<ApiClient>()));
  sl.registerLazySingleton<UserRepository>(() => UserRepository(sl<ApiClient>()));
  sl.registerLazySingleton<ChatRepository>(() => ChatRepository(sl<ApiClient>()));
  sl.registerLazySingleton<DiscoveryRepository>(() => DiscoveryRepository(sl<ApiClient>()));
  sl.registerLazySingleton<NotificationsRepository>(() => NotificationsRepository(sl<ApiClient>()));
  sl.registerLazySingleton<UnreadBadges>(() => UnreadBadges(sl<ChatRepository>(), sl<NotificationsRepository>()));

  // 5. Localization
  sl.registerLazySingleton<LocaleCubit>(() => LocaleCubit(storageService));
}
