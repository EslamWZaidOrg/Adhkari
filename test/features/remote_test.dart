import 'package:adhkari/app/router.dart';
import 'package:adhkari/core/app_info.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/push/push_providers.dart';
import 'package:adhkari/features/push/push_sync.dart';
import 'package:adhkari/features/qibla/qibla_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app.dart';
import '../support/library.dart';
import '../support/remote.dart';

const _link = 'https://store.example.org/app';

class _Gateway implements PushGateway {
  final calls = <String>[];

  @override
  Future<void> enable() async => calls.add('enable');
  @override
  Future<void> subscribe(String topic) async => calls.add('+$topic');
  @override
  Future<void> unsubscribe(String topic) async => calls.add('-$topic');
  @override
  Future<void> disable() async => calls.add('disable');
  @override
  void listen({
    required void Function(String action) onOpen,
    required void Function(PushedMessage message) onForeground,
    required void Function() onNewNumber,
  }) {}
}

void main() {
  setUpAll(loadAppFonts);

  Future<void> show(WidgetTester tester, Finder finder) async {
    await tester.scrollUntilVisible(
      finder,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
  }

  for (final language in AppLanguage.values) {
    final english = language == AppLanguage.english;
    testWidgets('a message card and its action, ${language.code}', (
      tester,
    ) async {
      useSmallScreen(tester, textScale: 2);
      final library = TestLibrary();
      library.transport.pages['/v1/app'] = appJson(
        messages: [
          messageJson(
            'a',
            title: 'ع' * 60,
            body: 'نص طويل ' * 30,
            titleEn: 'T' * 60,
            bodyEn: 'long words ' * 25,
            action: {'type': 'screen', 'value': 'qibla'},
          ),
        ],
      );
      final app = TestApp(
        settings: AppSettings(onboarded: true, language: language),
        extra: library.overrides,
      );
      await app.pump(tester);
      await show(tester, find.textContaining(english ? 'long words' : 'نص'));
      expect(tester.takeException(), isNull);
      final action = find.text(english ? 'Open' : 'افتح');
      await show(tester, action);
      await tester.tap(action);
      await tester.pumpAndSettle();
      expect(find.byType(QiblaScreen), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Used once: it does not come back, also after a restart.
      await app.kill(tester);
      await app.pump(tester);
      expect(find.textContaining(english ? 'long words' : 'نص'), findsNothing);
    });

    testWidgets('a newer version and a feature off, ${language.code}', (
      tester,
    ) async {
      useSmallScreen(tester, textScale: 2);
      final library = TestLibrary();
      library.transport.pages['/v1/app'] = appJson(
        latest: {'android': '99.0.0'},
        switches: {
          'library': {
            'on': false,
            'reason': {'ar': 'سبب ' * 20, 'en': 'a reason ' * 12},
          },
        },
      );
      final app = TestApp(
        settings: AppSettings(onboarded: true, language: language),
        link: _link,
        extra: library.overrides,
      );
      await app.pump(tester);
      final update = find.text(english ? 'Update' : 'حدّث');
      await show(tester, update);
      await tester.tap(update);
      await tester.pumpAndSettle();
      expect(app.platform.links, [_link]);

      ProviderScope.containerOf(tester.element(find.byType(Navigator).first))
          .read(routerProvider)
          .push(AppRoutes.onlineLibrary)
          .ignore();
      await tester.pumpAndSettle();
      expect(find.textContaining(english ? 'a reason' : 'سبب'), findsOneWidget);
      expect(find.byType(BackButton), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  for (final on in [true, false]) {
    testWidgets('instant news are not asked about: ${on ? 'on' : 'off'}', (
      tester,
    ) async {
      final gateway = _Gateway();
      final app = TestApp(
        settings: AppSettings(
          onboarded: true,
          instantNews: on,
          instantNewsAsked: !on,
        ),
        extra: [pushGatewayProvider.overrideWithValue(gateway)],
      )..reminders.allowed = true;
      await app.pump(tester);
      expect(gateway.calls.contains('enable'), on);
      expect(find.textContaining('أخبار التطبيق توصلك'), findsNothing);
    });
  }

  testWidgets('without the permission of the phone there is no push', (
    tester,
  ) async {
    final gateway = _Gateway();
    final app = TestApp(
      settings: const AppSettings(onboarded: true),
      extra: [pushGatewayProvider.overrideWithValue(gateway)],
    )..reminders.allowed = false;
    await app.pump(tester);
    expect(gateway.calls, isEmpty);
  });

  testWidgets('a number still owed is thrown away on resume', (tester) async {
    final gateway = _Gateway();
    final app = TestApp(
      settings: const AppSettings(
        onboarded: true,
        instantNews: false,
        instantNewsAsked: true,
      ),
      extra: [pushGatewayProvider.overrideWithValue(gateway)],
    )..reminders.allowed = true;
    await app.pump(tester);
    await app.db.writeValue(pushStartedKey, pushOwed);
    gateway.calls.clear();
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();
    expect(gateway.calls, ['disable']);
    expect(await app.db.readValue(pushStartedKey), '0');
  });

  test('the version of the app has three numbers', () {
    expect(appVersion, matches(RegExp(r'^\d+\.\d+\.\d+$')));
  });
}
