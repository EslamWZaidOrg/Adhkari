import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/core/sync.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';

void main() {
  test('the sync after a change already sees the new settings', () async {
    final app = TestApp();
    final seen = <AppSettings>[];
    final container = ProviderContainer(
      overrides: [
        ...app.overrides,
        syncProvider.overrideWithValue(
          () async => seen.add(await AppSettings.load(app.db)),
        ),
      ],
    );
    final settings = container.read(settingsProvider.notifier);

    await settings.change(
      (s) => s.copyWith(
        reminders: {
          ...s.reminders,
          WirdKind.evening: const ReminderSetting(enabled: true, minute: 1000),
        },
      ),
    );
    expect(seen.single.reminders[WirdKind.evening]!.enabled, isTrue);

    await settings.change(
      (s) => s.copyWith(bounds: const DayBounds(morning: 300)),
    );
    expect(seen.last.bounds.morning, 300);

    await settings.change((s) => s.copyWith(fontSize: 30));
    expect(seen, hasLength(2));
    container.dispose();
    await app.db.close();
  });
}
