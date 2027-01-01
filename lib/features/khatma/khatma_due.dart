/// What the reminder and the widget need to know of the running khatmas.
library;

import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/khatma.dart';
import 'package:adhkari/core/quran.dart';
import 'package:adhkari/core/settings.dart';

/// [from] is the first day with something to read, today or a later start, and
/// [done] whether today's part of every running khatma was read. Null when none
/// runs: the text is then not loaded at all.
Future<({String from, bool done, KhatmaText text, List<Khatma> running})?>
khatmaDue(
  AppDatabase db,
  AppSettings settings,
  DateTime now,
  Future<QuranText> Function() quran,
) async {
  final running = [
    for (final k in await db.allKhatmas())
      if (k.running) k,
  ];
  if (running.isEmpty) return null;
  final text = KhatmaText.of(await quran());
  if (text == null) return null;
  final day = settings.dayKeyAt(now);
  String? from;
  var done = true;
  for (final khatma in running) {
    final part = todayPart(
      text,
      khatma,
      day: day,
      secondsPerWord: settings.secondsPerWord,
    );
    if (part == null) continue;
    final first = part.upcoming ? khatma.startDay : day;
    if (from == null || first.compareTo(from) < 0) from = first;
    if (!part.upcoming && !part.done) done = false;
  }
  return from == null
      ? null
      : (from: from, done: done, text: text, running: running);
}
