/// When the app speaks up about notifications. Pure, so that it can be tested.
library;

import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/settings.dart';

/// What the one-time offer turns on.
class ReminderChoice {
  const ReminderChoice({
    this.wirds = const {WirdKind.morning, WirdKind.evening},
    this.dhikr = true,
    this.prayer = true,
    this.pictures = true,
    this.message = true,
  });

  /// What the offer shows: what the user has chosen already, as it is, or the
  /// suggested start when nothing was ever turned on.
  factory ReminderChoice.of(AppSettings settings, ContentLibrary content) {
    if (!anyReminderOn(settings, content)) return const ReminderChoice();
    return ReminderChoice(
      wirds: {
        for (final kind in WirdKind.timed)
          if (settings.reminders[kind]!.enabled) kind,
      },
      dhikr: settings.nudges.enabled,
      prayer: settings.prayerAlerts.enabled,
      pictures: settings.pictures.any,
      message: settings.message.enabled,
    );
  }

  final Set<WirdKind> wirds;
  final bool dhikr;
  final bool prayer;

  /// A picture to share every day.
  final bool pictures;

  /// The note of the app about noon.
  final bool message;

  bool get isEmpty =>
      wirds.isEmpty && !dhikr && !prayer && !pictures && !message;

  ReminderChoice copyWith({
    Set<WirdKind>? wirds,
    bool? dhikr,
    bool? prayer,
    bool? pictures,
    bool? message,
  }) => ReminderChoice(
    wirds: wirds ?? this.wirds,
    dhikr: dhikr ?? this.dhikr,
    prayer: prayer ?? this.prayer,
    pictures: pictures ?? this.pictures,
    message: message ?? this.message,
  );
}

/// Whether any kind of notification that the user chose is turned on. The note
/// of the app is left out: it is on from the start, and nobody who never chose
/// a reminder is told that reminders are blocked.
bool anyReminderOn(AppSettings settings, ContentLibrary content) =>
    WirdKind.timed.any(
      (kind) => content.has(kind) && settings.reminders[kind]!.enabled,
    ) ||
    settings.nudges.enabled ||
    settings.nudges.friday ||
    settings.prayerAlerts.enabled ||
    settings.pictures.any;

/// Whether to offer the reminders in a sheet, once. Never to someone who has
/// stopped all notifications.
bool shouldOfferReminders({
  required AppSettings settings,
  required ContentLibrary content,
  required bool allowed,
}) =>
    settings.onboarded &&
    !settings.remindersAsked &&
    !settings.muted &&
    (!allowed || !anyReminderOn(settings, content));

/// Whether to say on the home screen that nothing will arrive.
bool shouldShowBlockedNotice({
  required AppSettings settings,
  required ContentLibrary content,
  required bool allowed,
}) =>
    settings.onboarded &&
    !allowed &&
    !settings.muted &&
    !settings.blockedNoticeDone &&
    anyReminderOn(settings, content);

/// Whether to offer on the home screen to make the prayer alerts exact.
bool shouldShowOnTimeNotice({
  required AppSettings settings,
  required bool allowed,
  required bool exact,
}) =>
    settings.onboarded &&
    allowed &&
    !exact &&
    !settings.muted &&
    !settings.onTimeNoticeDone &&
    settings.prayer != null &&
    settings.prayerAlerts.enabled;
