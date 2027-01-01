/// Which one thing the home screen says to the user. Pure, so that it can be
/// tested.
library;

import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/settings.dart';

enum HomeNotice {
  /// Reminders are chosen and Android blocks them.
  blocked,

  /// The prayer alerts could arrive late.
  late,

  /// A message of the owner.
  message,

  /// Whether instant news is wanted, asked once.
  askPush,
  thursdayPicture,
  fridayPicture,
  reviews,
  myWirdUnfinished,

  /// A newer version is in the store.
  update,

  /// The daily dhikr notifications were never answered.
  offerDailyDhikr,
  remindersOff,
  noCity,
  myWirdEmpty,
  firstShare,
  share,
  shareAfterWird;

  /// Said as long as it is true, also on a day on which a notice was closed:
  /// each has its own "do not say this again".
  bool get isWarning => this == blocked || this == late;
}

/// What is known when the notice is chosen.
class HomeFacts {
  const HomeFacts({
    required this.day,
    required this.hour,
    this.blocked = false,
    this.late = false,
    this.offerDailyDhikr = false,
    this.remindersOff = false,
    this.noCity = false,
    this.slot,
    this.fridayCard = false,
    this.canShare = false,
    this.sharedToday = 0,
    this.sharedInAll = 0,
    this.wirdFinished = false,
    this.myWirdSize = 0,
    this.myWirdDone = 0,
    this.reviewsDue = 0,
    this.senior = false,
    this.dismissedDay,
    this.hasMessage = false,
    this.hasUpdate = false,
    this.askPush = false,
  });

  /// The day key of today.
  final String day;

  /// The wird of this hour.
  final WirdKind hour;

  final bool blocked;
  final bool late;
  final bool offerDailyDhikr;
  final bool remindersOff;
  final bool noCity;

  /// The weekly picture of this moment, if any.
  final ShareSlot? slot;

  /// The card of Friday shows: with the picture card below, the notice about
  /// the picture would be the third word about Friday.
  final bool fridayCard;

  /// There is a dhikr to send.
  final bool canShare;
  final int sharedToday;
  final int sharedInAll;

  /// The wird of this hour is finished.
  final bool wirdFinished;
  final int myWirdSize;
  final int myWirdDone;
  final int reviewsDue;

  /// Senior mode is told less.
  final bool senior;

  /// The day on which a notice was closed.
  final String? dismissedDay;

  /// A message of the owner waits, and a newer version.
  final bool hasMessage;
  final bool hasUpdate;

  /// Push can be had here and was never asked about.
  final bool askPush;
}

/// At most one notice, the most pressing first. Among equals the day decides,
/// so that the app does not say the same thing every day.
HomeNotice? homeNotice(HomeFacts facts) {
  if (facts.blocked) return HomeNotice.blocked;
  if (facts.late) return HomeNotice.late;
  if (facts.dismissedDay == facts.day) return null;
  // Rare and for a short time, so before the daily ones.
  if (facts.hasMessage) return HomeNotice.message;
  if (facts.askPush) return HomeNotice.askPush;
  final canShare = facts.canShare && facts.sharedToday == 0;
  if (canShare && facts.slot != null && !facts.fridayCard) {
    return facts.slot == ShareSlot.thursday
        ? HomeNotice.thursdayPicture
        : HomeNotice.fridayPicture;
  }
  final turn = daysBetween('2000-01-01', facts.day);
  HomeNotice? today(List<HomeNotice> notices) =>
      notices.isEmpty ? null : notices[turn % notices.length];

  // Something the user started. In the morning their own wird is not yet
  // behind, unless it was begun.
  final waiting = today([
    if (facts.reviewsDue > 0) HomeNotice.reviews,
    if (facts.myWirdDone < facts.myWirdSize &&
        (facts.myWirdDone > 0 || facts.hour != WirdKind.morning))
      HomeNotice.myWirdUnfinished,
  ]);
  if (waiting != null) return waiting;
  if (facts.hasUpdate) return HomeNotice.update;
  if (facts.offerDailyDhikr && !facts.senior) return HomeNotice.offerDailyDhikr;
  return today([
    if (facts.remindersOff) HomeNotice.remindersOff,
    if (facts.noCity) HomeNotice.noCity,
    if (facts.myWirdSize == 0 && !facts.senior) HomeNotice.myWirdEmpty,
    if (canShare && !facts.senior)
      facts.wirdFinished
          ? HomeNotice.shareAfterWird
          : facts.sharedInAll == 0
          ? HomeNotice.firstShare
          : HomeNotice.share,
  ]);
}
