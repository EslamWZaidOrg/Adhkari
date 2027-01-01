/// The quiet notification of the lock screen of Android: the next prayer and the
/// progress of the current wird. Both change while the app is closed, so the
/// phone is told ahead what to show from which moment on (LockCard.kt).
library;

import 'package:adhkari/app/labels.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/prayer_times.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/session/session_controller.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter/services.dart';

/// Planned this far ahead. The app plans again every few hours.
const lockCardDays = 3;

class LockCardState {
  const LockCardState({
    required this.at,
    required this.until,
    required this.title,
    required this.text,
    required this.link,
  });

  final DateTime at;
  final DateTime until;
  final String title;
  final String text;

  /// Where a tap leads, as the links of the home screen widget.
  final String link;

  Map<String, Object> toMap() => {
    'at': at.millisecondsSinceEpoch,
    'until': until.millisecondsSinceEpoch,
    'title': title,
    'text': text,
    'link': link,
  };
}

/// What to show from now on: one state between each two moments at which the
/// next prayer or the current wird changes. [today] is the progress of the
/// wirds of the day of [now].
List<LockCardState> lockCardStates({
  required DateTime now,
  required AppSettings settings,
  required ContentLibrary content,
  required Map<WirdKind, WirdProgress> today,
}) {
  if (!settings.lockCard || settings.muted) return const [];
  final l10n = lookupAppLocalizations(settings.language.locale);
  final city = settings.prayer;
  final end = now.add(const Duration(days: lockCardDays));
  final changes = <DateTime>{};
  for (var i = 0; i <= lockCardDays; i++) {
    final date = DateTime(now.year, now.month, now.day + i, 12);
    final bounds = settings.boundsAt(date);
    for (final minute in [bounds.morning, bounds.evening, bounds.sleep]) {
      changes.add(
        DateTime(date.year, date.month, date.day, minute ~/ 60, minute % 60),
      );
    }
    for (final MapEntry(key: prayer, value: at)
        in (city?.timesOn(date) ?? const <PrayerTime, DateTime>{}).entries) {
      if (prayer != PrayerTime.sunrise) changes.add(at);
    }
  }
  final moments = [
    now,
    ...changes.where((at) => at.isAfter(now) && at.isBefore(end)).toList()
      ..sort(),
    end,
  ];
  final currentDay = settings.dayKeyAt(now);
  final states = <LockCardState>[];
  for (var i = 0; i + 1 < moments.length; i++) {
    final at = moments[i];
    final kind = content.available(settings.boundsAt(at).kindAt(at));
    if (kind == null) continue;
    final name = l10n.wirdName(kind);
    final progress = settings.dayKeyAt(at) == currentDay ? today[kind] : null;
    final done = progress?.done ?? 0;
    final total = progress?.total ?? content.of(kind).length;
    // As the widget: a finished wird with new adhkar is open again.
    final completed =
        (progress?.completed ?? false) && (done == 0 || done == total);
    final wird = completed
        ? l10n.wirdDone(name)
        : (progress?.started ?? false)
        ? l10n.lockWird(
            name,
            l10n.wirdProgress(settings.number(done), settings.number(total)),
          )
        : l10n.lockWird(name, l10n.wirdSize(settings.number(total)));
    final next = city?.nextAfter(at);
    states.add(
      LockCardState(
        at: at,
        until: moments[i + 1],
        title: next == null
            ? wird
            : l10n.lockNextPrayer(
                l10n.prayerName(next.$1),
                l10n.timeOf(next.$2, settings),
              ),
        text: next == null ? '' : wird,
        link: 'adhkari://session/${kind.category}',
      ),
    );
  }
  return states;
}

/// Hands the phone what to show, or nothing to take the notification away.
Future<void> syncLockCard({
  required AppDatabase db,
  required AppSettings settings,
  required ContentLibrary content,
  required DateTime now,
}) async {
  final day = settings.dayKeyAt(now);
  final sessions = await db.sessionsOn(day);
  final states = lockCardStates(
    now: now,
    settings: settings,
    content: content,
    today: {
      if (settings.lockCard)
        for (final kind in WirdKind.timed)
          if (content.has(kind))
            kind: WirdProgress.of(
              content,
              kind,
              sessions,
              await db.countsOf(day, kind),
            ),
    },
  );
  try {
    await const MethodChannel('adhkari/lockcard').invokeMethod<void>('plan', {
      'channel': lookupAppLocalizations(settings.language.locale)
          .lockCardSwitch,
      'items': [for (final state in states) state.toMap()],
    });
  } on MissingPluginException {
    // Not on a phone.
  }
}
