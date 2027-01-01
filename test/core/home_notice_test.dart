import 'dart:math';

import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/features/home/home_notice.dart';
import 'package:adhkari/features/share_today/share_pick.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';

const _day = '2026-03-10';

HomeNotice? _notice({
  String day = _day,
  WirdKind hour = WirdKind.evening,
  bool blocked = false,
  bool late = false,
  bool offer = false,
  bool remindersOff = false,
  bool noCity = false,
  ShareSlot? slot,
  bool canShare = false,
  int sharedToday = 0,
  int sharedInAll = 0,
  bool finished = false,
  int myWird = 3,
  int myWirdDone = 3,
  int reviews = 0,
  bool senior = false,
  String? dismissed,
}) => homeNotice(
  HomeFacts(
    day: day,
    hour: hour,
    blocked: blocked,
    late: late,
    offerDailyDhikr: offer,
    remindersOff: remindersOff,
    noCity: noCity,
    slot: slot,
    canShare: canShare,
    sharedToday: sharedToday,
    sharedInAll: sharedInAll,
    wirdFinished: finished,
    myWirdSize: myWird,
    myWirdDone: myWirdDone,
    reviewsDue: reviews,
    senior: senior,
    dismissedDay: dismissed,
  ),
);

void main() {
  test('says nothing when there is nothing to say', () {
    expect(_notice(), isNull);
  });

  test('warnings come first, also after another notice was closed', () {
    expect(
      _notice(blocked: true, late: true, reviews: 1, dismissed: _day),
      HomeNotice.blocked,
    );
    expect(_notice(late: true, offer: true), HomeNotice.late);
  });

  test('a closed notice keeps the others away until tomorrow', () {
    expect(_notice(noCity: true, dismissed: _day), isNull);
    expect(_notice(noCity: true, dismissed: '2026-03-09'), HomeNotice.noCity);
  });

  test('the weekly picture, until something was shared that day', () {
    HomeNotice? at(ShareSlot slot, {int shared = 0}) =>
        _notice(slot: slot, canShare: true, sharedToday: shared, reviews: 2);
    expect(at(ShareSlot.thursday), HomeNotice.thursdayPicture);
    expect(at(ShareSlot.friday), HomeNotice.fridayPicture);
    expect(at(ShareSlot.friday, shared: 1), HomeNotice.reviews);
  });

  test('what the user started comes before the offers', () {
    expect(_notice(reviews: 1, offer: true), HomeNotice.reviews);
    expect(_notice(myWirdDone: 1, offer: true), HomeNotice.myWirdUnfinished);
    // Not yet behind in the morning.
    expect(_notice(hour: WirdKind.morning, myWirdDone: 0), isNull);
    expect(_notice(myWirdDone: 0), HomeNotice.myWirdUnfinished);
  });

  test('two waiting things take turns by the day', () {
    final seen = [
      for (var i = 0; i < 4; i++)
        _notice(day: addDays(_day, i), reviews: 1, myWirdDone: 1),
    ];
    expect(seen.toSet(), {HomeNotice.reviews, HomeNotice.myWirdUnfinished});
    expect(seen[0], isNot(seen[1]));
    expect(seen[0], seen[2]);
  });

  test('the rest vary from day to day, the same all day', () {
    HomeNotice? on(int i) => _notice(
      day: addDays(_day, i),
      remindersOff: true,
      noCity: true,
      myWird: 0,
      myWirdDone: 0,
      canShare: true,
    );
    expect(
      {for (var i = 0; i < 4; i++) on(i)},
      {
        HomeNotice.remindersOff,
        HomeNotice.noCity,
        HomeNotice.myWirdEmpty,
        HomeNotice.firstShare,
      },
    );
    expect(on(1), on(1));
  });

  test('the words about sharing follow what happened', () {
    expect(_notice(canShare: true), HomeNotice.firstShare);
    expect(_notice(canShare: true, sharedInAll: 4), HomeNotice.share);
    expect(
      _notice(canShare: true, sharedInAll: 4, finished: true),
      HomeNotice.shareAfterWird,
    );
    expect(_notice(canShare: true, sharedToday: 1), isNull);
  });

  test('senior mode is told less', () {
    expect(
      _notice(senior: true, offer: true, canShare: true, myWird: 0),
      isNull,
    );
    expect(_notice(senior: true, noCity: true), HomeNotice.noCity);
  });

  test('the other dhikr is never the one shown, and moves on', () {
    final pool = dailySharePool(devContent);
    final shown = dailyShare(pool, _day)!.id;
    final first = otherShare(pool, _day, shown: shown)!.id;
    final next = otherShare(pool, _day, shown: shown, sent: 1)!.id;
    expect(first, isNot(shown));
    expect(next, isNot(shown));
    expect(next, isNot(first));
    expect(otherShare([pool.first], _day, shown: pool.first.id), isNull);
  });

  test('text stays readable on the backgrounds of the hero', () {
    double contrast(Color a, Color b) {
      final la = a.computeLuminance();
      final lb = b.computeLuminance();
      return (max(la, lb) + 0.05) / (min(la, lb) + 0.05);
    }

    for (final colors in [AppColors.light, AppColors.dark]) {
      for (final gradient in [
        colors.morningGradient,
        colors.eveningGradient,
        colors.nightGradient,
      ]) {
        for (final background in gradient.colors) {
          for (final text in [colors.text, colors.textSecondary, colors.gold]) {
            expect(contrast(text, background), greaterThanOrEqualTo(4.5));
          }
        }
      }
    }
  });

  test('the card of Friday speaks for its picture', () {
    for (final slot in ShareSlot.values) {
      HomeNotice? notice({required bool card}) => homeNotice(
        HomeFacts(
          day: '2027-01-08',
          hour: WirdKind.morning,
          canShare: true,
          noCity: true,
          slot: slot,
          fridayCard: card,
          senior: true,
        ),
      );
      expect(notice(card: true), HomeNotice.noCity);
      expect(notice(card: false), isNot(HomeNotice.noCity));
    }
  });
}
