/// When the app speaks up about notifications. Pure, so that it can be tested.
library;

import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/reminders/reminder_kinds.dart';

/// What the offer turns on. Everything, until the user takes something off.
class ReminderChoice {
  const ReminderChoice([this.kinds = const {...ReminderKind.values}]);

  final Set<ReminderKind> kinds;

  bool get isEmpty => kinds.isEmpty;

  /// Whether any of [group] is chosen: one switch of the offer stands for it.
  bool has(Iterable<ReminderKind> group) => group.any(kinds.contains);

  ReminderChoice withGroup(Iterable<ReminderKind> group, bool on) =>
      ReminderChoice(
        on ? {...kinds, ...group} : kinds.difference(group.toSet()),
      );
}

/// Whether any kind of notification is turned on.
bool anyReminderOn(AppSettings settings, ContentLibrary content) =>
    availableKinds(content).any(
      // News of the library is no reminder: it comes only when there is some.
      (kind) => kind != ReminderKind.libraryNews && isKindOn(settings, kind),
    );

/// Whether to offer the reminders in a sheet. Once for each version of the
/// offer, to who has not turned most kinds on. Never to someone who has
/// stopped all notifications.
bool shouldOfferReminders({
  required AppSettings settings,
  required ContentLibrary content,
  required bool allowed,
}) =>
    settings.onboarded &&
    settings.offerSeen < AppSettings.offerVersion &&
    !settings.muted &&
    (!allowed || !mostKindsOn(settings, content));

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
