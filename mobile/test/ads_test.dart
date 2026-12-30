import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:pigeon_system/core/ads/ad_widgets.dart';
import 'package:pigeon_system/core/ads/ads_service.dart';
import 'package:pigeon_system/core/local_storage/json_cache_service.dart';
import 'package:pigeon_system/core/local_storage/secure_storage_service.dart';
import 'package:pigeon_system/core/localization/locale_cubit.dart';
import 'package:pigeon_system/core/network/api_client.dart';
import 'package:pigeon_system/core/result/result.dart';

class _Api implements ApiClient {
  final posted = <String>[];

  @override
  Future<Result<T>> post<T>(String path,
      {dynamic data, Map<String, dynamic>? queryParameters, T Function(dynamic data)? fromJson}) async {
    posted.add(path);
    return FailureResult(message: 'offline');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Cache extends JsonCacheService {
  final saved = <String, List<dynamic>>{};

  @override
  Future<List<dynamic>?> readList(String key) async => saved[key];

  @override
  Future<void> writeList(String key, List<dynamic> data) async => saved[key] = data;
}

AdsInfo info({int perDay = 0, bool appOpen = false, int ads = 2}) => AdsInfo.fromJson({
      'posts_gap': 8,
      'full_screen_per_day': perDay,
      'app_open': appOpen,
      'items': [
        for (var i = 0; i < ads; i++) {'id': 'a$i', 'title': 'Feed $i', 'body': 'Fresh race mix'},
      ],
    });

void main() {
  late _Api api;
  late AdsService ads;

  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  setUp(() {
    api = _Api();
    ads = AdsService(api, _Cache());
  });

  test('an ad comes after every 3 posts and no post is lost', () {
    const slots = AdSlots(7, 3);
    final list = [for (var i = 0; i < slots.count; i++) slots.adAt(i) != null ? 'ad${slots.adAt(i)}' : '${slots.itemAt(i)}'];
    expect(list, ['0', '1', '2', 'ad0', '3', '4', '5', 'ad1', '6']);
    expect(const AdSlots(4, 0).count, 4);
    expect(const AdSlots(4, 0).adAt(3), isNull);
    expect(const AdSlots(0, 8).count, 0);
    expect([const AdSlots(4, 8).count, const AdSlots(4, 8).adAt(4)], [5, 0], reason: 'a short list has one at its end');
    expect(const AdSlots(2, 8).count, 2, reason: 'a very short one has none');
  });

  test('at most two full screen ads a day', () async {
    ads.update(info(perDay: 2));
    for (final expected in ['a0', 'a1', null]) {
      await ads.leftTournament();
      expect(ads.fullScreen?.id, expected);
      ads.closeFullScreen();
    }
  });

  test('the ad at the start shows once, and signing out ends all ads', () {
    ads.update(null);
    expect(ads.fullScreen, isNull);
    ads.update(info(appOpen: true));
    expect(ads.fullScreen?.id, 'a0');
    ads.closeFullScreen();
    ads.update(info(appOpen: true));
    expect(ads.fullScreen, isNull);
    ads.update(null);
    expect(ads.pick(0), isNull);
    expect(ads.postsGap, 0);
  });

  test('a look is reported once an hour', () {
    ads.update(info());
    ads.seen(ads.pick(0)!);
    ads.seen(ads.pick(0)!);
    ads.seen(ads.pick(1)!);
    expect(api.posted, ['/ads/a0/view', '/ads/a1/view']);
  });

  testWidgets('a full screen ad covers the app and closes at once', (tester) async {
    var tapped = 0;
    ads.update(info(appOpen: true));
    await tester.pumpWidget(BlocProvider(
      create: (_) => LocaleCubit(SecureStorageService()),
      child: MaterialApp(
        builder: (context, child) => FullScreenAdHost(ads: ads, child: child!),
        home: Scaffold(body: TextButton(onPressed: () => tapped++, child: const Text('Under'))),
      ),
    ));
    expect(find.text('Feed 0'), findsOneWidget);
    await tester.tap(find.text('Under'), warnIfMissed: false);
    expect(tapped, 0);
    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pump();
    expect(find.text('Feed 0'), findsNothing);
    await tester.tap(find.text('Under'));
    expect(tapped, 1);
    expect(api.posted, ['/ads/a0/view']);
  });
}
