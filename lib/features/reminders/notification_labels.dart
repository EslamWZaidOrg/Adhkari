/// The words of the notifications. They change with the kind and with the day,
/// in an order that is the same on every run.
library;

import 'package:adhkari/app/labels.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';

extension NotificationLabels on AppLocalizations {
  String wirdCallTitle(WirdKind kind, int day) {
    final name = wirdName(kind);
    return switch (day % 3) {
      0 => reminderTitle(name),
      1 => msgWirdReady(name),
      _ => msgWirdQuiet(name),
    };
  }

  String wirdCallBody(WirdKind kind, int day) {
    final (one, two) = switch (kind) {
      WirdKind.morning => (msgMorning1, msgMorning2),
      WirdKind.evening => (msgEvening1, msgEvening2),
      _ => (msgSleep1, msgSleep2),
    };
    return switch (day % 3) {
      0 => reminderBody,
      1 => one,
      _ => two,
    };
  }

  String messageTitle(int day) => [msgTitle1, msgTitle2, msgTitle3][day % 3];

  /// About a wird that is still waiting, without blame.
  String messageAbout(String wird, int day) => switch (day ~/ 3 % 3) {
    0 => msgWaiting1(wird),
    1 => msgWaiting2(wird),
    _ => msgWaiting3(wird),
  };

  String weeklyTitle(ShareSlot slot, int day) {
    final (one, two) = switch (slot) {
      ShareSlot.thursday => (dailyThursdayNotification, msgThursday),
      ShareSlot.friday => (dailyFridayNotification, msgFriday),
    };
    // Every other week.
    return day ~/ 7 % 2 == 0 ? one : two;
  }

  String fridayBody(int day) => switch (day ~/ 7 % 3) {
    0 => fridayNotificationBody,
    1 => msgFridayBody2,
    _ => msgFridayBody3,
  };

  String afterPrayerCall(String prayer, int day) => switch (day % 3) {
    0 => notifAfterPrayer1(prayer),
    1 => notifAfterPrayer2(prayer),
    _ => notifAfterPrayer3(prayer),
  };

  String myWirdCallTitle(int day) =>
      day.isEven ? notifMyWirdTitle1 : notifMyWirdTitle2;

  String myWirdCallBody(int day) =>
      day.isEven ? notifMyWirdBody1 : notifMyWirdBody2;

  String reviewCallTitle(int day) =>
      day.isEven ? notifReviewTitle1 : notifReviewTitle2;

  String reviewCallBody(int day) =>
      day.isEven ? notifReviewBody1 : notifReviewBody2;
}
