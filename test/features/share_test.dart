import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:adhkari/app/labels.dart';
import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/platform.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/dhikr/share_text.dart';
import 'package:adhkari/features/share/share_card.dart';
import 'package:adhkari/features/share/share_sheet.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app.dart';

final _dhikr = devContent.inChapter(Chapter.distress).first;

/// A text that is no dhikr, far longer than any record.
final _endless = Dhikr(
  id: 'endless',
  kinds: const {},
  order: 0,
  text: List.filled(400, 'تجربة').join(' '),
  repeat: 1,
  reviewed: false,
  chapters: const {Chapter.distress},
);

Future<void> _openSheet(
  WidgetTester tester,
  TestApp app, {
  Dhikr? dhikr,
  String share = 'مشاركة',
}) async {
  await app.pump(tester);
  ProviderScope.containerOf(tester.element(find.byType(NavigationBar)))
      .read(routerProvider)
      .push(AppRoutes.dhikr((dhikr ?? _dhikr).id))
      .ignore();
  await tester.pumpAndSettle();
  // Senior mode leaves the actions off this screen.
  if (app.settings.seniorMode) {
    showShareSheet(
      tester.element(find.byType(Scaffold).last),
      dhikr ?? _dhikr,
    ).ignore();
    await tester.pumpAndSettle();
    return;
  }
  await tester.ensureVisible(find.text(share));
  await tester.pumpAndSettle();
  await tester.tap(find.text(share));
  await tester.pumpAndSettle();
}

const _previewKey = ValueKey('sharePreviewCard');

/// The card of the chosen look in the middle of the sheet.
ShareCard _preview(WidgetTester tester) =>
    tester.widget<ShareCard>(find.byKey(_previewKey));

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
}

/// The picture is encoded by the engine, outside the clock of the test.
Future<void> _sent(WidgetTester tester, TestApp app, [int count = 1]) async {
  for (var i = 0; i < 200 && app.platform.images.length < count; i++) {
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
  }
  await tester.pumpAndSettle();
  expect(app.platform.images, hasLength(count));
}

/// The size of the PNG and the color of one of its pixels.
Future<(Size, Color)> _decode(
  WidgetTester tester,
  List<int> png,
  Offset at,
) async => (await tester.runAsync(() async {
  final codec = await ui.instantiateImageCodec(Uint8List.fromList(png));
  final image = (await codec.getNextFrame()).image;
  final pixels = (await image.toByteData())!;
  final i = (at.dy.toInt() * image.width + at.dx.toInt()) * 4;
  final size = Size(image.width.toDouble(), image.height.toDouble());
  image.dispose();
  return (
    size,
    Color.fromARGB(
      255,
      pixels.getUint8(i),
      pixels.getUint8(i + 1),
      pixels.getUint8(i + 2),
    ),
  );
}))!;

void _expectNear(Color actual, Color wanted) {
  for (final (a, b) in [
    (actual.r, wanted.r),
    (actual.g, wanted.g),
    (actual.b, wanted.b),
  ]) {
    expect(a, closeTo(b, 4 / 255), reason: '$actual is not $wanted');
  }
}

/// The entry of [file], wherever it is nested.
Map<String, dynamic>? _entryOf(Object? json, String file) {
  if (json is Map<String, dynamic> && json['file'] == file) return json;
  final children = switch (json) {
    final Map<String, dynamic> m => m.values,
    final List<dynamic> l => l,
    _ => const <Object?>[],
  };
  for (final child in children) {
    final found = _entryOf(child, file);
    if (found != null) return found;
  }
  return null;
}

void main() {
  test('the sources screen names the version of the texts', () {
    final sources = File('content/raw/sources.json').readAsStringSync();
    final Object? found = _entryOf(
      jsonDecode(sources),
      'content/raw/hadeethenc/adhkar-ar.csv',
    )?['version'];
    final version = '$found'.split(' ').first;
    for (final locale in AppLocalizations.supportedLocales) {
      expect(
        lookupAppLocalizations(locale).sourceHadithBody,
        allOf(contains(hadeethEncSite), contains(version)),
      );
    }
  });

  setUpAll(loadAppFonts);

  group('shared text', () {
    List<String> referencesOf(Dhikr d) => [
      for (final r in d.quranRefs)
        lookupAppLocalizations(const Locale('ar'))
            .verseReference(r, (n) => '$n'),
    ];
    String compose(Dhikr d) => composeShareText(
      d,
      appName: 'app',
      source: d.source,
      references: referencesOf(d),
    );

    test('has the text, who recorded it and the app, and nothing else', () {
      for (final d in devContent.adhkar) {
        final lines = compose(d).split('\n');
        expect(
          compose(d),
          startsWith([?d.textBefore, d.text, ''].join('\n')),
          reason: d.id,
        );
        expect(lines.last, 'app', reason: d.id);
        final head = [?d.textBefore, d.text, ''].join('\n').split('\n');
        final rest = lines.sublist(head.length, lines.length - 1);
        final attribution = attributionOf(d, source: d.source);
        expect(rest, [
          ...referencesOf(d),
          if (attribution.isNotEmpty) attribution,
        ], reason: d.id);
        expect(attribution, isNot(contains('Tanzil')), reason: d.id);
        expect(attribution, isNot(contains('HadeethEnc')), reason: d.id);
        expect(attribution, isNot(contains('موسوعة الأحاديث')), reason: d.id);
        if (d.grade case final grade?) {
          expect(attribution, endsWith(grade), reason: d.id);
        }
        // Every line that names a book is kept whole.
        final fromTanzil = (d.source ?? '').contains(tanzilCredit);
        for (final line in (d.source ?? '').split('\n')) {
          if (line.contains(hadeethEncSite)) continue;
          // The verses and the project of a Tanzil record are shown apart.
          if (fromTanzil) continue;
          expect(attribution, contains(line.trim()), reason: d.id);
        }
      }
    });

    test('names the site for every record of the encyclopedia', () {
      final records = devContent.adhkar.where(
        (d) => d.id.startsWith('hadith-'),
      );
      expect(records, isNotEmpty);
      for (final d in records) {
        expect(citesHadeethEnc(d), isTrue, reason: d.id);
      }
    });
  });

  group('the picture', () {
    final settings = const AppSettings();

    Future<void> draw(
      WidgetTester tester,
      ShareCardData data,
      ShareFormat format,
    ) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: MediaQuery(
            data: const MediaQueryData(),
            child: Align(
              alignment: Alignment.topLeft,
              child: ShareCard(data, look: ShareLook.midnight, format: format),
            ),
          ),
        ),
      );
    }

    for (final format in ShareFormat.values) {
      testWidgets('every record fits as a ${format.name}', (tester) async {
        tester.view.physicalSize = const Size(1080, 4000);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        for (final d in devContent.adhkar) {
          final data = shareCardData(d, settings);
          expect(storyFontSize(data), isNotNull, reason: d.id);
          await draw(tester, data, format);
          expect(tester.takeException(), isNull, reason: d.id);

          final card = tester.getRect(find.byType(ShareCard));
          expect(card.width, shareWidth, reason: d.id);
          if (format == ShareFormat.story) {
            expect(card.height, storyHeight, reason: d.id);
          } else {
            expect(card.height, greaterThanOrEqualTo(1080), reason: d.id);
          }
          final safe = format == ShareFormat.story
              ? const Rect.fromLTRB(
                  100,
                  storySafeTop,
                  980,
                  storyHeight - storySafeBottom,
                )
              : Rect.fromLTRB(100, 100, 980, card.height - 100);
          final dhikr = find.byKey(const ValueKey('shareDhikr'));
          final texts = find.descendant(
            of: find.byType(ShareCard),
            matching: find.byType(RichText),
          );
          for (final element in texts.evaluate()) {
            final paragraph = element.renderObject! as RenderParagraph;
            final rect = paragraph.localToGlobal(Offset.zero) & paragraph.size;
            expect(safe.expandToInclude(rect), safe, reason: '${d.id} $rect');
            expect(paragraph.didExceedMaxLines, isFalse, reason: d.id);
            // Nothing is cut: the box holds every line and every word.
            expect(
              paragraph.size.height + 0.5,
              greaterThanOrEqualTo(
                paragraph.getMaxIntrinsicHeight(paragraph.size.width),
              ),
              reason: d.id,
            );
            expect(
              paragraph.getMinIntrinsicWidth(double.infinity),
              lessThanOrEqualTo(paragraph.size.width + 0.5),
              reason: d.id,
            );
          }
          final shown = tester.widget<RichText>(dhikr).text.toPlainText();
          for (final verse in d.text.split('\n')) {
            expect(shown, contains(verse), reason: d.id);
          }
        }
      });
    }

    test('a text too long for a Status is not squeezed into one', () {
      expect(storyFontSize(shareCardData(_endless, settings)), isNull);
    });

    test('text is readable on every look', () {
      double contrast(Color a, Color b) {
        final x = a.computeLuminance() + 0.05;
        final y = b.computeLuminance() + 0.05;
        return x > y ? x / y : y / x;
      }

      for (final look in ShareLook.values) {
        final c = look.colors;
        for (final back in [c.background, c.elevated]) {
          for (final ink in [c.text, c.textSecondary, c.gold]) {
            expect(contrast(ink, back), greaterThanOrEqualTo(4.5));
          }
        }
      }
    });
  });

  group('the sheet', () {
    testWidgets('sends the chosen look and size to WhatsApp', (tester) async {
      tester.view.devicePixelRatio = 3;
      tester.view.physicalSize = const Size(1200, 2400);
      addTearDown(tester.view.reset);
      final app = TestApp();
      await _openSheet(tester, app);

      await _tap(tester, find.text('واتساب'));
      await _sent(tester, app);
      var sent = app.platform.images.last;
      expect(sent.package, 'com.whatsapp');
      // The words go with the picture.
      expect(sent.text, contains('تطبيق أذكاري'));
      // Inside the frame, above the text.
      var (size, color) = await _decode(
        tester,
        sent.pngs.single,
        const Offset(300, 200),
      );
      expect(size, const Size(1080, 1920));
      // Ivory is the look until one is picked.
      _expectNear(color, AppColors.light.elevated);

      // Past sage, which follows ivory, to midnight.
      for (var i = 0; i < 2; i++) {
        await _tap(tester, find.byTooltip('الشكل اللي بعده'));
        await tester.pumpAndSettle();
      }
      await _tap(tester, find.text('منشور'));
      await tester.pumpAndSettle();
      await _tap(tester, find.text('تطبيقات تانية'));
      await _sent(tester, app, 2);
      sent = app.platform.images.last;
      expect(sent.package, isNull);
      (size, color) = await _decode(
        tester,
        sent.pngs.single,
        const Offset(300, 80),
      );
      expect(size.width, 1080);
      expect(size.height, greaterThanOrEqualTo(1080));
      expect(size.height, lessThan(1920));
      _expectNear(color, AppColors.dark.elevated);

      // The choice is stored, and found again after the app is closed.
      final stored = await AppSettings.load(app.db);
      expect(stored.share.look, 'midnight');
      expect(stored.share.format, ShareFormat.post);
      await app.kill(tester);
      await _openSheet(tester, TestApp(db: app.db, settings: stored));
      final card = _preview(tester);
      expect(card.look, ShareLook.midnight);
      expect(card.format, ShareFormat.post);
    });

    testWidgets('offers other apps when WhatsApp is missing', (tester) async {
      final app = TestApp();
      app.platform.hasWhatsApp = false;
      await _openSheet(tester, app);
      await _tap(tester, find.text('واتساب'));
      await _sent(tester, app, 2);
      expect(app.platform.images.map((i) => i.package), ['com.whatsapp', null]);
      expect(find.textContaining('واتساب مش موجود'), findsOneWidget);
    });

    testWidgets('says when the picture could not be shared', (tester) async {
      final app = TestApp();
      app.platform.imageResult = ImageShare.failed;
      await _openSheet(tester, app);
      await _tap(tester, find.text('تطبيقات تانية'));
      await _sent(tester, app);
      expect(find.textContaining('مقدرناش نشارك الصورة'), findsOneWidget);
    });

    testWidgets('a second tap sends nothing more', (tester) async {
      final app = TestApp();
      await _openSheet(tester, app);
      final button = find.text('واتساب');
      await tester.ensureVisible(button);
      await tester.pumpAndSettle();
      final at = tester.getCenter(button);
      await tester.tapAt(at);
      await tester.tapAt(at);
      await tester.pump();
      expect(find.text('بنجهّز الصورة…'), findsOneWidget);
      await tester.tapAt(at);
      await _sent(tester, app);
    });

    testWidgets('sends the text alone', (tester) async {
      final app = TestApp();
      await _openSheet(tester, app);
      await _tap(tester, find.text('نص بس'));
      await tester.pumpAndSettle();
      expect(
        app.platform.shared,
        '${_dhikr.occasion}\n'
        '${composeShareText(_dhikr, appName: 'تطبيق أذكاري', source: _dhikr.source)}',
      );
      expect(app.platform.images, isEmpty);

      app.platform.canShare = false;
      await _tap(tester, find.text('نص بس'));
      await tester.pumpAndSettle();
      expect(find.textContaining('مقدرناش نفتح المشاركة'), findsOneWidget);
    });

    testWidgets('turns to a post for a text too long for a Status', (
      tester,
    ) async {
      final app = TestApp(
        content: ContentLibrary(version: 'test', adhkar: [_endless]),
      );
      await _openSheet(tester, app, dhikr: _endless);
      final card = _preview(tester);
      expect(card.format, ShareFormat.post);
      final story = tester.widget<ChoiceChip>(
        find.widgetWithText(ChoiceChip, 'حالة'),
      );
      expect(story.onSelected, isNull);
      expect(find.textContaining('النص طويل'), findsOneWidget);
    });

    testWidgets('the preview reads as the dhikr', (tester) async {
      final handle = tester.ensureSemantics();
      await _openSheet(tester, TestApp());
      expect(
        tester.getSemantics(find.bySemanticsLabel('معاينة الصورة')).value,
        contains(_dhikr.text),
      );
      handle.dispose();
    });

    for (final (language, mode, senior) in [
      (AppLanguage.arabic, ThemeMode.dark, false),
      (AppLanguage.english, ThemeMode.light, false),
      (AppLanguage.arabic, ThemeMode.light, true),
      (AppLanguage.english, ThemeMode.dark, true),
    ]) {
      testWidgets('fits a small screen with large text in ${language.name}, '
          '${mode.name}${senior ? ', senior' : ''}', (tester) async {
        useSmallScreen(tester, textScale: 2);
        final english = language == AppLanguage.english;
        final app = TestApp(
          settings: AppSettings(
            onboarded: true,
            language: language,
            themeMode: mode,
            seniorMode: senior,
          ),
        );
        await _openSheet(tester, app, share: english ? 'Share' : 'مشاركة');
        // The picture ignores the text size and the theme of the phone.
        expect(
          tester.getSize(find.byKey(_previewKey)),
          const Size(shareWidth, storyHeight),
        );
        await _tap(
          tester,
          find.byTooltip(english ? 'Next look' : 'الشكل اللي بعده'),
        );
        await tester.pumpAndSettle();
        // One after ivory, which is the first in a light and in a dark app.
        final next = english ? 'Sage' : 'فستقي';
        expect(find.text(next), findsOneWidget);
        for (final label in [
          english ? 'Post' : 'منشور',
          english ? 'WhatsApp' : 'واتساب',
          english ? 'Text only' : 'نص بس',
        ]) {
          await _tap(tester, find.text(label));
          if (label.startsWith('WhatsApp') || label == 'واتساب') {
            await _sent(tester, app);
          }
          await tester.pumpAndSettle();
        }
        expect(app.platform.shared, isNotNull);
        await _tap(tester, find.text(english ? 'What to show' : 'اللي يظهر'));
        await tester.pumpAndSettle();
        await _tap(
          tester,
          find.text(
            english ? 'Send the text with the picture' : 'ابعت النص مع الصورة',
          ),
        );
        await tester.pumpAndSettle();
        for (final button in [
          ...find.byType(OutlinedButton).evaluate(),
          ...find.byType(IconButton).evaluate(),
        ]) {
          expect(button.size!.height, greaterThanOrEqualTo(48));
          expect(button.size!.width, greaterThanOrEqualTo(48));
        }
        for (final chip in find.byType(ChoiceChip).evaluate()) {
          expect(chip.size!.height, greaterThanOrEqualTo(48));
        }
        expect(tester.takeException(), isNull);
      });
    }
  });
}
