import 'package:adhkari/app/widgets/app_card.dart';
import 'package:adhkari/core/inbox.dart';
import 'package:adhkari/features/inbox/inbox_button.dart';
import 'package:adhkari/features/inbox/inbox_screen.dart';
import 'package:adhkari/features/inbox/inbox_store.dart';
import 'package:adhkari/features/prayer/prayer_times_screen.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app.dart';

final _l10n = lookupAppLocalizations(const Locale('ar'));

Future<TestApp> _app(WidgetTester tester, List<InboxEntry> entries) async {
  tester.view.physicalSize = const Size(360, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final app = TestApp();
  await updateInbox(app.db, (_) => Inbox(entries: entries));
  await app.pump(tester);
  return app;
}

InboxEntry _entry(
  String id,
  InboxKind kind, {
  int hour = 7,
  int day = 10,
  String payload = 'morning',
}) => InboxEntry(
  id: id,
  kind: kind,
  at: DateTime(2026, 3, day, hour).toUtc(),
  title: 'عنوان $id',
  body: 'نص $id',
  payload: payload,
);

Future<void> _open(WidgetTester tester) async {
  await tester.tap(find.byType(InboxButton));
  await tester.pumpAndSettle();
}

Future<Inbox> _stored(TestApp app) async =>
    parseInbox(await app.db.readValue(inboxKey));

void main() {
  testWidgets('the dot goes once the page was opened', (tester) async {
    final app = await _app(tester, [_entry('a', InboxKind.wird)]);
    expect(find.byTooltip(_l10n.inboxNew), findsOneWidget);
    await _open(tester);
    expect(find.text('عنوان a'), findsOneWidget);
    // Still marked as new in this visit.
    expect(find.text(_l10n.inboxUnread), findsOneWidget);
    expect((await _stored(app)).entries.single.read, isTrue);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.byTooltip(_l10n.inboxTitle), findsOneWidget);
    await app.kill(tester);
  });

  testWidgets('a swipe removes one and undo brings it back', (tester) async {
    final app = await _app(tester, [_entry('a', InboxKind.wird)]);
    await _open(tester);
    await tester.drag(find.text('عنوان a'), const Offset(500, 0));
    await tester.pumpAndSettle();
    expect(find.text(_l10n.inboxEmpty), findsOneWidget);
    expect((await _stored(app)).entries, isEmpty);
    await tester.tap(find.text(_l10n.undo));
    await tester.pumpAndSettle();
    expect(find.text('عنوان a'), findsOneWidget);
    await app.kill(tester);
  });

  testWidgets('clearing all asks first', (tester) async {
    final app = await _app(tester, [
      _entry('a', InboxKind.wird),
      _entry('b', InboxKind.message, payload: 'message:'),
    ]);
    await _open(tester);
    await tester.tap(find.text(_l10n.inboxClear));
    await tester.pumpAndSettle();
    await tester.tap(find.text(_l10n.cancel));
    await tester.pumpAndSettle();
    expect((await _stored(app)).entries, hasLength(2));
    await tester.tap(find.text(_l10n.inboxClear));
    await tester.pumpAndSettle();
    await tester.tap(find.text(_l10n.inboxClearYes));
    await tester.pumpAndSettle();
    expect(find.text(_l10n.inboxEmpty), findsOneWidget);
    expect((await _stored(app)).entries, isEmpty);
    await app.kill(tester);
  });

  testWidgets('news are filtered, grouped lines say their number, and a tap '
      'opens what the notification would', (tester) async {
    final app = await _app(tester, [
      for (var i = 0; i < 3; i++)
        _entry('p$i', InboxKind.prayer, hour: 5 + i, payload: 'prayer'),
      _entry('m', InboxKind.message, day: 9, payload: 'message:'),
      _entry('q', InboxKind.quran, day: 5, payload: 'screen'),
    ]);
    await _open(tester);
    final group = _l10n.inboxGroup(_l10n.inboxGroupPrayer, '٣');
    expect(find.text(group), findsOneWidget);
    expect(find.text(_l10n.today), findsOneWidget);
    expect(find.text(_l10n.inboxYesterday), findsOneWidget);
    expect(find.text(_l10n.inboxOlder), findsOneWidget);
    // A message with nothing to open is no button.
    final card = tester.widget<AppCard>(
      find.ancestor(of: find.text('عنوان m'), matching: find.byType(AppCard)),
    );
    expect(card.onTap, isNull);
    await tester.tap(find.text(_l10n.inboxNews));
    await tester.pumpAndSettle();
    expect(find.text(group), findsNothing);
    expect(find.text('عنوان m'), findsOneWidget);
    await tester.tap(find.text(_l10n.inboxAll));
    await tester.pumpAndSettle();
    await tester.tap(find.text(group));
    await tester.pumpAndSettle();
    expect(find.byType(InboxScreen), findsNothing);
    expect(find.byType(PrayerTimesScreen), findsOneWidget);
    await app.kill(tester);
  });

  testWidgets('fits a small screen with large text', (tester) async {
    final app = TestApp();
    await updateInbox(
      app.db,
      (_) => Inbox(entries: [_entry('a', InboxKind.message)]),
    );
    useSmallScreen(tester, textScale: 2);
    await app.pump(tester);
    await _open(tester);
    expect(tester.takeException(), isNull);
    await app.kill(tester);
  });
}
