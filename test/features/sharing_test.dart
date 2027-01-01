import 'package:adhkari/app/router.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/core/wird_code.dart';
import 'package:adhkari/features/dhikr/counter_button.dart';
import 'package:adhkari/features/dhikr/dhikr_screen.dart';
import 'package:adhkari/features/my_wird/received_wird_screen.dart';
import 'package:adhkari/features/my_wird/sender.dart';
import 'package:adhkari/features/share/link_option.dart';
import 'package:adhkari/features/share/share_sheet.dart';
import 'package:adhkari/features/share/share_targets.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app.dart';

const _page = 'https://example.org/adhkari';
const _name = 'Mona';

final _once = devContent.adhkar.firstWhere((d) => d.isCounted && d.repeat == 1);
final _hadith = devContent.adhkar.firstWhere((d) => !d.isCounted);

AppLocalizations _l10n(AppLanguage language) =>
    lookupAppLocalizations(language.locale);

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _openSheet(WidgetTester tester, TestApp app, Dhikr dhikr) async {
  await app.pump(tester);
  showShareSheet(tester.element(find.byType(NavigationBar)), dhikr).ignore();
  await tester.pumpAndSettle();
}

String _code(Dhikr dhikr, {int times = 1, String name = _name}) =>
    encodeWirdCode([(id: dhikr.id, times: times)], name: name)!;

void main() {
  setUpAll(loadAppFonts);

  for (final language in AppLanguage.values) {
    final l10n = _l10n(language);
    final settings = AppSettings(onboarded: true, language: language);

    testWidgets('the link is offered under WhatsApp and sends a name that is '
        'remembered, ${language.name}', (tester) async {
      tester.view.physicalSize = const Size(412, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final app = TestApp(link: _page, settings: settings);
      await _openSheet(tester, app, _once);
      final main = find.descendant(
        of: find.byType(BottomSheet),
        matching: find.byType(FilledButton),
      );
      final option = find.byType(LinkOption);
      expect(main, findsOneWidget);
      expect(
        tester.getTopLeft(option).dy,
        greaterThan(tester.getBottomLeft(main).dy),
      );
      expect(
        tester.getBottomLeft(option).dy,
        lessThan(tester.getTopLeft(find.text(l10n.shareCopy)).dy),
      );
      await _tap(tester, option);
      await tester.enterText(find.byType(TextField), _name);
      await _tap(tester, find.text(l10n.familySend));
      expect(find.byType(LinkSendSheet), findsNothing);
      expect(
        app.platform.shared,
        composeDhikrLinkMessage(l10n, _once, page: _page, name: _name),
      );
      expect((await AppSettings.load(app.db)).share.senderName, _name);
      // The next time it is already there.
      await _tap(tester, option);
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        _name,
      );
    });

    testWidgets('one received dhikr opens itself, and the answer goes to '
        'WhatsApp once, ${language.name}', (tester) async {
      final app = TestApp(settings: settings);
      app.platform.incoming = _code(_once, times: 2);
      await app.pump(tester);
      expect(find.byType(DhikrScreen), findsOneWidget);
      expect(
        find.text(senderGreeting(l10n, name: _name, count: 1)),
        findsOneWidget,
      );
      expect(find.text(l10n.familySave), findsNothing);
      // The sender asked for two.
      expect(find.text(l10n.passReply), findsNothing);
      await _count(tester);
      expect(find.text(l10n.passReply), findsNothing);
      await _count(tester);
      expect(find.text(l10n.passReply), findsOneWidget);
      await _tap(tester, find.text(l10n.passReply));
      expect(app.platform.links.single, startsWith('whatsapp://send?text='));
      expect(
        Uri.parse(app.platform.links.single).queryParameters['text'],
        l10n.passReplyText,
      );
      expect(app.platform.shared, isNull);
      expect(find.text(l10n.passReply), findsNothing);
    });

    testWidgets('a received hadith, answered without WhatsApp, '
        '${language.name}', (tester) async {
      final app = TestApp(settings: settings);
      app.platform
        ..hasWhatsApp = false
        ..incoming = _code(_hadith, name: '');
      await app.pump(tester);
      expect(
        find.text(senderGreeting(l10n, name: '', count: 1, hadith: true)),
        findsOneWidget,
      );
      await _tap(tester, find.text(l10n.passReply));
      expect(app.platform.shared, l10n.passReplyText);
    });
  }

  testWidgets('a received wird is answered after it is read', (tester) async {
    tester.view.physicalSize = const Size(412, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final l10n = _l10n(AppLanguage.arabic);
    final two = devContent.of(WirdKind.morning).take(2).toList();
    final app = TestApp();
    app.platform.incoming = encodeWirdCode([
      for (final d in two) (id: d.id, times: 1),
    ])!;
    await app.pump(tester);
    expect(find.byType(ReceivedWirdScreen), findsOneWidget);
    await _tap(tester, find.text(l10n.familySave));
    await _tap(tester, find.text(l10n.start));
    expect(find.text(l10n.passReply), findsNothing);
    await _count(tester);
    // The reader waits a moment after a finished dhikr.
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    await _count(tester);
    await tester.pumpAndSettle();
    expect(find.text(l10n.passReply), findsOneWidget);
    // Offered once: reading it again asks nothing.
    await _tap(tester, find.text(l10n.readAgain));
    await _count(tester);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    await _count(tester);
    await tester.pumpAndSettle();
    expect(find.text(l10n.passReply), findsNothing);
  });

  testWidgets('a wird of the user alone offers no answer', (tester) async {
    final l10n = _l10n(AppLanguage.arabic);
    final app = TestApp();
    await app.db.addToMyWird([(_once.id, 1)]);
    await app.pump(tester);
    ProviderScope.containerOf(tester.element(find.byType(NavigationBar)))
        .read(routerProvider)
        .push(AppRoutes.myWirdReading())
        .ignore();
    await tester.pumpAndSettle();
    await _count(tester);
    await tester.pumpAndSettle();
    expect(find.text(l10n.passReply), findsNothing);
  });

  testWidgets('every way to send is still on the screen with the link', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(412, 870);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final app = TestApp(link: _page);
    app.platform.installed = {
      for (final target in ShareTarget.values) target.packages.first,
    };
    await _openSheet(tester, app, devContent.inChapter(Chapter.distress).first);
    final l10n = _l10n(AppLanguage.arabic);
    for (final label in [
      l10n.shareWhatsApp,
      l10n.passLinkTitle,
      l10n.shareSave,
      l10n.shareCopy,
      l10n.shareTextOnly,
    ]) {
      expect(
        tester.getRect(find.text(label)).bottom,
        lessThan(870),
        reason: label,
      );
    }
  });

  testWidgets('the new screens: labels, touch targets and contrast', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(600, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final semantics = tester.ensureSemantics();
    for (final s in const [
      AppSettings(onboarded: true, themeMode: ThemeMode.light),
      AppSettings(onboarded: true, themeMode: ThemeMode.dark),
      AppSettings(onboarded: true, language: AppLanguage.english),
    ]) {
      // The rest of the screen of a dhikr is measured in accessibility_test.
      Future<void> check([List<Finder>? added]) async {
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        if (added == null) {
          await expectLater(tester, meetsGuideline(textContrastGuideline));
          return;
        }
        for (final finder in added) {
          expect(finder, findsOneWidget);
          await expectLater(
            tester,
            meetsGuideline(CustomMinimumContrastGuideline(finder: finder)),
          );
        }
      }

      final app = TestApp(link: _page, settings: s);
      // Without a virtue, whose pale text the screen of any dhikr has.
      app.platform.incoming = _code(
        devContent.adhkar.firstWhere(
          (d) => d.isCounted && d.repeat == 1 && d.shownVirtue == null,
        ),
      );
      await app.pump(tester);
      await _count(tester);
      final l10n = _l10n(s.language);
      await check([
        find.text(l10n.passDhikrFrom(_name)),
        find.text(l10n.passReply),
      ]);
      await app.kill(tester);

      final sender = TestApp(link: _page, settings: s);
      await _openSheet(tester, sender, _once);
      await _tap(tester, find.byType(LinkOption));
      await check();
      await sender.kill(tester);
    }
    semantics.dispose();
  });

  for (final language in AppLanguage.values) {
    testWidgets('fits a small phone at 200% text, ${language.name}', (
      tester,
    ) async {
      useSmallScreen(tester, textScale: 2);
      final l10n = _l10n(language);
      final app = TestApp(
        link: _page,
        settings: AppSettings(
          onboarded: true,
          seniorMode: true,
          language: language,
        ),
      );
      await _openSheet(tester, app, _once);
      await _tap(tester, find.byType(LinkOption));
      expect(tester.takeException(), isNull);
      await _tap(tester, find.text(l10n.familySend));
      expect(tester.takeException(), isNull);
      Navigator.of(tester.element(find.byType(BottomSheet))).pop();
      await tester.pumpAndSettle();

      for (final dhikr in [_once, _hadith]) {
        app.platform.incoming = _code(dhikr, name: 'M' * 30);
        app.platform.onIncoming!();
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        if (dhikr.isCounted) await _count(tester);
        expect(find.text(l10n.passReply), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    });
  }
}

/// One tap on the counter of a reading screen.
Future<void> _count(WidgetTester tester) async {
  await tester.tap(find.byType(CounterButton));
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pumpAndSettle();
}
