import 'dart:convert';
import 'dart:io';

import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/router.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/my_wird.dart';
import 'package:adhkari/core/platform.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/dhikr/share_text.dart';
import 'package:adhkari/features/share/picture_sender.dart';
import 'package:adhkari/features/share/share_card.dart';
import 'package:adhkari/features/share/share_sheet.dart';
import 'package:adhkari/features/share/share_targets.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app.dart';

final _dhikr = devContent.inChapter(Chapter.distress).first;
final _counted = devContent.adhkar.where((d) => d.isCounted).toList();

Future<void> _open(WidgetTester tester, TestApp app, [Dhikr? dhikr]) async {
  await app.pump(tester);
  showShareSheet(
    tester.element(find.byType(NavigationBar)),
    dhikr ?? _dhikr,
  ).ignore();
  await tester.pumpAndSettle();
}

Future<void> _openWird(
  WidgetTester tester,
  TestApp app,
  List<Dhikr> adhkar,
) async {
  await app.db.addToMyWird([for (final d in adhkar) (d.id, 7)]);
  await app.pump(tester);
  showWirdShareSheet(
    tester.element(find.byType(NavigationBar)),
    resolveMyWird(app.content, await app.db.myWird()),
  ).ignore();
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, String label) async {
  final finder = find.text(label);
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// The pictures are encoded by the engine, outside the clock of the test.
Future<void> _until(WidgetTester tester, bool Function() done) async {
  for (var i = 0; i < 500 && !done(); i++) {
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
  }
  await tester.pumpAndSettle();
  expect(done(), isTrue);
}

Future<void> _send(WidgetTester tester, TestApp app, String label) async {
  final count = app.platform.images.length;
  await tester.ensureVisible(find.text(label));
  await tester.pumpAndSettle();
  await tester.tap(find.text(label));
  await _until(tester, () => app.platform.images.length > count);
}

/// Copying goes to a channel of the engine.
List<String> _clipboard(WidgetTester tester) {
  final copied = <String>[];
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (call) async {
      if (call.method == 'Clipboard.setData') {
        copied.add((call.arguments as Map)['text'] as String);
      }
      return null;
    },
  );
  addTearDown(
    () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      null,
    ),
  );
  return copied;
}

/// A picture of one dot: tests ship no logo either. A new list each time.
Uint8List _png() => base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQ'
  'DwAEhQGAhWpVIgAAAABJRU5ErkJggg==',
);

void _phone(WidgetTester tester) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(412, 870);
  addTearDown(tester.view.reset);
}

void main() {
  setUpAll(loadAppFonts);

  testWidgets('every way to send is on the screen without scrolling', (
    tester,
  ) async {
    _phone(tester);
    final app = TestApp();
    app.platform.installed = {
      for (final target in ShareTarget.values) target.packages.first,
    };
    await _open(tester, app);
    for (final label in [
      'واتساب',
      for (final target in ShareTarget.values) target.label,
      'حفظ',
      'نسخ النص',
      'تطبيقات تانية',
      'نص بس',
    ]) {
      expect(tester.getRect(find.text(label)).bottom, lessThan(870));
    }
  });

  testWidgets('only installed apps are named, and get the picture', (
    tester,
  ) async {
    _phone(tester);
    final app = TestApp();
    // The second edition of Telegram, and Instagram.
    app.platform.installed = {
      'org.telegram.messenger.web',
      'com.instagram.android',
    };
    await _open(tester, app);
    expect(find.text('Facebook'), findsNothing);
    expect(find.text('Messenger'), findsNothing);
    await _send(tester, app, 'Telegram');
    expect(app.platform.images.last.package, 'org.telegram.messenger.web');
    await _send(tester, app, 'Instagram');
    expect(app.platform.images.last.package, 'com.instagram.android');
  });

  test('the manifest may see every app that is looked for', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml')
        .readAsStringSync();
    for (final package in [
      ...whatsAppPackages,
      for (final target in ShareTarget.values) ...target.packages,
    ]) {
      expect(manifest, contains('<package android:name="$package"/>'));
    }
  });

  /// The pictures of icons in the sheet, by the bytes they show.
  List<Uint8List> shownIcons(WidgetTester tester) => [
    for (final image in tester.widgetList<Image>(
      find.descendant(
        of: find.byType(ShareSheet),
        matching: find.byType(Image),
      ),
    ))
      (image.image as MemoryImage).bytes,
  ];

  testWidgets('each app shows the icon that Android has for it', (
    tester,
  ) async {
    _phone(tester);
    final app = TestApp();
    // Only the business edition of WhatsApp, and Telegram.
    app.platform.installed = {'com.whatsapp.w4b', 'org.telegram.messenger'};
    final whatsApp = _png();
    final telegram = _png();
    app.platform.icons = {
      'com.whatsapp.w4b': whatsApp,
      'org.telegram.messenger': telegram,
    };
    await _open(tester, app);
    expect(shownIcons(tester), [whatsApp, telegram]);
    final inButton = find.descendant(
      of: find.byType(FilledButton),
      matching: find.byType(Image),
    );
    expect(inButton, findsOneWidget);
    expect(find.byIcon(AppIcons.telegram), findsNothing);

    // Asked for once, also when the sheet is opened again.
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    showShareSheet(tester.element(find.byType(NavigationBar)), _dhikr).ignore();
    await tester.pumpAndSettle();
    expect(app.platform.iconRequests, [
      'com.whatsapp.w4b',
      'org.telegram.messenger',
    ]);
    // Still sent the usual way: MainActivity also tries the business edition.
    await _send(tester, app, 'واتساب');
    expect(app.platform.images.last.package, whatsAppPackage);
  });

  testWidgets('without an icon the neutral one stands in', (tester) async {
    _phone(tester);
    final app = TestApp();
    app.platform.installed = {whatsAppPackage, 'org.telegram.messenger'};
    await _open(tester, app);
    expect(shownIcons(tester), isEmpty);
    expect(find.byIcon(AppIcons.telegram), findsOneWidget);
    // The home screen behind has the same icon on its own button.
    expect(
      find.descendant(
        of: find.byType(BottomSheet),
        matching: find.byIcon(AppIcons.send),
      ),
      findsOneWidget,
    );
    // Nothing is asked about apps that are not on the phone.
    expect(app.platform.iconRequests, [
      whatsAppPackage,
      'org.telegram.messenger',
    ]);
  });

  testWidgets('the words go with the picture, until switched off', (
    tester,
  ) async {
    _phone(tester);
    final copied = _clipboard(tester);
    final app = TestApp();
    await _open(tester, app);
    await _send(tester, app, 'تطبيقات تانية');
    expect(
      app.platform.images.last.text,
      '${_dhikr.occasion}\n'
      '${composeShareText(_dhikr, appName: 'تطبيق أذكاري', source: _dhikr.source)}',
    );
    // Another app may drop them, so they wait in the clipboard too.
    expect(copied.last, app.platform.images.last.text);
    expect(find.textContaining('نسخنا الكلام'), findsOneWidget);

    await _tap(tester, 'اللي يظهر');
    await _tap(tester, 'ابعت النص مع الصورة');
    await _send(tester, app, 'تطبيقات تانية');
    expect(app.platform.images.last.text, isNull);
    expect((await AppSettings.load(app.db)).share.withText, isFalse);
  });

  testWidgets('a switch takes a line off the picture', (tester) async {
    _phone(tester);
    final app = TestApp();
    final d = _counted.firstWhere((d) => d.repeat > 1 && d.occasion != null);
    await _open(tester, app, d);
    ShareCard card() => tester.widget<ShareCard>(
      find.byKey(const ValueKey('sharePreviewCard')),
    );
    expect(card().data.repeatLabel, isNotNull);
    await _tap(tester, 'اللي يظهر');
    await _tap(tester, 'عدد المرات');
    expect(card().data.repeatLabel, isNull);
    await _tap(tester, 'المناسبة');
    expect(card().data.occasion, isNull);
    final stored = (await AppSettings.load(app.db)).share;
    expect((stored.times, stored.occasion), (false, false));
  });

  testWidgets('what is switched off leaves the picture and the text', (
    tester,
  ) async {
    _phone(tester);
    final copied = _clipboard(tester);
    final app = TestApp();
    final d = _counted.firstWhere(
      (d) =>
          d.shownVirtue != null &&
          d.grade != null &&
          d.occasion != null &&
          d.quranRefs.isEmpty &&
          citesHadeethEnc(d),
    );
    await _open(tester, app, d);
    ShareCardData data() => tester
        .widget<ShareCard>(find.byKey(const ValueKey('sharePreviewCard')))
        .data;
    await _tap(tester, 'اللي يظهر');
    if (data().virtue == null) await _tap(tester, 'الفضل');
    expect(data().virtue, d.shownVirtue);
    await _tap(tester, 'نسخ النص');
    expect(copied.last, contains('فضله: ${d.shownVirtue}'));
    expect(copied.last, contains(data().attribution));

    await _tap(tester, 'درجة الحديث');
    expect(
      data().attribution,
      attributionOf(d, source: d.source, grade: false),
    );
    for (final label in [
      'الفضل',
      'الراوي',
      'المناسبة',
      if (d.repeat > 1) 'عدد المرات',
    ]) {
      await _tap(tester, label);
    }
    expect(data().virtue, isNull);
    expect(data().attribution, isEmpty);
    // Whoever gets it always learns which app it comes from.
    expect(data().appName, 'تطبيق أذكاري');
    await _tap(tester, 'نسخ النص');
    expect(copied.last, [?d.textBefore, d.text, '', 'تطبيق أذكاري'].join('\n'));
    final stored = (await AppSettings.load(app.db)).share;
    expect((stored.virtue, stored.source, stored.grade), (false, false, false));
  });

  test('sage is the second look, and every look has its own name', () {
    expect(ShareLook.values.take(2), [ShareLook.ivory, ShareLook.sage]);
    for (final locale in const [Locale('ar'), Locale('en')]) {
      final l10n = lookupAppLocalizations(locale);
      final names = {for (final l in ShareLook.values) shareLookName(l10n, l)};
      expect(names, hasLength(ShareLook.values.length));
    }
  });

  testWidgets('swiping changes the look and remembers it', (tester) async {
    _phone(tester);
    final app = TestApp(
      settings: const AppSettings(onboarded: true, themeMode: ThemeMode.dark),
    );
    await _open(tester, app);
    // The first look is ivory in a dark app too.
    expect(find.text('عاجي'), findsOneWidget);
    // Arabic turns to the right.
    await tester.drag(find.byType(PageView), const Offset(300, 0));
    await tester.pumpAndSettle();
    expect(find.text('فستقي'), findsOneWidget);
    expect((await AppSettings.load(app.db)).share.look, 'sage');
  });

  testWidgets('saves the picture, and says so', (tester) async {
    _phone(tester);
    final app = TestApp();
    await _open(tester, app);
    await tester.tap(find.text('حفظ'));
    await _until(tester, () => find.text('اتحفظت').evaluate().isNotEmpty);
    expect(app.platform.saved.single, matches(RegExp(r'^adhkari-\d+-1\.png$')));

    app.platform.saveResult = ImageSave.failed;
    await tester.tap(find.text('حفظ'));
    await _until(
      tester,
      () => find.text('مقدرناش نحفظ الصورة.').evaluate().isNotEmpty,
    );

    app.platform.saveResult = ImageSave.cancelled;
    await tester.tap(find.text('حفظ'));
    await _until(tester, () => app.platform.saved.length == 3);
    expect(find.text('اتحفظت'), findsNothing);
  });

  testWidgets('copies the text', (tester) async {
    _phone(tester);
    final copied = _clipboard(tester);
    await _open(tester, TestApp());
    await _tap(tester, 'نسخ النص');
    expect(
      copied.single,
      '${_dhikr.occasion}\n'
      '${composeShareText(_dhikr, appName: 'تطبيق أذكاري', source: _dhikr.source)}',
    );
    expect(find.text('اتنسخ'), findsOneWidget);
  });

  group('my wird', () {
    testWidgets('is shared from its screen', (tester) async {
      _phone(tester);
      final app = TestApp();
      await app.db.addToMyWird([(_counted.first.id, 3)]);
      await app.pump(tester);
      ProviderScope.containerOf(tester.element(find.byType(NavigationBar)))
          .read(routerProvider)
          .push(AppRoutes.myWird)
          .ignore();
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('شارك وردي'));
      await tester.pumpAndSettle();
      // The other way sends it ready to open, see family_wird_test.dart.
      await tester.tap(find.text('ابعته صور أو نص'));
      await tester.pumpAndSettle();
      expect(find.byType(WirdShareSheet), findsOneWidget);
    });

    testWidgets('one picture for each dhikr, with the user’s times', (
      tester,
    ) async {
      _phone(tester);
      final app = TestApp();
      final adhkar = _counted.take(3).toList();
      await _openWird(tester, app, adhkar);
      expect(find.bySemanticsLabel(RegExp('^صورة ')), findsNWidgets(3));
      await tester.tap(find.text('واتساب'));
      await tester.pump();
      // Progress is said in words while the pictures are drawn.
      expect(find.textContaining('من ٣…'), findsOneWidget);
      await _until(tester, () => app.platform.images.isNotEmpty);
      expect(app.platform.images.single.pngs, hasLength(3));
      final card = tester.widget<ShareCard>(
        find.byKey(const ValueKey('sharePreviewCard')),
      );
      expect(card.data.repeatLabel, contains('في وردي'));
      expect(card.data.repeatLabel, contains('٧'));
      expect(card.frame!.label, pageLabelOf(1, 3));

      await _tap(tester, 'نص بس');
      final text = app.platform.shared!;
      for (final d in adhkar) {
        expect(text, contains(d.text));
        expect(text, contains(attributionOf(d, source: d.source)));
      }
      expect('في وردي'.allMatches(text), hasLength(3));
      expect(text.split('\n').last, 'تطبيق أذكاري');
      expect('تطبيق أذكاري'.allMatches(text), hasLength(1));
    });

    testWidgets('more than ten are offered as text', (tester) async {
      _phone(tester);
      final copied = _clipboard(tester);
      final app = TestApp();
      await _openWird(tester, app, _counted.take(11).toList());
      // The home screen behind the sheet has a picture of its own.
      expect(
        find.descendant(
          of: find.byType(WirdShareSheet),
          matching: find.byType(ShareCard),
        ),
        findsNothing,
      );
      expect(find.textContaining('أكتر من ١٠'), findsOneWidget);
      await _tap(tester, 'نص بس');
      expect(app.platform.shared, contains(_counted[10].text));
      await _tap(tester, 'نسخ النص');
      expect(copied.single, app.platform.shared);
      expect(app.platform.images, isEmpty);
    });
  });

  for (final language in AppLanguage.values) {
    testWidgets('the wird sheet fits a small screen with large text, '
        '${language.name}', (tester) async {
      useSmallScreen(tester, textScale: 2);
      final app = TestApp(
        settings: AppSettings(
          onboarded: true,
          language: language,
          seniorMode: true,
        ),
      );
      app.platform.installed = {
        for (final target in ShareTarget.values) target.packages.first,
      };
      await _openWird(tester, app, _counted.take(10).toList());
      expect(tester.takeException(), isNull);
      for (final button in find.byType(OutlinedButton).evaluate()) {
        expect(button.size!.height, greaterThanOrEqualTo(48));
      }
    });
  }
}
