import 'package:adhkari/app/theme.dart';
import 'package:adhkari/core/app_link.dart';
import 'package:adhkari/core/platform.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/core/tafsir.dart';
import 'package:adhkari/features/quran/tafsir_sheet.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../tool/src/quran.dart';
import '../../tool/src/tafsir.dart';
import '../support/app.dart';

final _quran = QuranText.load();
final _tafsir = readTafsir(_quran);

/// Surah al-Fatiha, and the longest verse of the Quran.
TafsirVerse _verse(int surah, int ayah) => (
  surah: surah,
  ayah: ayah,
  surahName: _quran.surahName(surah),
  verseText: _quran.textFor([
    {'surah': surah, 'from': ayah, 'to': ayah},
  ]),
);

TafsirVerse? _neighbor(int surah, int ayah, int step) {
  final to = ayah + step;
  return to < 1 || to > _quran.versesIn(surah) ? null : _verse(surah, to);
}

Future<void> _open(
  WidgetTester tester,
  TafsirVerse verse, {
  String language = 'ar',
  Brightness brightness = Brightness.light,
  AppSettings settings = const AppSettings(),
  FakePlatform? platform,
  TafsirNeighbor? neighbor,
  void Function(int, int)? onVerse,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        initialSettingsProvider.overrideWithValue(settings),
        platformProvider.overrideWithValue(platform ?? FakePlatform()),
        appLinkProvider.overrideWithValue(null),
      ],
      child: MaterialApp(
        theme: buildAppTheme(brightness),
        locale: Locale(language),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showTafsir(
                context,
                surah: verse.surah,
                ayah: verse.ayah,
                surahName: verse.surahName,
                verseText: verse.verseText,
                neighbor: neighbor,
                onVerse: onVerse,
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await _settle(tester);
}

/// A large surah is decoded in an isolate, which needs real time.
Future<void> _settle(WidgetTester tester) async {
  await tester.pumpAndSettle();
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 300)),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadAppFonts);

  for (final language in ['ar', 'en']) {
    for (final brightness in Brightness.values) {
      testWidgets('fits 320x568 at 200%, $language ${brightness.name}', (
        tester,
      ) async {
        useSmallScreen(tester, textScale: 2);
        final l10n = lookupAppLocalizations(Locale(language));
        await _open(
          tester,
          _verse(2, 282),
          language: language,
          brightness: brightness,
          neighbor: _neighbor,
        );
        expect(tester.takeException(), isNull);
        final text = find.text(_tafsir[1][281]);
        expect(tester.widget<Text>(text).textDirection, TextDirection.rtl);

        await tester.scrollUntilVisible(
          find.text(l10n.tafsirShare),
          300,
          scrollable: find.byType(Scrollable).last,
        );
        await tester.pumpAndSettle();
        expect(
          find.text(l10n.tafsirSource(tafsirSite, tafsirVersion)),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('goes to the verse before and after, and says where', (
    tester,
  ) async {
    final l10n = lookupAppLocalizations(const Locale('en'));
    final seen = <(int, int)>[];
    await _open(
      tester,
      _verse(1, 1),
      language: 'en',
      neighbor: _neighbor,
      onVerse: (s, a) => seen.add((s, a)),
    );
    IconButton button(String tooltip) => tester.widget<IconButton>(
      find.ancestor(
        of: find.byTooltip(tooltip),
        matching: find.byType(IconButton),
      ),
    );
    expect(button(l10n.tafsirPrevious).onPressed, isNull);
    // The next one lies to the left in English too.
    expect(
      tester.getCenter(find.byTooltip(l10n.tafsirNext)).dx,
      lessThan(tester.getCenter(find.byTooltip(l10n.tafsirPrevious)).dx),
    );

    await tester.tap(find.byTooltip(l10n.tafsirNext));
    await _settle(tester);
    expect(find.text(_tafsir[0][1]), findsOneWidget);
    expect(find.text(_tafsir[0][0]), findsNothing);
    await tester.tap(find.byTooltip(l10n.tafsirPrevious));
    await _settle(tester);
    expect(find.text(_tafsir[0][0]), findsOneWidget);
    expect(seen, [(1, 2), (1, 1)]);
  });

  testWidgets('has no such buttons unless the caller gives the verses', (
    tester,
  ) async {
    await _open(tester, _verse(1, 1));
    // Only the one that closes the sheet.
    final l10n = lookupAppLocalizations(const Locale('ar'));
    expect(find.byType(IconButton), findsOneWidget);
    expect(find.byTooltip(l10n.close), findsOneWidget);
  });

  testWidgets('follows the reading size', (tester) async {
    for (final size in [20.0, 40.0]) {
      await _open(tester, _verse(1, 1), settings: AppSettings(fontSize: size));
      expect(
        tester.widget<Text>(find.text(_tafsir[0][0])).style!.fontSize,
        size * 0.8,
      );
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('sends the text with its source, or says it could not', (
    tester,
  ) async {
    final l10n = lookupAppLocalizations(const Locale('ar'));
    final platform = FakePlatform()..canShare = false;
    await _open(tester, _verse(1, 1), platform: platform);
    await tester.tap(find.text(l10n.tafsirShare));
    await tester.pumpAndSettle();
    expect(find.text(l10n.shareFailed), findsOneWidget);
    expect(
      platform.shared,
      composeTafsirShare(l10n, _verse(1, 1), _tafsir[0][0]),
    );
    for (final part in [
      _verse(1, 1).verseText,
      _tafsir[0][0],
      tafsirSite,
      tafsirVersion,
      'Tanzil.net',
    ]) {
      expect(platform.shared, contains(part));
    }
  });
}
