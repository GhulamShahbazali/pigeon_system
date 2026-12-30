import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pigeon_system/app/bloc/navigation_bloc.dart';
import 'package:pigeon_system/app/bloc/navigation_event.dart';
import 'package:pigeon_system/core/ads/ads_service.dart';
import 'package:pigeon_system/core/di/injection_container.dart';
import 'package:pigeon_system/core/local_storage/json_cache_service.dart';
import 'package:pigeon_system/core/local_storage/secure_storage_service.dart';
import 'package:pigeon_system/core/localization/locale_cubit.dart';
import 'package:pigeon_system/core/network/api_client.dart';
import 'package:pigeon_system/core/result/result.dart';
import 'package:pigeon_system/features/tournaments/data/models/tournament_card_model.dart';
import 'package:pigeon_system/features/tournaments/data/tournaments_repository.dart';
import 'package:pigeon_system/features/tournaments/presentation/pages/tournaments_list_screen.dart';

class _NoCache extends JsonCacheService {
  @override
  Future<List<dynamic>?> readList(String key) async => null;
  @override
  Future<void> writeList(String key, List<dynamic> data) async {}
}

class _Tournaments extends TournamentsRepository {
  final asked = <String>[];
  List<String> followed = [];

  _Tournaments() : super(ApiClient(storage: SecureStorageService()));

  @override
  Future<Result<List<TournamentCardModel>>> getTournaments({String tab = 'all'}) async {
    asked.add(tab);
    final titles = tab == 'following' ? followed : ['Some cup'];
    return Success([
      for (final t in titles) TournamentCardModel.fromJson({'id': t, 'title': t, 'phase': 'live'}),
    ]);
  }
}

class _NoApi implements ApiClient {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late _Tournaments repo;

  setUp(() {
    repo = _Tournaments();
    sl.registerSingleton<TournamentsRepository>(repo);
    sl.registerSingleton<JsonCacheService>(_NoCache());
    sl.registerSingleton<AdsService>(AdsService(_NoApi(), sl<JsonCacheService>()));
  });
  tearDown(sl.reset);

  testWidgets('followed tournaments have a tab, kept fresh when coming back', (tester) async {
    final navigation = NavigationBloc();
    await tester.pumpWidget(MultiBlocProvider(
      providers: [
        BlocProvider(create: (_) => LocaleCubit(SecureStorageService())),
        BlocProvider.value(value: navigation),
      ],
      child: const MaterialApp(home: TournamentsListScreen()),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Followed'));
    await tester.pumpAndSettle();
    expect(repo.asked, ['all', 'following']);
    expect(find.text('No followed tournaments yet'), findsOneWidget);

    // Followed from the home screen, then back here.
    repo.followed = ['Shaheen Trophy'];
    navigation.add(const NavigationTabChangedEvent(0));
    await tester.pump();
    navigation.add(const NavigationTabChangedEvent(1));
    await tester.pump();
    await tester.pumpAndSettle();
    expect(repo.asked, ['all', 'following', 'following']);
    expect(find.text('Shaheen Trophy'), findsOneWidget);
    expect(find.text('Some cup'), findsNothing);
  });
}
