import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/hijri.dart';
import 'package:adhkari/core/khatma.dart';
import 'package:adhkari/core/prayer_times.dart';
import 'package:adhkari/core/season.dart';
import 'package:adhkari/features/reminders/adhan_plan.dart';
import 'package:adhkari/features/reminders/notification_plan.dart';
import 'package:adhkari/features/reminders/prayer_planner.dart';
import 'package:adhkari/features/reminders/season_planner.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/push/push_config.dart';
import 'package:adhkari/features/push/push_sync.dart';
import 'package:adhkari/features/remote/remote_app.dart';
import 'package:adhkari/features/remote/remote_news.dart';
import 'package:adhkari/features/remote/remote_store.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/library.dart';
import '../support/remote.dart';

final _now = DateTime.utc(2026, 3, 10, 10);
final _base = Uri.parse(testLibrary);
const _since = '2026-03-10T09:00:00Z';

class _Gateway implements PushGateway {
  final calls = <String>[];
  bool fail = false;
  bool hang = false;

  @override
  Future<void> enable() async {
    if (fail) throw StateError('no number yet');
    calls.add('enable');
  }

  @override
  Future<void> subscribe(String topic) async => calls.add('+$topic');
  @override
  Future<void> unsubscribe(String topic) async => calls.add('-$topic');
  @override
  Future<void> disable() async {
    calls.add('disable');
    if (hang) await Completer<void>().future;
    if (fail) throw StateError('no network');
  }

  @override
  void listen({
    required void Function(String action) onOpen,
    required void Function(PushedMessage message) onForeground,
    required void Function() onNewNumber,
  }) {}
}

RemoteMessage? _card(
  RemoteApp app, {
  String platform = 'android',
  String version = '2.0.0',
  Set<String> handled = const {},
}) => cardMessage(
  app,
  platform: platform,
  version: version,
  now: _now,
  handled: handled,
);

void main() {
  test('reads the pictures of the reciters, by their number', () {
    final app = parseRemoteApp(
      '{"schema":1,"reciters":{"92":"https://example.com/media/a.png",'
      '"x":"https://example.com/b.png","5":7}}',
    )!;
    expect(app.reciters, {92: 'https://example.com/media/a.png'});
    expect(parseRemoteApp('{"schema":1,"reciters":[]}')!.reciters, isEmpty);
  });

  test('reads a message and leaves out what it does not know', () {
    final app = parseRemoteApp(
      appJson(
        messages: [
          messageJson('a', action: {'type': 'screen', 'value': 'qibla'}),
          messageJson('b', action: {'type': 'url', 'value': 'https://x.test'}),
          messageJson('c', extra: {'kind': 'advert'}),
          messageJson('d', extra: {'platform': 'web'}),
          messageJson('e', title: 'x' * 61),
          messageJson('f', extra: {'minVersion': '2'}),
          messageJson('g', extra: {'source': ''}),
          messageJson('h', body: 'one\u0007two'),
          'not a message',
        ],
        switches: {
          'library': {
            'on': false,
            'reason': {'ar': 'سبب'},
          },
          'something': {'on': false},
        },
      ),
    )!;
    expect([for (final m in app.messages) m.id], ['a', 'b']);
    expect(app.messages.first.action!.encode(), 'screen:qibla');
    expect(app.messages.last.action, isNull);
    expect(app.switches.keys, [RemoteFeature.library]);
    expect(app.switches[RemoteFeature.library]!.on, isFalse);
  });

  test('a newer schema, a huge answer and garbage are ignored', () {
    expect(parseRemoteApp(appJson(schema: 2)), isNull);
    expect(parseRemoteApp('[1'), isNull);
    expect(parseRemoteApp(' ' * (remoteMaxJson + 1)), isNull);
  });

  test('the platform, the version and the time decide who sees it', () {
    RemoteApp one(Map<String, Object?> extra) =>
        parseRemoteApp(appJson(messages: [messageJson('a', extra: extra)]))!;
    expect(_card(one({})), isNotNull);
    expect(_card(one({'platform': 'ios'})), isNull);
    expect(_card(one({'platform': 'ios'}), platform: 'ios'), isNotNull);
    expect(_card(one({'minVersion': '2.0.1'})), isNull);
    expect(_card(one({'maxVersion': '1.9.9'})), isNull);
    expect(_card(one({'belowVersion': '2.0.0'})), isNull);
    expect(_card(one({'belowVersion': '2.10.0'}), version: '2.9.0'), isNotNull);
    expect(_card(one({'endsAt': '2026-03-10T09:00:00Z'})), isNull);
    expect(_card(one({'startsAt': '2026-03-10T11:00:00Z'})), isNull);
    expect(_card(one({}), handled: {'a'}), isNull);
  });

  test('the update card gives way to a message that says it', () {
    RemoteApp app({List<Object?> messages = const []}) => parseRemoteApp(
      appJson(messages: messages, latest: {'android': '2.1.0'}),
    )!;
    String? newer(RemoteApp a, {Set<String> handled = const {}}) =>
        newerVersion(
          a,
          platform: 'android',
          version: '2.0.0',
          now: _now,
          handled: handled,
        );
    expect(newer(app()), '2.1.0');
    expect(newer(app(), handled: {updateHandledId('2.1.0')}), isNull);
    final told = messageJson(
      'u',
      extra: {'kind': 'update'},
      action: {'type': 'store'},
    );
    expect(newer(app(messages: [told])), isNull);
  });

  test("a correction holds in its country and month only", () {
    final corrections = parseRemoteApp(
      appJson(
        hijri: [
          {'country': 'EGY', 'year': 1448, 'month': 9, 'days': 1},
        ],
      ),
    )!.hijri;
    // 8 February 2027 is 1 Ramadan 1448 by calculation.
    final ramadan = DateTime(2027, 2, 15);
    expect(remoteHijriDays(corrections, 'EGY', ramadan), 1);
    expect(remoteHijriDays(corrections, 'SAU', ramadan), 0);
    expect(remoteHijriDays(corrections, null, ramadan), 0);
    expect(remoteHijriDays(corrections, 'EGY', DateTime(2027, 5, 1)), 0);
  });

  test("the user's own Hijri correction is remembered", () {
    expect(const AppSettings().hijriChosen, isFalse);
    final chosen = const AppSettings().copyWith(hijriAdjustment: 0);
    expect(chosen.hijriChosen, isTrue);
    expect(AppSettings.fromJson(chosen.toJson()).hijriChosen, isTrue);
    expect(AppSettings.fromJson({'hijriAdjustment': 1}).hijriChosen, isTrue);
    expect(AppSettings.fromJson({}).hijriChosen, isFalse);
  });

  group('the correction in force', () {
    // 1 Ramadan 1448 by calculation, and the days around it.
    final first = DateTime(2027, 2, 8);
    final eve = DateTime(2027, 2, 7);
    final egypt = AppSettings(prayer: cairo);
    HijriShift shift(AppSettings s, int days, {int month = 9}) => hijriShift(
      s,
      [RemoteCorrection(country: 'EGY', year: 1448, month: month, days: days)],
    );

    test('the calculated date', () {
      expect(hijriDateOf(first).month, 9);
      expect(hijriDateOf(first).day, 1);
    });

    test('Ramadan begins a day earlier or later', () {
      int month(DateTime day, int days) => seasonAt(
        day.add(const Duration(hours: 12)),
        shift: shift(egypt, days),
      ).hijri.month;
      expect(month(eve, 1), 9);
      expect(month(first, -1), 8);
      expect(
        ramadanPlan('2027-02-01', shift: shift(egypt, 1))!.start,
        '2027-02-07',
      );
      expect(
        ramadanPlan('2027-02-01', shift: shift(egypt, -1))!.start,
        '2027-02-09',
      );
    });

    test("the user's own choice wins, also when it is nothing", () {
      final own = egypt.copyWith(hijriAdjustment: 0);
      expect(shift(own, 1)(first), 0);
      expect(shift(egypt.copyWith(hijriAdjustment: -1), 2)(first), -1);
    });

    test('another month and another country do not apply', () {
      expect(shift(egypt, 1, month: 12)(first), 0);
      expect(shift(const AppSettings(), 1)(first), 0);
    });

    test('the reminders made in the background use both answers', () async {
      final db = memoryDatabase();
      addTearDown(db.close);
      // The eve of Ramadan by calculation, its first day by the sighting.
      final now = DateTime(2027, 2, 7);
      await db.writeValue(
        remoteAppKey,
        StoredRemote(
          body: appJson(
            hijri: [
              {'country': 'EGY', 'year': 1448, 'month': 9, 'days': 1},
            ],
            switches: {
              'adhan': {'on': false},
            },
          ),
          answered: now,
        ).encode(),
      );
      final adhan = PrayerSound.recordings.first;
      final settings = AppSettings(
        prayer: cairo,
        seasons: const SeasonSettings(suhoor: true),
        prayerAlerts: const PrayerAlerts().withSound(PrayerTime.dhuhr, adhan),
      );
      final facts = await loadReminderFacts(
        db: db,
        settings: settings,
        content: devContent,
        now: now,
      );
      List<Planned> plan(ReminderFacts f) =>
          planAll(now: now, settings: settings, content: devContent, facts: f);
      bool suhoorOnEve(List<Planned> all) => all.any(
        (p) => p.source is PlannedSeason && p.at.day == 7 && p.at.month == 2,
      );
      expect(suhoorOnEve(plan(facts)), isTrue);
      expect(suhoorOnEve(plan(const ReminderFacts())), isFalse);
      expect(plan(const ReminderFacts()).where(isAdhan), isNotEmpty);
      // The recorded adhan is off: the same prayer with the short tone.
      expect(plan(facts).where(isAdhan), isEmpty);
      expect(
        plan(facts).any(
          (p) =>
              p.source is PlannedPrayer &&
              (p.source as PlannedPrayer).sound == PrayerSound.tone,
        ),
        isTrue,
      );
    });
  });

  group('the answer is kept', () {
    late AppDatabase db;
    late FakeLibraryTransport server;

    setUp(() {
      db = memoryDatabase();
      server = FakeLibraryTransport()
        ..pages['/v1/app'] = appJson(
          messages: [messageJson('a')],
          switches: {
            'library': {'on': false},
          },
        );
    });
    tearDown(() => db.close());

    Future<StoredRemote> fetch(DateTime now, {bool force = false}) =>
        fetchRemote(db, server, _base, now, force: force);

    test('asked with no parameter, not again too soon, then by ETag', () async {
      await fetch(_now);
      await fetch(_now.add(const Duration(minutes: 5)));
      expect(server.asked.single.toString(), '$testLibrary/v1/app');
      final later = await fetch(_now.add(const Duration(hours: 1)));
      expect(server.asked, hasLength(2));
      expect(later.at(_now).messages.single.id, 'a');
    });

    test('without a network what was kept holds', () async {
      server.offline = true;
      expect((await fetch(_now)).at(_now).switches, isEmpty);
      server.offline = false;
      await fetch(_now, force: true);
      server.offline = true;
      final kept = await fetch(_now.add(const Duration(days: 1)));
      expect(kept.at(_now).messages, hasLength(1));
      expect(kept.at(_now).switches, isNotEmpty);
      // A switch the server has not confirmed for weeks is let go.
      expect(kept.at(_now.add(const Duration(days: 20))).switches, isEmpty);
    });

    test('a bad answer leaves the good one', () async {
      await fetch(_now);
      server.pages['/v1/app'] = '<html>';
      final after = await fetch(_now, force: true);
      expect(after.at(_now).messages, hasLength(1));
    });

    test(
      'a notification: each once, also two a day, only when wanted',
      () async {
        final shown = <String>[];
        final app = parseRemoteApp(
          appJson(
            messages: [
              messageJson('a', extra: {'notify': true, 'startsAt': _since}),
              messageJson('b', extra: {'notify': true, 'startsAt': _since}),
            ],
          ),
        )!;
        Future<void> check({
          AppSettings settings = const AppSettings(),
          DateTime? now,
        }) => checkRemoteNews(
          db: db,
          settings: settings,
          app: app,
          platform: 'android',
          version: '2.0.0',
          now: now ?? DateTime(2026, 3, 10, 12),
          show: (m) async => shown.add(m.id),
        );
        await check(settings: const AppSettings(libraryNews: false));
        await check(settings: const AppSettings(muted: true));
        await check(now: DateTime(2026, 3, 10, 2));
        expect(shown, isEmpty);
        await check();
        expect(shown.toSet(), {'a', 'b'});
        await check();
        await check(now: DateTime(2026, 3, 11, 12));
        expect(shown, hasLength(2));
      },
    );

    test('what push brings is not notified twice', () async {
      await db.writeValue(pushTopicsKey, jsonEncode(['all']));
      final shown = <String>[];
      await checkRemoteNews(
        db: db,
        settings: const AppSettings(),
        app: parseRemoteApp(
          appJson(
            messages: [
              messageJson('a', extra: {'notify': true, 'push': true}),
            ],
          ),
        )!,
        platform: 'android',
        version: '2.0.0',
        now: DateTime(2026, 3, 10, 12),
        show: (m) async => shown.add(m.id),
      );
      expect(shown, isEmpty);
    });
  });

  group('push', () {
    test('a version the push does not reach notifies by itself', () {
      final app = parseRemoteApp(
        appJson(
          messages: [
            messageJson(
              'a',
              extra: {
                'notify': true,
                'push': true,
                'belowVersion': '2.2.0',
                'pushTo': ['android-2.0.0'],
              },
            ),
          ],
        ),
      )!;
      RemoteMessage? notified(String version) => messageToNotify(
        app,
        platform: 'android',
        version: version,
        now: _now,
        done: const {},
        pushed: true,
      );
      expect(notified('2.0.0'), isNull);
      expect(notified('2.1.0')?.id, 'a');
    });

    test('the trial app listens to the test topics only', () {
      expect(
        pushTopics(
          ios: false,
          dev: true,
          language: 'ar',
          version: '2.0.0',
          library: true,
        ),
        ['test', 'test-android'],
      );
      expect(
        pushTopics(
          ios: true,
          dev: false,
          language: 'en',
          version: '2.0.0',
          library: true,
        ),
        ['all', 'ios', 'lang-en', 'ver-ios-en-2.0.0', 'library'],
      );
    });

    test('nothing starts before news is wanted, and off means off', () async {
      final db = memoryDatabase();
      addTearDown(db.close);
      final gateway = _Gateway();
      Future<void> sync(bool wanted, [List<String> topics = const ['all']]) =>
          syncPush(db, gateway, wanted: wanted, topics: topics);
      await sync(false);
      expect(gateway.calls, isEmpty);
      await sync(true, ['all', 'lang-ar']);
      await sync(true, ['all', 'lang-en']);
      expect(gateway.calls, [
        'enable',
        '+all',
        '+lang-ar',
        'enable',
        '-lang-ar',
        '+lang-en',
      ]);
      gateway.calls.clear();
      await sync(false);
      expect(gateway.calls, ['disable']);
      expect(await readPushTopics(db), isEmpty);
    });

    test('a failure is tried again', () async {
      final db = memoryDatabase();
      addTearDown(db.close);
      final gateway = _Gateway()..fail = true;
      await syncPush(db, gateway, wanted: true, topics: ['all']);
      expect(await readPushTopics(db), isEmpty);
      // Started without a topic: turning news off still throws the number away.
      gateway.fail = false;
      await syncPush(db, gateway, wanted: false, topics: ['all']);
      expect(gateway.calls, ['disable']);
      await syncPush(db, gateway, wanted: true, topics: ['all']);
      expect(await readPushTopics(db), ['all']);
    });

    test('off without a network stays owed and holds nothing up', () async {
      final db = memoryDatabase();
      addTearDown(db.close);
      final gateway = _Gateway();
      Future<void> sync(bool wanted) => syncPush(
        db,
        gateway,
        wanted: wanted,
        topics: ['all'],
        limit: const Duration(milliseconds: 20),
      );
      await sync(true);
      gateway.calls.clear();

      // The service never answers, then fails.
      gateway.hang = true;
      await sync(false);
      expect(gateway.calls, ['disable']);
      expect(await db.readValue(pushStartedKey), pushOwed);
      expect(await readPushed(db), isFalse);
      gateway
        ..hang = false
        ..fail = true;
      await sync(false);
      expect(await db.readValue(pushStartedKey), pushOwed);

      gateway
        ..fail = false
        ..calls.clear();
      await sync(false);
      expect(gateway.calls, ['disable']);
      expect(await db.readValue(pushStartedKey), '0');
      expect(await readPushTopics(db), isEmpty);
    });

    test('turned on again while owed, it subscribes again', () async {
      final db = memoryDatabase();
      addTearDown(db.close);
      final gateway = _Gateway();
      await syncPush(db, gateway, wanted: true, topics: ['all', 'lang-ar']);
      gateway.fail = true;
      await syncPush(db, gateway, wanted: false, topics: ['all']);
      gateway
        ..fail = false
        ..calls.clear();
      await syncPush(db, gateway, wanted: true, topics: ['all', 'lang-en']);
      expect(gateway.calls, ['enable', '-lang-ar', '+all', '+lang-en']);
      expect(await readPushed(db), isTrue);
    });

    test('instant news are on until the user says no', () {
      expect(const AppSettings().instantNews, isTrue);
      expect(const AppSettings().instantNewsAsked, isFalse);
      // Updating without ever having been asked: off was never chosen.
      expect(AppSettings.fromJson({'libraryNews': true}).instantNews, isTrue);
      expect(
        AppSettings.fromJson({'instantNews': false, 'instantNewsAsked': false})
            .instantNews,
        isTrue,
      );
      final no = const AppSettings().copyWith(instantNews: false);
      expect(AppSettings.fromJson(no.toJson()).instantNewsAsked, isTrue);
      expect(AppSettings.fromJson(no.toJson()).instantNews, isFalse);
    });

    test('the values of the app in the repository', () {
      final file = File(pushConfigAsset).readAsStringSync();
      PushConfig? read({bool ios = false, bool dev = false}) =>
          PushConfig.parse(file, ios: ios, dev: dev);
      expect(read()!.appId, contains(':android:'));
      expect(read(dev: true)!.appId, isNot(read()!.appId));
      expect(read(ios: true)!.appId, contains(':ios:'));
      expect(read(ios: true, dev: true), isNull);
      expect(PushConfig.parse('', ios: false, dev: false), isNull);
      // Nothing of a service account belongs here.
      expect(file, isNot(contains('PRIVATE KEY')));
    });
  });
}
