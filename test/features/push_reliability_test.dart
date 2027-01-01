import 'dart:async';

import 'package:adhkari/app/router.dart';
import 'package:adhkari/core/library_api.dart';
import 'package:adhkari/features/push/news_status_row.dart';
import 'package:adhkari/features/push/push_providers.dart';
import 'package:adhkari/features/push/push_sync.dart';
import 'package:adhkari/features/remote/remote_store.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app.dart';

final _l10n = lookupAppLocalizations(const Locale('ar'));

class _Gateway implements PushGateway {
  final calls = <String>[];
  Object? failure;
  void Function(PushedMessage message)? arrive;
  void Function()? newNumber;

  @override
  Future<void> enable() async => calls.add('enable');
  @override
  Future<void> subscribe(String topic) async {
    if (failure case final failure?) throw failure;
    calls.add('+$topic');
  }

  @override
  Future<void> unsubscribe(String topic) async => calls.add('-$topic');
  @override
  Future<void> disable() async => calls.add('disable');
  @override
  void listen({
    required void Function(String action) onOpen,
    required void Function(PushedMessage message) onForeground,
    required void Function() onNewNumber,
  }) {
    arrive = onForeground;
    newNumber = onNewNumber;
  }
}

const _topics = ['+test', '+test-android'];

TestApp _app(_Gateway gateway, {bool allowed = true}) => TestApp(
  extra: [
    pushGatewayProvider.overrideWithValue(gateway),
    libraryUrlProvider.overrideWithValue(null),
  ],
)..reminders.allowed = allowed;

List<String> _subscribed(_Gateway gateway) => [
  for (final call in gateway.calls)
    if (call.startsWith('+')) call,
];

void _resume(WidgetTester tester) {
  for (final state in [
    AppLifecycleState.inactive,
    AppLifecycleState.hidden,
    AppLifecycleState.inactive,
    AppLifecycleState.resumed,
  ]) {
    tester.binding.handleAppLifecycleStateChanged(state);
  }
}

void main() {
  setUpAll(loadAppFonts);

  test('the state is said as it is', () {
    NewsState state({
      bool on = true,
      bool muted = false,
      bool allowed = true,
      bool blocked = false,
      bool registered = true,
      String problem = '',
      bool? services,
    }) => newsState(
      on: on,
      muted: muted,
      allowed: allowed,
      channelBlocked: blocked,
      registered: registered,
      problem: problem,
      hasServices: services,
    );
    expect(state(), NewsState.working);
    expect(state(on: false), NewsState.off);
    expect(state(muted: true), NewsState.muted);
    expect(state(allowed: false), NewsState.noPermission);
    expect(state(blocked: true), NewsState.channelBlocked);
    expect(state(registered: false), NewsState.notRegistered);
    expect(state(registered: false, services: false), NewsState.noServices);
    // Subscribed before, but the last try failed.
    expect(state(problem: PushProblem.network), NewsState.notRegistered);
  });

  test('why it failed is a code that names nobody', () {
    expect(pushProblemOf(TimeoutException('x')), PushProblem.network);
    expect(
      pushProblemOf(StateError('SERVICE_NOT_AVAILABLE')),
      PushProblem.network,
    );
    expect(
      pushProblemOf(StateError('MISSING_INSTANCEID_SERVICE')),
      PushProblem.noServices,
    );
    expect(pushProblemOf(StateError('token abc123')), PushProblem.other);
    expect(pushRetryAfter(0), const Duration(seconds: 30));
    expect(pushRetryAfter(9), const Duration(minutes: 10));
  });

  test('a failure is kept and every topic can be asked for again', () async {
    final db = memoryDatabase();
    addTearDown(db.close);
    final gateway = _Gateway()..failure = StateError('SERVICE_NOT_AVAILABLE');
    Future<bool> sync({bool again = false}) =>
        syncPush(db, gateway, wanted: true, topics: ['all'], again: again);
    expect(await sync(), isFalse);
    expect(await db.readValue(pushErrorKey), PushProblem.network);
    gateway.failure = null;
    expect(await sync(), isTrue);
    expect(await db.readValue(pushErrorKey), '');
    gateway.calls.clear();
    await sync();
    expect(_subscribed(gateway), isEmpty);
    await sync(again: true);
    expect(_subscribed(gateway), ['+all']);
  });

  testWidgets('each start asks for the topics again', (tester) async {
    final gateway = _Gateway();
    final app = _app(gateway);
    await app.db.writeValue(pushStartedKey, '1');
    await app.db.writeValue(pushTopicsKey, '["test","test-android"]');
    await app.pump(tester);
    expect(_subscribed(gateway), _topics);
    // A new number ends the subscriptions.
    gateway.calls.clear();
    gateway.newNumber!();
    await tester.pumpAndSettle();
    expect(_subscribed(gateway), _topics);
  });

  testWidgets('a permission given later subscribes', (tester) async {
    final gateway = _Gateway();
    final app = _app(gateway, allowed: false);
    await app.pump(tester);
    expect(gateway.calls, isEmpty);
    // From the settings of the phone, and back.
    app.reminders.allowed = true;
    _resume(tester);
    await tester.pumpAndSettle();
    expect(_subscribed(gateway).toSet(), _topics.toSet());
  });

  testWidgets('without a network it is tried again while open', (tester) async {
    final gateway = _Gateway()..failure = StateError('SERVICE_NOT_AVAILABLE');
    await _app(gateway).pump(tester);
    expect(_subscribed(gateway), isEmpty);
    gateway.failure = null;
    await tester.pump(const Duration(seconds: 31));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(_subscribed(gateway), _topics);
  });

  testWidgets('a push while the app is open is shown once', (tester) async {
    final gateway = _Gateway();
    final app = _app(gateway);
    await app.pump(tester);
    PushedMessage message(String id, String title) =>
        PushedMessage(id: id, title: title, body: 'b');
    // Two messages of one day are both shown, each once.
    for (final (id, title) in [('a', 'one'), ('a', 'one'), ('b', 'two')]) {
      gateway.arrive!(message(id, title));
      await tester.pumpAndSettle();
    }
    // One the phone already notified of by itself.
    await addId(app.db, remoteNotifiedKey, 'c');
    gateway.arrive!(message('c', 'three'));
    await tester.pumpAndSettle();
    // Every test send is shown.
    gateway.arrive!(message('test', 'try'));
    await tester.pumpAndSettle();
    gateway.arrive!(message('test', 'try'));
    await tester.pumpAndSettle();
    expect(app.reminders.news, ['one', 'two', 'try', 'try']);
  });

  Future<void> openRow(WidgetTester tester) async {
    ProviderScope.containerOf(tester.element(find.byType(Navigator).first))
        .read(routerProvider)
        .push(AppRoutes.reminders)
        .ignore();
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byType(NewsStatusRow),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
  }

  testWidgets('the settings say that news work', (tester) async {
    await _app(_Gateway()).pump(tester);
    await openRow(tester);
    expect(find.text(_l10n.newsStatusWorking), findsOneWidget);
    expect(find.text(_l10n.newsStatusRetry), findsNothing);
  });

  testWidgets('the settings offer to try again', (tester) async {
    final gateway = _Gateway()..failure = StateError('SERVICE_NOT_AVAILABLE');
    final app = _app(gateway)
      ..platform.installed = const {'com.google.android.gms'};
    await app.pump(tester);
    await openRow(tester);
    expect(find.text(_l10n.newsStatusPending), findsOneWidget);
    gateway.failure = null;
    await tester.ensureVisible(find.text(_l10n.newsStatusRetry));
    await tester.tap(find.text(_l10n.newsStatusRetry));
    await tester.pumpAndSettle();
    expect(find.text(_l10n.newsStatusWorking), findsOneWidget);
  });

  testWidgets('the settings name a blocked channel', (tester) async {
    final app = _app(_Gateway())..reminders.newsBlocked = true;
    await app.pump(tester);
    await openRow(tester);
    await tester.ensureVisible(find.text(_l10n.newsStatusOpen));
    await tester.tap(find.text(_l10n.newsStatusOpen));
    await tester.pumpAndSettle();
    expect(app.reminders.settingsOpened, 1);
  });

  testWidgets('the settings ask for the permission', (tester) async {
    final app = _app(_Gateway(), allowed: false);
    await app.pump(tester);
    await openRow(tester);
    await tester.ensureVisible(find.text(_l10n.newsStatusAllow));
    await tester.tap(find.text(_l10n.newsStatusAllow));
    await tester.pumpAndSettle();
    expect(find.text(_l10n.newsStatusWorking), findsOneWidget);
  });
}
