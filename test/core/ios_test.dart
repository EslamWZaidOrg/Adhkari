import 'dart:io';

import 'package:adhkari/core/app_link.dart';
import 'package:adhkari/features/reminders/notification_plan.dart';
import 'package:adhkari/features/reminders/reminder_kinds.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';

/// [body] as on an iPhone.
void _onIPhone(void Function() body) {
  debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
  try {
    body();
  } finally {
    debugDefaultTargetPlatformOverride = null;
  }
}

List<Planned> _plan(int length) => [
  for (var i = 0; i < length; i++)
    Planned(1000 + i, DateTime(2026, 3, 10, 6).add(Duration(hours: i)), 'x'),
];

void main() {
  test('an iPhone is given only the soonest ones, with room to spare', () {
    expect(iosPlanLimit, lessThan(iosPendingLimit));
    // A snoozed one for each of the three timed wirds, and the delayed test.
    expect(iosPendingLimit - iosPlanLimit, greaterThanOrEqualTo(4));
    final long = _plan(200);
    final cut = soonest(long, iosPlanLimit);
    expect(cut.length, iosPlanLimit);
    expect(cut.first.id, long.first.id);
    expect(cut.last.id, long[iosPlanLimit - 1].id);
    expect(soonest(long, null), long);
    expect(soonest(_plan(3), iosPlanLimit).length, 3);
  });

  test('no library news on an iPhone', () {
    expect(availableKinds(devContent), contains(ReminderKind.libraryNews));
    _onIPhone(
      () => expect(
        availableKinds(devContent),
        isNot(contains(ReminderKind.libraryNews)),
      ),
    );
  });

  test(
    'an iPhone shares the App Store, never the page of the Android file',
    () {
      _onIPhone(() {
        final container = ProviderContainer();
        addTearDown(container.dispose);
        expect(container.read(appLinkProvider), appStoreUrl);
        // The store page cannot open a wird: the page of the app can.
        expect(container.read(wirdPageProvider), appPageUrl);
      });
    },
  );

  test('the privacy text of the iPhone names no other platform', () {
    for (final language in ['ar', 'en']) {
      final text = File('assets/legal/privacy_${language}_ios.txt')
          .readAsStringSync();
      expect(
        text,
        isNot(
          matches(
            RegExp('android|google (play|account)', caseSensitive: false),
          ),
        ),
      );
      // Google is named as the service that brings notifications.
      expect(text, contains('Firebase Cloud Messaging'));
      expect(text, contains('iCloud'));
    }
  });
}
