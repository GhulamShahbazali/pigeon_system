import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:pigeon_system/core/ads/ads_service.dart';
import 'package:pigeon_system/core/ads/google_ad_network.dart';
import 'package:pigeon_system/core/ads/google_ad_widgets.dart';
import 'package:pigeon_system/core/ads/google_ads.dart';
import 'package:pigeon_system/core/ads/google_ads_info.dart';
import 'package:pigeon_system/core/ads/screen_route.dart';
import 'package:pigeon_system/core/di/injection_container.dart';
import 'package:pigeon_system/core/local_storage/json_cache_service.dart';
import 'package:pigeon_system/core/local_storage/secure_storage_service.dart';
import 'package:pigeon_system/core/localization/locale_cubit.dart';
import 'package:pigeon_system/core/network/api_client.dart';

class _Api implements ApiClient {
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

class _Ad implements ReadyAd {
  final _Network network;
  final GoogleAdKind kind;
  _Ad(this.network, this.kind);
  @override
  Future<bool> show() async {
    network.shown.add(kind);
    return network.watchedToTheEnd;
  }

  @override
  void dispose() {}
}

class _Network implements GoogleAdNetwork {
  final shown = <GoogleAdKind>[];
  final banners = <String>[];
  int disposed = 0;
  bool broken = false, allowed = true, watchedToTheEnd = false, hasAds = true;
  Completer<void>? slow;

  @override
  Future<bool> start() async => broken ? throw StateError('no Play services') : allowed;
  @override
  Future<ReadyAd?> load(GoogleAdKind kind, String unit) async {
    await slow?.future;
    return hasAds ? _Ad(this, kind) : null;
  }

  @override
  Future<AdView?> loadBanner(String unit, double width) async {
    banners.add(unit);
    return (widget: const SizedBox(height: 50, child: Text('banner')), height: 50.0, dispose: () => disposed++);
  }

  @override
  Future<AdView?> loadNative(String unit, {required bool big}) async => null;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Map<String, dynamic> google({List<String> off = const [], List<String> bannerOff = const [], bool test = true}) => {
      'test': test,
      'units': {
        for (final k in ['banner', 'native', 'interstitial', 'rewarded', 'rewarded_interstitial', 'app_open'])
          k: off.contains(k) ? null : '',
      },
      'posts_gap': 8, 'tournament_list': true, 'every_screens': 3, 'minutes_between': 3, //
      'reward_minutes': 30, 'app_open_hours': 4, 'banner_off': bannerOff,
    };

void main() {
  late _Network network;
  late _Cache cache;
  late AdsService own;
  late GoogleAds ads;
  late DateTime now;
  var covered = false;

  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  GoogleAds make() => GoogleAds(own, network, covered: () => covered, now: () => now);
  void set(Map<String, dynamic>? google) => own.update(AdsInfo.fromJson({'google': google}));

  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    network = _Network();
    cache = _Cache();
    own = AdsService(_Api(), cache);
    now = DateTime(2027, 1, 1, 12);
    covered = false;
    ads = make();
  });
  tearDown(() {
    ads.dispose();
    own.dispose();
  });

  /// Opens and leaves [times] screens.
  Future<void> visit(int times, {String name = '/settings'}) async {
    for (var i = 0; i < times; i++) {
      ads.screenOpened();
      ads.screenLeft(name);
      await pumpEventQueue();
    }
  }

  test('each kind can be off, and test mode uses the sample ids', () {
    final info = GoogleAdsInfo.fromJson(google(off: ['native', 'banner']));
    expect(info.unit(GoogleAdKind.banner), isNull);
    expect(info.postsGap, 0);
    expect(info.tournamentList, isFalse);
    expect(info.unit(GoogleAdKind.interstitial), 'ca-app-pub-3940256099942544/1033173712');
  });

  test('over the screen: after 3 screens, then not again for 3 minutes, and by turns', () async {
    set(google());
    await pumpEventQueue();
    await visit(2);
    expect(network.shown, isEmpty);
    await visit(1);
    expect(network.shown, [GoogleAdKind.interstitial]);
    await visit(5);
    expect(network.shown.length, 1);
    now = now.add(const Duration(minutes: 3));
    await visit(1);
    expect(ads.offering, isTrue, reason: 'a rewarded one asks first');
    expect(network.shown.length, 1);
    ads.answerOffer(false);
    await pumpEventQueue();
    expect(network.shown.length, 1);
    now = now.add(const Duration(minutes: 3));
    await visit(3);
    expect(network.shown, [GoogleAdKind.interstitial, GoogleAdKind.interstitial]);
  });

  test('never under a warning, in a chat, or when the own ad has its turn', () async {
    set(google(off: ['rewarded_interstitial']));
    await pumpEventQueue();
    covered = true;
    await visit(4);
    covered = false;
    ads.screen = '/messages/chat/:name';
    await visit(1);
    ads.screen = '/home';
    expect(network.shown, isEmpty);
    own.update(AdsInfo.fromJson({'google': google(), 'full_screen_per_day': 1, 'items': [{'id': 'a', 'title': 'A'}]}));
    await visit(1, name: '/tournaments/detail/:id');
    expect(network.shown, isEmpty);
    await visit(1);
    expect(network.shown, [GoogleAdKind.interstitial]);
  });

  test('watching to the end ends all ads for the time promised, also after a restart', () async {
    set(google());
    await pumpEventQueue();
    expect(ads.canEarnAdFree, isTrue);
    expect(await ads.earnAdFree(), isFalse);
    expect(own.adFreeUntil, isNull);
    network.watchedToTheEnd = true;
    expect(await ads.earnAdFree(), isTrue);
    expect(own.adFreeUntil, isNotNull);
    expect([ads.bannerFor('post'), ads.nativeUnit, own.postsGap, own.listGap], [null, null, 0, 0]);

    final again = AdsService(_Api(), cache);
    await again.restore();
    expect(again.adFreeUntil, isNotNull);
    expect(again.info.google, isNull);
    again.update(null); // signed out
    expect(again.adFreeUntil, isNull);
    again.dispose();
  });

  test('says so when there is no rewarded ad', () async {
    network.hasAds = false;
    set(google());
    await pumpEventQueue();
    expect(await ads.earnAdFree(), isNull);
  });

  test('opening ad: from the second start on, every 4 hours, and not after a short look elsewhere', () async {
    await own.restore();
    await ads.opening();
    expect(network.shown, isEmpty, reason: 'first start: nothing is known yet');
    set(google(test: false));
    await pumpEventQueue();
    ads.dispose();
    own.dispose();

    own = AdsService(_Api(), cache);
    ads = make();
    await own.restore();
    await ads.opening();
    expect(network.shown, [GoogleAdKind.appOpen]);

    Future<void> away(Duration time) async {
      ads.didChangeAppLifecycleState(AppLifecycleState.paused);
      now = now.add(time);
      ads.didChangeAppLifecycleState(AppLifecycleState.resumed);
      await pumpEventQueue();
    }

    await away(const Duration(hours: 1));
    expect(network.shown.length, 1);
    now = now.add(const Duration(hours: 3));
    await visit(1);
    await away(const Duration(seconds: 5));
    expect(network.shown.length, 1);
    await away(const Duration(minutes: 5));
    expect(network.shown.length, 2);

    Future<void> restart() async {
      ads.dispose();
      own.dispose();
      own = AdsService(_Api(), cache);
      ads = make();
      await own.restore();
      await ads.opening();
      await pumpEventQueue();
    }

    await restart();
    expect(network.shown.length, 2, reason: 'a restart does not make it forget');
    set(google());
    await restart();
    expect(network.shown.length, 3, reason: 'with test ads: every start');
  });

  testWidgets('a slow ad does not keep the app closed', (tester) async {
    cache.saved['google_ads'] = [google()];
    network.slow = Completer();
    await own.restore();
    var open = false;
    unawaited(ads.opening().then((_) => open = true));
    await tester.pump(const Duration(seconds: 4));
    expect(open, isFalse);
    await tester.pump(const Duration(seconds: 2));
    expect(open, isTrue);
    network.slow!.complete();
    await tester.pump();
    expect(network.shown, isEmpty);
  });

  test('a broken ads library never stops the app', () async {
    network.broken = true;
    cache.saved['google_ads'] = [google()];
    await own.restore();
    await ads.opening();
    await visit(4);
    expect([ads.ready, network.shown.length], [false, 0]);
  });

  test('no ads without consent, or when switched off', () async {
    network.allowed = false;
    set(google());
    await pumpEventQueue();
    await visit(5);
    expect([ads.bannerFor('post'), ads.canEarnAdFree, network.shown.length], [null, false, 0]);
  });

  group('on screen', () {
    setUp(() => sl.registerSingleton<GoogleAds>(ads));
    tearDown(sl.reset);

    Future<void> show(WidgetTester tester, Widget page, {double keyboard = 0}) => tester.pumpWidget(BlocProvider(
          create: (_) => LocaleCubit(SecureStorageService()),
          child: MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(viewInsets: EdgeInsets.only(bottom: keyboard)),
              child: RewardOfferHost(ads: ads, child: child!),
            ),
            home: page,
          ),
        ));

    testWidgets('the banner sits under the page, follows the panel and makes way for the keyboard', (tester) async {
      const page = WithBanner(screen: 'post', child: Scaffold(body: Align(alignment: Alignment.bottomLeft, child: Text('last line'))));
      await show(tester, page);
      expect(find.text('banner'), findsNothing);
      set(google());
      await tester.pumpAndSettle();
      expect(tester.getBottomLeft(find.text('last line')).dy, lessThanOrEqualTo(tester.getTopLeft(find.text('banner')).dy));
      await show(tester, page, keyboard: 300);
      expect(find.text('banner'), findsNothing);
      await show(tester, page);
      expect(find.text('banner'), findsOneWidget);
      expect(network.banners.length, 1, reason: 'the same ad, not a new one');
      set(google(bannerOff: ['post']));
      await tester.pumpAndSettle();
      expect(find.text('banner'), findsNothing);
      expect(network.disposed, 1);
    });

    testWidgets('a screen opened without the router has its banner and its name too', (tester) async {
      set(google());
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(MaterialApp(
        navigatorKey: navigator,
        navigatorObservers: [GoogleAdsObserver(() => ads)],
        home: const Scaffold(),
      ));
      navigator.currentState!.push(ScreenRoute('/tournaments/detail/:id', banner: 'tournament', builder: (_) => const Scaffold()));
      await tester.pumpAndSettle();
      expect([find.text('banner').evaluate().length, ads.screen], [1, '/tournaments/detail/:id']);
      navigator.currentState!.push(ScreenRoute('/messages/video', builder: (_) => const Scaffold()));
      await tester.pumpAndSettle();
      expect([find.text('banner').evaluate().length, ads.screen], [0, '/messages/video']);
    });

    test('every screen is opened by the router or a ScreenRoute', () {
      final without = [
        for (final f in Directory('lib').listSync(recursive: true).whereType<File>())
          if (!f.path.endsWith('screen_route.dart') && f.path.endsWith('.dart') && f.readAsStringSync().contains('MaterialPageRoute')) f.path,
      ];
      expect(without, isEmpty);
    });

    testWidgets('the offer counts down, and no thanks means no', (tester) async {
      set(google(off: ['interstitial']));
      await show(tester, const Scaffold());
      await tester.pumpAndSettle();
      Future<void> offer() async {
        for (var i = 0; i < 3; i++) {
          ads.screenOpened();
        }
        ads.screenLeft('/settings');
        await tester.pump();
      }

      await offer();
      expect(find.text('No ads for 30 minutes'), findsOneWidget);
      expect(find.text('Watch now (5)'), findsOneWidget);
      await tester.tap(find.text('No thanks'));
      await tester.pump();
      expect(find.text('No thanks'), findsNothing);
      expect(network.shown, isEmpty);

      now = now.add(const Duration(minutes: 3));
      await offer();
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(seconds: 1));
      }
      expect(network.shown, [GoogleAdKind.rewardedInterstitial]);
      expect(find.text('No thanks'), findsNothing);
    });
  });
}
