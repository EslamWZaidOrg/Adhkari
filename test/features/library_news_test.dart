import 'dart:convert';
import 'dart:typed_data';

import 'package:adhkari/app/router.dart';
import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/library_api.dart';
import 'package:adhkari/core/library_cache.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/online_library/library_item_screen.dart';
import 'package:adhkari/features/online_library/library_news.dart';
import 'package:adhkari/features/online_library/library_repository.dart';
import 'package:adhkari/features/online_library/online_library_screen.dart';
import 'package:adhkari/features/reminders/link_opener.dart';
import 'package:adhkari/features/reminders/notification_target.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app.dart';
import '../support/library.dart';

Map<String, Object?> _item(String id, String at, {String type = 'image'}) => {
  ...itemJson(id, type: type),
  'publishedAt': at,
};

void main() {
  late AppDatabase db;
  late FakeLibraryTransport server;
  late List<(List<String>, Uint8List?)> shown;
  final noon = DateTime(2026, 3, 10, 12);

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    server = FakeLibraryTransport()..publish(dot);
    shown = [];
  });
  tearDown(() => db.close());

  void publish(List<Object?> items) =>
      server.pages['/v1/library'] = pageJson(items);

  Future<void> check({
    DateTime? now,
    AppSettings settings = const AppSettings(),
  }) => checkLibraryNews(
    db: db,
    settings: settings,
    repository: LibraryRepository(
      Uri.parse(testLibrary),
      server,
      LibraryCache(null),
    ),
    now: now ?? noon,
    show: (news, picture) async =>
        shown.add(([for (final item in news) item.id], picture)),
  );

  test('what a push told of is not said again', () async {
    publish([]);
    await check();
    publish([
      {
        ..._item('a', '2026-03-10T08:00:00Z'),
        'announced': {
          'id': 'p1',
          'text': 'عنوان',
          'at': '2026-03-10T08:00:00Z',
          'one': true,
        },
      },
    ]);
    await checkLibraryNews(
      db: db,
      settings: const AppSettings(),
      repository: LibraryRepository(
        Uri.parse(testLibrary),
        server,
        LibraryCache(null),
      ),
      now: noon,
      pushedSince: DateTime.utc(2026, 3),
      show: (news, picture) async => shown.add((const [], picture)),
    );
    expect(shown, isEmpty);
    // A phone without push hears of it from here.
    await db.writeValue(libraryNewsKey, '{}');
    await check();
    expect(shown.single.$1, ['a']);
  });

  test('the first look tells nothing, then each thing once', () async {
    final old = _item('a', '2026-03-09T00:00:00Z');
    publish([old]);
    await check();
    expect(shown, isEmpty);

    publish([_item('b', '2026-03-10T08:00:00Z'), old]);
    await check();
    expect(shown.single.$1, ['b']);
    expect(shown.single.$2, dot);
    await check();
    expect(shown, hasLength(1));
  });

  test('an empty library counts from its first item', () async {
    publish([]);
    await check();
    publish([_item('a', '2026-03-10T08:00:00Z')]);
    await check();
    expect(shown.single.$1, ['a']);
  });

  test('several at once, the newest first, a pinned old one not', () async {
    publish([_item('a', '2026-03-01T00:00:00Z')]);
    await check();
    publish([
      _item('a', '2026-03-01T00:00:00Z'),
      _item('b', '2026-03-10T07:00:00Z'),
      _item('c', '2026-03-10T08:00:00Z', type: 'article'),
    ]);
    await check();
    expect(shown.single.$1, ['c', 'b']);
  });

  test('news from long ago is no news', () async {
    publish([]);
    await check();
    publish([_item('a', '2026-03-01T00:00:00Z')]);
    await check();
    expect(shown, isEmpty);
  });

  test('asks nothing at night, when muted or switched off', () async {
    publish([]);
    await check(now: DateTime(2026, 3, 10, 23, 30));
    await check(settings: const AppSettings(muted: true));
    await check(settings: const AppSettings(libraryNews: false));
    expect(server.asked, isEmpty);
  });

  test('no network, or a failed notification, is tried again', () async {
    publish([]);
    await check();
    publish([_item('a', '2026-03-10T08:00:00Z')]);
    server.offline = true;
    await check();
    expect(shown, isEmpty);
    server.offline = false;
    await expectLater(
      checkLibraryNews(
        db: db,
        settings: const AppSettings(),
        repository: LibraryRepository(
          Uri.parse(testLibrary),
          server,
          LibraryCache(null),
        ),
        now: noon,
        show: (_, _) async => throw StateError('test'),
      ),
      throwsStateError,
    );
    await check();
    expect(shown.single.$1, ['a']);
  });

  test('a picture that cannot be had does not cost the words', () async {
    publish([]);
    await check();
    server.media.clear();
    publish([_item('a', '2026-03-10T08:00:00Z')]);
    await check();
    expect(shown.single.$1, ['a']);
    expect(shown.single.$2, isNull);
  });

  test('what one list showed says nothing about the other', () async {
    publish([]);
    await check();
    final article = _item('b', '2026-03-10T07:00:00Z', type: 'article');
    final picture = _item('a', '2026-03-10T08:00:00Z');
    await markLibrarySeen(
      db,
      parseLibraryPage(pageJson([picture]), Uri.parse(testLibrary)).items,
    );
    publish([picture, article]);
    await check();
    expect(shown.single.$1, ['b']);
  });

  test('damaged data counts as nothing stored', () {
    expect(parseLibrarySeen(null), isNull);
    expect(parseLibrarySeen('x'), isNull);
    expect(parseLibrarySeen('[]'), isNull);
  });

  testWidgets('a tap opens the item, or the list of several', (tester) async {
    final library = TestLibrary();
    final item = _item('a', '2026-03-10T08:00:00Z', type: 'article');
    library.transport.pages.addAll({
      '/v1/library': pageJson([item]),
      '/v1/library?type=image': pageJson([]),
      '/v1/items/a': jsonEncode({'schema': 1, 'item': item}),
    });
    await TestApp(extra: library.overrides).pump(tester);
    final opener = ProviderScope.containerOf(
      tester.element(find.byType(Navigator).first),
    ).read(linkOpenerProvider);
    opener.open(
      NotificationTarget.parse(NotificationTarget.libraryPayload('a'))!,
    );
    await tester.pumpAndSettle();
    expect(find.byType(LibraryItemScreen), findsOneWidget);
    opener.open(NotificationTarget.parse(NotificationTarget.libraryPayload())!);
    await tester.pumpAndSettle();
    expect(find.byType(LibraryItemScreen), findsNothing);
    expect(find.byType(OnlineLibraryScreen), findsOneWidget);
    expect(AppRoutes.onlineLibrary, isNotEmpty);
  });
}
