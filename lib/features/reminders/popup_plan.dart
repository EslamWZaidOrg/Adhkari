/// The short dhikr that slides in over the screen: when and which. Pure but for
/// the channel; showing it is done by Popups.kt.
library;

import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/share_today/share_pick.dart';
import 'package:flutter/services.dart';

/// The hours of a day at which one may come, none of them in the night.
const popupHours = [9, 12, 15, 18, 21];

/// Planned this far ahead, and again at every sync.
const popupDays = 3;

/// One this late may still be on its way. Also in Popups.kt.
const popupLateness = Duration(minutes: 20);

/// Short records only, so that each is read at a glance.
const popupMaxLetters = 160;

/// What a popup or the pinned notification may show.
List<Dhikr> shortDhikrPool(ContentLibrary content) {
  final all = dailySharePool(content);
  final short = [
    for (final d in all)
      if (d.text.length <= popupMaxLetters) d,
  ];
  return short.isEmpty ? all : short;
}

/// The same moment always gives the same one, so that planning again changes
/// nothing on the screen.
Dhikr? dhikrOfSlot(List<Dhikr> pool, DateTime at) {
  if (pool.isEmpty) return null;
  final day = DateTime.utc(
    at.year,
    at.month,
    at.day,
  ).difference(DateTime.utc(2000)).inDays;
  return pool[(day * 8 + at.hour ~/ 3) % pool.length];
}

List<({DateTime at, Dhikr dhikr})> popupPlan(
  DateTime now,
  AppSettings settings,
  ContentLibrary content,
) {
  if (settings.muted || !settings.popup) return const [];
  final pool = shortDhikrPool(content);
  return [
    for (var i = 0; i < popupDays; i++)
      for (final hour in popupHours)
        if (DateTime(now.year, now.month, now.day + i, hour) case final at
            when now.difference(at) < popupLateness)
          if (dhikrOfSlot(pool, at) case final dhikr?) (at: at, dhikr: dhikr),
  ];
}

class PopupChannel {
  const PopupChannel();

  static const _channel = MethodChannel('adhkari/popup');

  /// Whether the app may show over other apps.
  Future<bool> isAllowed() => _ask('allowed');

  /// The page of that permission in the system settings.
  Future<bool> openSettings() => _ask('openSettings');

  Future<bool> _ask(String method) async {
    try {
      return await _channel.invokeMethod<bool>(method) ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  /// Replaces everything that was planned.
  Future<void> plan(List<({DateTime at, String text})> items) async {
    try {
      await _channel.invokeMethod<void>('plan', [
        for (final item in items)
          {'at': item.at.millisecondsSinceEpoch, 'text': item.text},
      ]);
    } on MissingPluginException {
      // Not on a phone.
    } on PlatformException {
      // Planned again at the next sync.
    }
  }
}
