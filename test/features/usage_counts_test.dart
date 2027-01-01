import 'dart:convert';

import 'package:adhkari/core/app_info.dart';
import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/library_api.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/reminders/popup_plan.dart';
import 'package:adhkari/features/stats/app_source.dart';
import 'package:adhkari/features/stats/usage_counts.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/library.dart';

void main() {
  late AppDatabase db;
  late FakeLibraryTransport server;
  final base = Uri.parse(testLibrary);

  setUp(() {
    db = memoryDatabase();
    server = FakeLibraryTransport();
  });
  tearDown(() => db.close());

  Map<String, dynamic> message(int i) =>
      jsonDecode(server.posted[i]) as Map<String, dynamic>;

  test('the install once, an opening once a day, each share once', () async {
    await sendCounts(db, server, base, opened: '2026-03-10');
    expect(message(0), {
      'schema': 1,
      'install': true,
      'open': true,
      'shares': <String, Object?>{},
      'version': appVersion,
    });
    await sendCounts(db, server, base, opened: '2026-03-10');
    expect(server.posted, hasLength(1));

    await noteShare(db, 'a', 'copy');
    await noteShare(db, 'a', 'copy');
    await noteShare(db, librarySharedId('b'), 'whatsapp');
    await sendCounts(db, server, base);
    expect(message(1), {
      'schema': 1,
      'install': false,
      'open': false,
      'shares': {'a@copy': 2, 'lib:b@whatsapp': 1},
    });
    await sendCounts(db, server, base, opened: '2026-03-11');
    expect(message(2)['open'], true);
    expect(message(2)['shares'], isEmpty);
  });

  test('where the app came from goes with an opening only', () async {
    Future<String> source() async => 'play';
    await sendCounts(db, server, base, opened: '2026-03-10', source: source);
    expect(message(0)['source'], 'play');
    await noteShare(db, 'a', 'copy');
    await sendCounts(db, server, base, source: source);
    expect(message(1).keys, isNot(contains('source')));
    expect(message(1).keys, isNot(contains('version')));
  });

  test('without a window the install waits for the next opening', () async {
    await noteShare(db, 'a', 'copy');
    await sendCounts(db, server, base, installs: false);
    expect(message(0)['install'], false);
    await sendCounts(db, server, base, opened: '2026-03-10');
    expect(message(1)['install'], true);
  });

  test('the source is one of a few coarse words', () {
    expect(appSourceOf('com.android.vending', ios: false), 'play');
    expect(appSourceOf(null, ios: false), 'apk');
    expect(
      appSourceOf('com.google.android.packageinstaller', ios: false),
      'apk',
    );
    expect(appSourceOf('com.android.chrome', ios: false), 'apk');
    expect(appSourceOf('com.huawei.appmarket', ios: false), 'other');
    expect(appSourceOf('sandboxReceipt', ios: true), 'testflight');
    expect(appSourceOf('receipt', ios: true), 'appstore');
  });

  test('without a network nothing is lost', () async {
    server.offline = true;
    await noteShare(db, 'a', 'save');
    await sendCounts(db, server, base, opened: '2026-03-10');
    server.offline = false;
    await sendCounts(db, server, base, opened: '2026-03-10');
    expect(message(0)['install'], true);
    expect(message(0)['shares'], {'a@save': 1});
  });

  test('damaged answers and data give nothing', () {
    expect(parsePopular('x'), isEmpty);
    expect(parsePopular('{"schema":2,"items":[{"id":"a"}]}'), isEmpty);
    expect(parsePopular('{"schema":1,"items":[{"id":"a b"},{"id":"ok"}]}'), [
      'ok',
    ]);
    expect(UsageCounts.parse('[]').installed, isFalse);
  });

  test('popups come by day only, and only when switched on', () {
    final now = DateTime(2026, 3, 10, 10);
    expect(popupPlan(now, const AppSettings(), devContent), isEmpty);
    const on = AppSettings(popup: true);
    final plan = popupPlan(now, on, devContent);
    expect(plan.first.at, DateTime(2026, 3, 10, 12));
    expect(plan.every((p) => popupHours.contains(p.at.hour)), isTrue);
    expect(plan, hasLength(popupDays * popupHours.length - 1));
    expect(popupPlan(now, on.copyWith(muted: true), devContent), isEmpty);
  });
}
