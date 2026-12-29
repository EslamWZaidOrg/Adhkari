import 'dart:typed_data';

import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/widgets/app_icon_badge.dart';
import 'package:adhkari/core/app_link.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/dhikr/dhikr_actions.dart';
import 'package:adhkari/features/session/session_state.dart';
import 'package:adhkari/features/share/app_share_sheet.dart';
import 'package:adhkari/features/share/invite_card.dart';
import 'package:adhkari/features/share/qr_plate.dart';
import 'package:adhkari/features/share/send_offer.dart';
import 'package:adhkari/features/share/share_card.dart';
import 'package:adhkari/features/share/share_sheet.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app.dart';

const _link = 'https://example.org/adhkari';
final _ar = lookupAppLocalizations(const Locale('ar'));
final _en = lookupAppLocalizations(const Locale('en'));
final _morning = devContent.of(WirdKind.morning);
final _offer = find.byKey(const ValueKey('sendOfferPicture'));
final _invite = find.byKey(const ValueKey('invitePreviewCard'));

void _phone(WidgetTester tester) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(412, 870);
  addTearDown(tester.view.reset);
}

/// Tall enough for the whole home screen: the card of the shares is under the
/// picture.
void _tall(WidgetTester tester) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(412, 3000);
  addTearDown(tester.view.reset);
}

Future<void> _go(WidgetTester tester, String route) async {
  ProviderScope.containerOf(tester.element(find.byType(Scaffold).last))
      .read(routerProvider)
      .push(route)
      .ignore();
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// The pictures are encoded by the engine, outside the clock of the test.
Future<void> _send(WidgetTester tester, TestApp app, String label) async {
  final count = app.platform.images.length;
  await tester.ensureVisible(find.text(label));
  await tester.pumpAndSettle();
  await tester.tap(find.text(label));
  for (var i = 0; i < 500 && app.platform.images.length == count; i++) {
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
  }
  await tester.pumpAndSettle();
  expect(app.platform.images, hasLength(count + 1));
}

/// Width of a PNG, from its header.
int _width(Uint8List png) => ByteData.sublistView(png).getUint32(16);

/// A morning wird in which everything was said.
Future<TestApp> _finished(
  WidgetTester tester, {
  AppSettings settings = const AppSettings(onboarded: true),
  String? link,
  bool skipped = false,
}) async {
  final app = TestApp(settings: settings, link: link);
  final day = app.settings.dayKeyAt(app.now);
  for (final d in _morning) {
    await app.db.saveStep(
      day: day,
      kind: WirdKind.morning,
      dhikrId: d.id,
      count: skipped ? 0 : d.repeat,
      skipped: skipped,
      currentId: d.id,
    );
  }
  await app.pump(tester);
  await _go(tester, AppRoutes.session(WirdKind.morning));
  return app;
}

Future<SendOffer> _stored(TestApp app) async =>
    (await AppSettings.load(app.db)).sendOffer;

void main() {
  setUpAll(loadAppFonts);

  group('the QR code', () {
    test('is small and sharp, for short and long links', () {
      // Version 3 with the lowest correction, four free modules on every
      // side and four pixels to a module.
      expect(QrPlate(appPageUrl, border: Colors.black).side, (29 + 8) * 4);
      for (final link in [_link, '$_link/${'a' * 120}']) {
        final plate = QrPlate(link, border: Colors.black);
        expect(plate.module, 4);
        final modules = plate.side ~/ plate.module - 8;
        expect(plate.side, (modules + 8) * plate.module);
      }
    });

    testWidgets('stands left of the name, the icon as large to its right', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 4000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      for (final format in ShareFormat.values) {
        for (final look in ShareLook.values) {
          await tester.pumpWidget(
            MediaQuery(
              data: const MediaQueryData(),
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: Align(
                  alignment: Alignment.topLeft,
                  child: ShareCard(
                    shareCardData(
                      _morning.first,
                      const AppSettings(),
                      link: appPageUrl,
                    ),
                    look: look,
                    format: format,
                  ),
                ),
              ),
            ),
          );
          final code = tester.getRect(find.byType(QrPlate));
          final icon = tester.getRect(find.byType(AppIconBadge));
          final name = tester.getRect(
            find.text(_ar.shareAppName, findRichText: true),
          );
          expect(code.size, const Size.square(148));
          expect(icon.size, code.size);
          expect(code.right, lessThan(name.left));
          expect(icon.left, greaterThan(name.right));
        }
      }
    });

    testWidgets('is on the picture only with a link, and can be hidden', (
      tester,
    ) async {
      _phone(tester);
      final app = TestApp(link: _link);
      await app.pump(tester);
      final dhikr = _morning.first;
      showShareSheet(
        tester.element(find.byType(NavigationBar)),
        dhikr,
      ).ignore();
      await tester.pumpAndSettle();
      final preview = find.byKey(const ValueKey('sharePreviewCard'));
      final code = find.descendant(
        of: preview,
        matching: find.byKey(const ValueKey('shareQr')),
      );
      expect(code, findsOneWidget);
      await _tap(tester, find.text(_ar.shareOptions));
      await _tap(tester, find.text(_ar.shareShowQr));
      expect(code, findsNothing);
      // The name stays, and so does the link in the text.
      expect(tester.widget<ShareCard>(preview).data.appName, _ar.shareAppName);
      await _tap(tester, find.text(_ar.shareTextOnly));
      final lines = app.platform.shared!.split('\n');
      expect(lines.sublist(lines.length - 2), [_ar.shareAppName, _link]);
      expect((await AppSettings.load(app.db)).share.qr, isFalse);
    });

    testWidgets('and the link are nowhere without a link', (tester) async {
      _phone(tester);
      final app = TestApp();
      await app.pump(tester);
      showShareSheet(
        tester.element(find.byType(NavigationBar)),
        _morning.first,
      ).ignore();
      await tester.pumpAndSettle();
      expect(find.byType(QrPlate), findsNothing);
      await _tap(tester, find.text(_ar.shareOptions));
      expect(find.text(_ar.shareShowQr), findsNothing);
      await _tap(tester, find.text(_ar.shareTextOnly));
      expect(app.platform.shared!.split('\n').last, _ar.shareAppName);
    });

    test('the copied text ends with the link', () {
      final text = shareTextFor(
        _morning.first,
        _ar,
        const AppSettings(),
        link: _link,
      );
      final lines = text.split('\n');
      expect(lines.sublist(lines.length - 2), [_ar.shareAppName, _link]);
    });

    testWidgets('leaves every record room in a Status', (tester) async {
      for (final d in devContent.adhkar) {
        final data = shareCardData(d, const AppSettings(), link: _link);
        for (final look in ShareLook.values) {
          expect(
            planShare(data, ShareFormat.story, large: look.large),
            isNotNull,
            reason: d.id,
          );
        }
      }
    });

    testWidgets('is drawn on every page of a series', (tester) async {
      tester.view.physicalSize = const Size(1080, 4000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final long = devContent.adhkar.reduce(
        (a, b) => b.text.length > a.text.length ? b : a,
      );
      final frames = planShare(
        shareCardData(long, const AppSettings(), link: _link),
        ShareFormat.story,
      )!;
      for (final (i, frame) in frames.indexed) {
        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(),
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Align(
                alignment: Alignment.topLeft,
                child: ShareCard.of(
                  frame.numbered(pageLabelOf(i + 1, 3)),
                  look: ShareLook.ivory,
                ),
              ),
            ),
          ),
        );
        expect(tester.takeException(), isNull);
        final code = tester.getRect(find.byType(QrPlate));
        expect(code.bottom, lessThanOrEqualTo(storyHeight - storySafeBottom));
      }
    });
  });

  group('the invitation', () {
    testWidgets('opens from the home screen, the settings and about', (
      tester,
    ) async {
      _tall(tester);
      // The row is on the home screen when the daily suggestion is not.
      final app = TestApp(
        settings: const AppSettings(
          onboarded: true,
          appOffer: AppOffer(enabled: false),
        ),
      );
      await app.pump(tester);
      for (final route in [null, AppRoutes.settings, AppRoutes.settingsAbout]) {
        if (route != null) await _go(tester, route);
        final row = find.byType(ShareAppRow);
        await tester.scrollUntilVisible(
          row,
          200,
          scrollable: find.byType(Scrollable).hitTestable().first,
        );
        await _tap(tester, row);
        expect(_invite, findsOneWidget, reason: '$route');
        await tester.tapAt(const Offset(10, 10));
        await tester.pumpAndSettle();
        expect(_invite, findsNothing);
      }
    });

    for (final link in [null, _link]) {
      testWidgets('sends the picture and the text, link: $link', (
        tester,
      ) async {
        _phone(tester);
        final app = TestApp(link: link);
        await app.pump(tester);
        showAppShareSheet(tester.element(find.byType(NavigationBar))).ignore();
        await tester.pumpAndSettle();
        expect(tester.widget<InviteCard>(_invite).link, link);
        expect(
          find.descendant(of: _invite, matching: find.byType(QrPlate)),
          link == null ? findsNothing : findsOneWidget,
        );
        expect(
          find.descendant(of: _invite, matching: find.text(_ar.inviteScan)),
          link == null ? findsNothing : findsOneWidget,
        );
        await _send(tester, app, _ar.shareWhatsApp);
        final sent = app.platform.images.last;
        expect(sent.package, whatsAppPackage);
        expect(_width(sent.pngs.single), 1080);
        if (link == null) {
          expect(sent.text, _ar.inviteTextPlain);
          expect(sent.text, isNot(contains('http')));
          expect(sent.text, isNot(contains('نزّل')));
        } else {
          expect(sent.text!.split('\n').last, link);
        }
        await _tap(tester, find.text(_ar.sharePost));
        await _send(tester, app, _ar.shareOtherApps);
        expect(tester.takeException(), isNull);
      });
    }

    for (final language in AppLanguage.values) {
      testWidgets('fits a small phone at 200% in ${language.name}', (
        tester,
      ) async {
        useSmallScreen(tester, textScale: 2);
        final app = TestApp(
          link: _link,
          settings: AppSettings(onboarded: true, language: language),
        );
        await app.pump(tester);
        showAppShareSheet(tester.element(find.byType(NavigationBar))).ignore();
        await tester.pumpAndSettle();
        final l10n = language == AppLanguage.english ? _en : _ar;
        await tester.ensureVisible(find.text(l10n.shareTextOnly));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        // Tall enough to show the whole sheet, so that no button is cut.
        tester.view.physicalSize = const Size(320, 2000);
        await tester.pumpAndSettle();
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      });
    }
  });

  group('the daily suggestion of the app', () {
    final card = find.byType(DailyAppOffer);
    Future<AppOffer> stored(TestApp app) async =>
        (await AppSettings.load(app.db)).appOffer;

    test('comes back every day until it is turned off', () {
      const offer = AppOffer();
      expect(offer.showsOn('2026-03-10'), isTrue);
      final done = offer.doneOn('2026-03-10');
      expect(done.showsOn('2026-03-10'), isFalse);
      expect(done.showsOn('2026-03-11'), isTrue);
      expect(const AppOffer(enabled: false).showsOn('2026-03-10'), isFalse);
      expect(AppOffer.fromJson(done.toJson()).doneDay, '2026-03-10');
      expect(AppOffer.fromJson(const {'doneDay': 3}).toJson(), offer.toJson());
      final old = const AppSettings().toJson()..remove('appOffer');
      expect(AppSettings.fromJson(old).appOffer.enabled, isTrue);
    });

    testWidgets('is waved away until tomorrow', (tester) async {
      _tall(tester);
      final app = TestApp();
      await app.pump(tester);
      expect(card, findsOneWidget);
      // Not twice on one screen.
      expect(find.byType(ShareAppRow), findsNothing);
      await _tap(tester, find.byTooltip(_ar.inviteNotToday));
      expect(card, findsNothing);
      expect((await stored(app)).doneDay, app.settings.dayKeyAt(app.now));
      expect((await stored(app)).enabled, isTrue);
    });

    testWidgets('goes only after the app was really sent', (tester) async {
      _tall(tester);
      final app = TestApp();
      await app.pump(tester);
      await _tap(tester, find.text(_ar.inviteDailyAction));
      expect(_invite, findsOneWidget);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(card, findsOneWidget);
      await _tap(tester, find.text(_ar.inviteDailyAction));
      await _tap(tester, find.text(_ar.shareTextOnly));
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(card, findsNothing);
    });

    testWidgets('is not shown in senior mode, when off or on a used day', (
      tester,
    ) async {
      _phone(tester);
      for (final settings in [
        const AppSettings(onboarded: true, seniorMode: true),
        const AppSettings(onboarded: true, appOffer: AppOffer(enabled: false)),
        AppSettings(
          onboarded: true,
          appOffer: AppOffer(
            doneDay: const AppSettings().dayKeyAt(DateTime(2026, 3, 10, 8)),
          ),
        ),
      ]) {
        await TestApp(settings: settings).pump(tester);
        expect(card, findsNothing);
        await tester.pumpWidget(const SizedBox());
      }
    });
  });

  group('the file of the app', () {
    Future<TestApp> open(WidgetTester tester, {bool? result = true}) async {
      _phone(tester);
      final app = TestApp()..platform.appFileResult = result;
      await app.pump(tester);
      showAppShareSheet(tester.element(find.byType(NavigationBar))).ignore();
      await tester.pumpAndSettle();
      return app;
    }

    testWidgets('is handed over', (tester) async {
      final app = await open(tester);
      await _tap(tester, find.text(_ar.inviteFile));
      expect(app.platform.appFiles, 1);
      expect(find.text(_ar.inviteFileFailed), findsNothing);
    });

    testWidgets('says so when it fails', (tester) async {
      await open(tester, result: false);
      await _tap(tester, find.text(_ar.inviteFile));
      expect(find.text(_ar.inviteFileFailed), findsOneWidget);
    });

    testWidgets('is not offered from a store version', (tester) async {
      await open(tester, result: null);
      expect(find.text(_ar.inviteFile), findsNothing);
    });
  });

  group('after a finished wird', () {
    test('picks a short dhikr that was read, another on another day', () {
      final items = [for (final d in _morning) SessionItem(d, count: 1)];
      final first = dhikrToSend(items, DateTime(2026, 3, 10))!;
      expect(first.text.length, lessThanOrEqualTo(160));
      expect(dhikrToSend(items, DateTime(2026, 3, 10, 23)), first);
      expect(dhikrToSend(items, DateTime(2026, 3, 11)), isNot(first));
      expect(
        dhikrToSend([SessionItem(_morning.first)], DateTime(2026)),
        isNull,
      );
    });

    testWidgets('suggests once a day, under the finish button', (tester) async {
      _phone(tester);
      final app = await _finished(tester);
      expect(_offer, findsOneWidget);
      expect(find.text(_ar.inviteSendDhikr), findsOneWidget);
      expect(
        tester.getTopLeft(_offer).dy,
        greaterThan(tester.getBottomLeft(find.byType(FilledButton)).dy),
      );
      expect((await _stored(app)).shownDay, app.settings.dayKeyAt(app.now));
      // Leaving and coming back the same day.
      await _tap(tester, find.text(_ar.backHome));
      await _go(tester, AppRoutes.session(WirdKind.morning));
      expect(_offer, findsNothing);
    });

    testWidgets('one tap waves it away, and it is counted', (tester) async {
      _phone(tester);
      final app = await _finished(tester);
      await _tap(tester, find.byTooltip(_ar.inviteNotNow));
      expect(_offer, findsNothing);
      expect((await _stored(app)).dismissals, 1);
      expect(find.text(_ar.backHome), findsOneWidget);
    });

    testWidgets('opens the share sheet, which starts the count again', (
      tester,
    ) async {
      _phone(tester);
      final app = await _finished(
        tester,
        settings: const AppSettings(
          onboarded: true,
          sendOffer: SendOffer(dismissals: 2),
        ),
      );
      await _tap(tester, find.text(_ar.inviteSendDhikr));
      expect(find.byType(ShareSheet), findsOneWidget);
      expect((await _stored(app)).dismissals, 0);
    });

    testWidgets('sharing by oneself brings it back', (tester) async {
      _phone(tester);
      final app = TestApp(
        settings: const AppSettings(
          onboarded: true,
          sendOffer: SendOffer(dismissals: 3),
        ),
      );
      await app.pump(tester);
      showShareSheet(
        tester.element(find.byType(NavigationBar)),
        _morning.first,
      ).ignore();
      await tester.pumpAndSettle();
      await _tap(tester, find.text(_ar.shareTextOnly));
      expect((await _stored(app)).dismissals, 0);
    });

    for (final (name, settings, skipped) in [
      (
        'in senior mode',
        const AppSettings(onboarded: true, seniorMode: true),
        false,
      ),
      (
        'turned off',
        const AppSettings(
          onboarded: true,
          sendOffer: SendOffer(enabled: false),
        ),
        false,
      ),
      (
        'after three dismissals',
        const AppSettings(onboarded: true, sendOffer: SendOffer(dismissals: 3)),
        false,
      ),
      ('when all was skipped', const AppSettings(onboarded: true), true),
    ]) {
      testWidgets('stays away $name', (tester) async {
        _phone(tester);
        await _finished(tester, settings: settings, skipped: skipped);
        expect(_offer, findsNothing);
        expect(find.text(_ar.inviteSendDhikr), findsNothing);
      });
    }

    testWidgets('also follows the wird of the user', (tester) async {
      _phone(tester);
      final app = TestApp();
      final Dhikr d = _morning.first;
      await app.db.addToMyWird([(d.id, 1)]);
      await app.db.saveMyWirdStep(
        day: app.settings.dayKeyAt(app.now),
        dhikrId: d.id,
        count: 1,
        skipped: false,
        currentId: d.id,
      );
      await app.pump(tester);
      await _go(tester, AppRoutes.myWirdReading());
      expect(_offer, findsOneWidget);
    });

    testWidgets('can be turned off in the settings', (tester) async {
      _phone(tester);
      final app = TestApp();
      await app.pump(tester);
      await _go(tester, AppRoutes.settingsCounting);
      await _tap(tester, find.text(_ar.inviteOfferSetting));
      expect((await _stored(app)).enabled, isFalse);
    });

    testWidgets('fits a small phone at 200%', (tester) async {
      useSmallScreen(tester, textScale: 2);
      await _finished(tester, link: _link);
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.text(_ar.inviteSendDhikr));
      await tester.pumpAndSettle();
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
    });
  });
}
