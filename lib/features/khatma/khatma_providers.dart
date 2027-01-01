import 'package:adhkari/core/clock.dart';
import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/family_khatma.dart';
import 'package:adhkari/core/khatma.dart';
import 'package:adhkari/core/quran.dart';
import 'package:adhkari/core/quran_providers.dart';
import 'package:adhkari/core/settings.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The plans of the user, the newest first.
final khatmasProvider = StreamProvider<List<Khatma>>(
  (ref) => ref.watch(databaseProvider).watchKhatmas(),
);

/// The family khatmas that the user organizes, the newest first.
final familyKhatmasProvider = StreamProvider<List<FamilyKhatma>>(
  (ref) => ref
      .watch(databaseProvider)
      .watchValue(familyKhatmasKey)
      .map(decodeFamilyKhatmas),
);

/// Loads the text of the Quran: watch it only where a khatma is shown.
final khatmaTextProvider = Provider<KhatmaText?>(
  (ref) => switch (ref.watch(quranProvider).value) {
    final quran? => KhatmaText.of(quran),
    null => null,
  },
);

/// The day of the app, which turns with the morning.
final khatmaDayProvider = Provider<String>(
  (ref) => ref.watch(settingsProvider).dayKeyAt(ref.watch(nowProvider)),
);

/// The part of today of [khatma], once the text is there.
KhatmaPart? watchTodayPart(WidgetRef ref, Khatma khatma) {
  final text = ref.watch(khatmaTextProvider);
  if (text == null) return null;
  return todayPart(
    text,
    khatma,
    day: ref.watch(khatmaDayProvider),
    secondsPerWord: ref.watch(settingsProvider).secondsPerWord,
  );
}

/// The plan of a part of a family khatma. A day of it that has passed gives a
/// week from [today].
KhatmasCompanion familyPlan(
  QuranText quran, {
  required String today,
  required String id,
  required String title,
  required int part,
  required int parts,
  required int fromJuz,
  required int toJuz,
  String? endDay,
}) {
  final (from, to) = juzVerses(quran, fromJuz, toJuz);
  final end = endDay == null
      ? addDays(today, 29)
      : endDay.compareTo(today) < 0
      ? addDays(today, 6)
      : endDay;
  return KhatmasCompanion.insert(
    name: title,
    startDay: today,
    endDay: Value(end),
    fromIndex: from,
    toIndex: to,
    shared: const Value(true),
    shareId: Value(id),
    part: Value(part),
    parts: Value(parts),
  );
}

/// The juz of the first and of the last verse of [khatma].
(int, int) juzOfKhatma(QuranText quran, Khatma khatma) => (
  quran.meta!.juzOf(quran.refAt(khatma.fromIndex)),
  quran.meta!.juzOf(quran.refAt(khatma.toIndex)),
);
