import 'dart:io';

import 'package:adhkari/core/prayer_times.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/prayer_guide/prayer_guide.dart';
import 'package:adhkari/features/prayer_guide/prayer_guide_screen.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app.dart';

void main() {
  setUpAll(loadAppFonts);

  final l10n = lookupAppLocalizations(const Locale('ar'));
  final guide = PrayerGuide.parse(File(prayerGuideAsset).readAsStringSync());
  final withCity = AppSettings(onboarded: true, prayer: cairo);

  Future<void> open(WidgetTester tester, String name) async {
    await TestApp(settings: withCity).pump(tester);
    await tester.tap(find.text(l10n.tabPrayer));
    await tester.pumpAndSettle();
    final row = find.text(name);
    await tester.scrollUntilVisible(
      row,
      100,
      scrollable: find.byType(Scrollable).first,
    );
    // Past the bottom bar, not only into the list.
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(find.byType(PrayerGuideScreen), findsOneWidget);
  }

  test('every prayer has something sourced, and no empty section', () {
    for (final prayer in PrayerAlerts.allPrayers) {
      final sections = guide.of(prayer);
      expect(sections.keys, containsAll([GuideSection.verses]));
      expect(sections.values, everyElement(isNotEmpty));
    }
    expect(guide.of(PrayerTime.sunrise), isEmpty);
  });

  testWidgets('a tap on a prayer opens its page', (tester) async {
    useSmallScreen(tester);
    await open(tester, 'العصر');
    expect(find.text(l10n.guideTime), findsOneWidget);
    expect(find.text(l10n.guideAlert), findsOneWidget);
    final scrollable = find
        .descendant(
          of: find.byType(PrayerGuideScreen),
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.scrollUntilVisible(
      find.text(l10n.guideHadiths),
      200,
      scrollable: scrollable,
    );
    // No source for these yet, so no empty heading.
    for (final title in [
      l10n.guideRakaat,
      l10n.guideSunnah,
      l10n.guideVoice,
      l10n.guideHowTo,
    ]) {
      expect(find.text(title), findsNothing);
    }
    await tester.scrollUntilVisible(
      find.text(l10n.wirdAfterPrayer),
      200,
      scrollable: scrollable,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('the page holds large text on a small screen', (tester) async {
    useSmallScreen(tester, textScale: 2);
    await open(tester, 'الفجر');
    await tester.drag(find.byType(ListView).last, const Offset(0, -3000));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
