/// The order in which suggestions come: shuffled, nothing twice until all were
/// seen, and a supplication of the Quran every third time while there are some
/// left. Pure, so that it can be tested.
library;

import 'dart:convert';

import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/suggestions/suggestion_pool.dart';

const _quranEvery = 3;

/// FNV-1a: the same on every run and every version of Dart, unlike hashCode.
int stableHash(String text) {
  var hash = 0x811c9dc5;
  for (final unit in text.codeUnits) {
    hash = ((hash ^ unit) * 0x01000193) & 0xffffffff;
  }
  // Spreads the last characters over the whole number.
  hash ^= hash >> 16;
  hash = (hash * 0x45d9f3b) & 0xffffffff;
  return hash ^ (hash >> 16);
}

class Rotation {
  const Rotation({
    required this.seed,
    this.cycle = 0,
    this.seen = const {},
    this.current,
  });

  /// Null when [stored] is missing or damaged.
  static Rotation? parse(String? stored) {
    if (stored == null) return null;
    try {
      final json = jsonDecode(stored) as Map<String, dynamic>;
      return Rotation(
        seed: json['seed'] as int,
        cycle: json['cycle'] as int,
        seen: {...(json['seen'] as List).cast<String>()},
        current: json['current'] as String?,
      );
    } on Object {
      return null;
    }
  }

  /// Fixed once, so that every phone has an order of its own.
  final int seed;

  /// How many times the whole pool was seen.
  final int cycle;

  /// The ids shown in this cycle. Ids are kept rather than a position, so that
  /// added and removed content does not upset the order.
  final Set<String> seen;
  final String? current;

  String encode() => jsonEncode({
    'seed': seed,
    'cycle': cycle,
    'seen': [...seen],
    'current': current,
  });

  /// Moves on to the next record of [pool].
  Rotation next(List<Dhikr> pool) {
    if (pool.isEmpty) return Rotation(seed: seed, cycle: cycle);
    var round = cycle;
    var kept = {
      for (final d in pool)
        if (seen.contains(d.id)) d.id,
    };
    var unseen = [
      for (final d in pool)
        if (!kept.contains(d.id)) d,
    ];
    if (unseen.isEmpty) {
      round++;
      kept = {};
      // A new round does not open with the text that closed the last one.
      unseen = [
        for (final d in pool)
          if (pool.length == 1 || d.id != current) d,
      ];
    }
    final picked = _pick(pool, unseen, kept.length, round);
    return Rotation(
      seed: seed,
      cycle: round,
      seen: {...kept, picked.id},
      current: picked.id,
    );
  }

  Dhikr _pick(List<Dhikr> pool, List<Dhikr> unseen, int slot, int cycle) {
    final byType = {
      for (final type in SuggestionType.values)
        type: [
          for (final d in unseen)
            if (suggestionTypeOf(d) == type) d,
        ],
    };
    var type = SuggestionType.quranDua;
    final others = [
      for (final t in SuggestionType.values)
        if (t != SuggestionType.quranDua && byType[t]!.isNotEmpty) t,
    ];
    if (byType[type]!.isEmpty ||
        (slot % _quranEvery != 0 && others.isNotEmpty)) {
      // The type that has the largest part of its records left, so that the
      // types run out together.
      double left(SuggestionType t) =>
          byType[t]!.length /
          pool.where((d) => suggestionTypeOf(d) == t).length;
      type = others.reduce((a, b) => left(b) > left(a) ? b : a);
    }
    int rank(Dhikr d) => stableHash('$seed:$cycle:${d.id}');
    return byType[type]!.reduce((a, b) => rank(b) < rank(a) ? b : a);
  }
}

/// The whole of [pool] in the order of the first round of [seed].
List<Dhikr> rotationOrder(List<Dhikr> pool, int seed) {
  final byId = {for (final d in pool) d.id: d};
  var rotation = Rotation(seed: seed);
  return [
    for (var i = 0; i < pool.length; i++)
      byId[(rotation = rotation.next(pool)).current]!,
  ];
}
