import 'package:adhkari/app/adhkari_app.dart';
import 'package:adhkari/features/home/home_screen.dart';
import 'package:adhkari/features/library/library_screen.dart';
import 'package:adhkari/features/memorize/memorize_screen.dart';
import 'package:adhkari/features/settings/settings_screen.dart';
import 'package:adhkari/features/tasbih/tasbih_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<void> pumpApp(WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: AdhkariApp()));
    await tester.pumpAndSettle();
  }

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
      'الحفظ': MemorizeScreen,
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

  testWidgets('no overflow on a small screen at 200% text', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpApp(tester);
    expect(tester.takeException(), isNull);
  });
}
