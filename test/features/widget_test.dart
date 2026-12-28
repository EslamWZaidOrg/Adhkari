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
    // No sleep adhkar yet, so the widget must not offer them.
    expect(data['wirds'].keys, ['morning', 'evening']);
    expect(data['progress']['morning'], {
      'done': 1,
      'total': devContent.of(WirdKind.morning).length,
      'started': true,
      'completed': false,
    });
    expect(data['progress']['evening']['started'], isFalse);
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
