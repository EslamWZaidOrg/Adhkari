import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/widget/home_widget_sync.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';

void main() {
  test('the widget gets the progress of the current day', () async {
    final db = memoryDatabase();
    final first = devContent.of(WirdKind.morning).first;
    await db.saveStep(
      day: '2026-03-10',
      kind: WirdKind.morning,
      dhikrId: first.id,
      count: first.repeat,
      skipped: false,
      currentId: first.id,
    );
    final data = await widgetData(
      db: db,
      settings: const AppSettings(),
      content: devContent,
      now: DateTime(2026, 3, 10, 8),
    );
    expect(data['day'], '2026-03-10');
    // The widget follows the clock, so it offers the timed ones only.
    expect(data['wirds'].keys, ['morning', 'evening', 'sleep']);
    expect(data['progress']['morning'], {
      'done': 1,
      'total': devContent.of(WirdKind.morning).length,
      'started': true,
      'completed': false,
    });
    expect(data['progress']['evening']['started'], isFalse);
    await db.close();
  });

  test('the widget gets the prayer-based times of the coming days', () async {
    final db = memoryDatabase();
    final settings = AppSettings(prayer: cairo, language: AppLanguage.english);
    final now = DateTime(2026, 3, 10, 12);
    final data = await widgetData(
      db: db,
      settings: settings,
      content: devContent,
      now: now,
    );
    final days = data['days'] as Map;
    expect(days, hasLength(30));
    final bounds = settings.boundsAt(now);
    expect(days['2026-03-10'], [bounds.morning, bounds.evening]);
    expect(data['start'], 'Start');
    expect(data['eastern_digits'], isFalse);
    await db.close();
  });

  test('widget links', () {
    expect(
      kindFromWidgetUri(Uri.parse('adhkari://session/evening')),
      WirdKind.evening,
    );
    expect(kindFromWidgetUri(Uri.parse('adhkari://session/x')), isNull);
    expect(kindFromWidgetUri(Uri.parse('adhkari://session')), isNull);
    expect(kindFromWidgetUri(null), isNull);
  });
}
