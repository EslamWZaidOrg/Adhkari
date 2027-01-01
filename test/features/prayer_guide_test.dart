import 'dart:io';

import 'package:adhkari/core/prayer_times.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/prayer_guide/prayer_guide.dart';
import 'package:adhkari/features/prayer_guide/prayer_guide_screen.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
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
    // The asset is decoded off the main thread, which needs real time.
    final container = ProviderScope.containerOf(
      tester.element(find.byType(PrayerGuideScreen)),
    );
    for (var i = 0; i < 100; i++) {
      if (container.read(prayerGuideProvider).hasValue) break;
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(container.read(prayerGuideProvider).hasValue, isTrue);
  }

  test('every prayer has its sections, and no empty one', () {
    for (final prayer in PrayerAlerts.allPrayers) {
      final sections = guide.of(prayer);
      expect(sections.keys, GuideSection.values, reason: prayer.name);
      expect(sections.values, everyElement(isNotEmpty));
    }
    expect(guide.of(PrayerTime.sunrise), isEmpty);
  });

  test('how to pray runs from ablution to the taslim', () {
    final steps = [
      for (final quote in guide.of(PrayerTime.isha)[GuideSection.howTo]!)
        (quote as GuideHadith).step,
    ];
    expect(steps.first, 'summary');
    expect(steps[1], 'wudu');
    expect(steps.last, 'salam');
    // One hadith for each step.
    expect(steps.toSet(), hasLength(steps.length));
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
    Future<void> reach(Finder finder) async {
      await tester.scrollUntilVisible(finder, 200, scrollable: scrollable);
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
    }

    final howTo = find.text(l10n.guideHowTo);
    await reach(howTo);
    // Closed until asked for.
    expect(find.textContaining('. ${l10n.guideStepWudu}'), findsNothing);
    await tester.tap(howTo);
    await tester.pumpAndSettle();
    await reach(find.textContaining('. ${l10n.guideStepWudu}'));
    await reach(find.text(l10n.wirdAfterPrayer));
    expect(tester.takeException(), isNull);
  });

  testWidgets('the page holds large text on a small screen', (tester) async {
    useSmallScreen(tester, textScale: 2);
    await open(tester, 'الفجر');
    final howTo = find.text(l10n.guideHowTo);
    await tester.scrollUntilVisible(
      howTo,
      200,
      scrollable: find
          .descendant(
            of: find.byType(PrayerGuideScreen),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.ensureVisible(howTo);
    await tester.pumpAndSettle();
    await tester.tap(howTo);
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView).last, const Offset(0, -3000));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
