import 'package:adhkari/features/home/home_screen.dart';
import 'package:adhkari/features/library/library_screen.dart';
import 'package:adhkari/features/prayer/prayer_times_screen.dart';
import 'package:adhkari/features/settings/settings_screen.dart';
import 'package:adhkari/features/tasbih/tasbih_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app.dart';

void main() {
  Future<void> pumpApp(WidgetTester tester) => TestApp().pump(tester);

  testWidgets('opens on home, right to left', (tester) async {
    await pumpApp(tester);
    final home = find.byType(HomeScreen);
    expect(home, findsOneWidget);
    expect(Directionality.of(tester.element(home)), TextDirection.rtl);
  });

  testWidgets('each bottom tab opens its own screen', (tester) async {
    await pumpApp(tester);
    const tabs = {
      'الأذكار': LibraryScreen,
      'الصلاة': PrayerTimesScreen,
      'السبحة': TasbihScreen,
      'الرئيسية': HomeScreen,
    };
    for (final MapEntry(key: label, value: screen) in tabs.entries) {
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text(label),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(screen), findsOneWidget);
    }
  });

  testWidgets('settings opens from home and goes back', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.byTooltip('الإعدادات'));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);
  });
}
