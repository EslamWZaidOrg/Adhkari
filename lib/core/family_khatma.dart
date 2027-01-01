/// A family khatma as its organizer keeps it: who reads which juz, and who has
/// finished. It stays on the phone. Pure, so that it can be tested.
library;

import 'dart:convert';
import 'dart:math';

import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/khatma_code.dart';
import 'package:adhkari/core/quran.dart';
import 'package:adhkari/core/wird_code.dart';

const familyKhatmasKey = 'familyKhatmas';

class FamilyMember {
  const FamilyMember({
    required this.fromJuz,
    required this.toJuz,
    this.name = '',
    this.done = false,
  });

  /// Empty for a part that has no name yet.
  final String name;
  final int fromJuz;
  final int toJuz;
  final bool done;

  FamilyMember copyWith({bool? done}) => FamilyMember(
    name: name,
    fromJuz: fromJuz,
    toJuz: toJuz,
    done: done ?? this.done,
  );
}

class FamilyKhatma {
  const FamilyKhatma({
    required this.id,
    required this.members,
    this.title = '',
    this.endDay,
  });

  /// As in [KhatmaPartCode.id].
  final String id;
  final String title;
  final String? endDay;

  /// The parts in order: part `n` is `members[n - 1]`.
  final List<FamilyMember> members;

  int get doneCount => members.where((m) => m.done).length;

  /// The index of the member who has juz [juz].
  int memberOf(int juz) =>
      members.indexWhere((m) => m.fromJuz <= juz && juz <= m.toJuz);

  KhatmaPartCode invite(int index, {String from = ''}) =>
      _code(KhatmaCodeKind.invite, index, from);

  KhatmaPartCode _code(KhatmaCodeKind kind, int index, String name) =>
      KhatmaPartCode(
        kind: kind,
        id: id,
        part: index + 1,
        parts: members.length,
        fromJuz: members[index].fromJuz,
        toJuz: members[index].toJuz,
        title: title,
        name: name,
        endDay: endDay,
      );

  /// Whether [code] speaks of a part of this khatma as it is divided.
  bool has(KhatmaPartCode code) =>
      code.id == id &&
      code.parts == members.length &&
      code.fromJuz == members[code.part - 1].fromJuz &&
      code.toJuz == members[code.part - 1].toJuz;

  FamilyKhatma withDone(int index, bool done) => FamilyKhatma(
    id: id,
    title: title,
    endDay: endDay,
    members: [
      for (final (i, m) in members.indexed)
        i == index ? m.copyWith(done: done) : m,
    ],
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'end': endDay,
    'members': [
      for (final m in members)
        {'name': m.name, 'from': m.fromJuz, 'to': m.toJuz, 'done': m.done},
    ],
  };

  /// Null for a damaged value.
  static FamilyKhatma? fromJson(Object? json) {
    if (json
        case {
          'id': final String id,
          'title': final String title,
          'members': final List<Object?> members,
        }
        when members.isNotEmpty && members.length <= juzCount) {
      final read = <FamilyMember>[];
      for (final member in members) {
        if (member
            case {
              'name': final String name,
              'from': final int from,
              'to': final int to,
              'done': final bool done,
            }
            when from >= 1 && from <= to && to <= juzCount) {
          read.add(
            FamilyMember(name: name, fromJuz: from, toJuz: to, done: done),
          );
        } else {
          return null;
        }
      }
      return FamilyKhatma(
        id: id,
        title: title,
        endDay: json['end'] is String ? json['end'] as String : null,
        members: read,
      );
    }
    return null;
  }
}

/// The 30 juz among the [names], one run each, as even as can be: the first
/// ones take the juz that is left over.
List<FamilyMember> divideJuz(List<String> names) {
  assert(names.isNotEmpty && names.length <= juzCount);
  final each = juzCount ~/ names.length;
  final over = juzCount % names.length;
  var from = 1;
  return [
    for (final (i, name) in names.indexed)
      FamilyMember(
        name: cleanWirdName(name),
        fromJuz: from,
        toJuz: (from += each + (i < over ? 1 : 0)) - 1,
      ),
  ];
}

/// A new id for a khatma, by chance.
String newKhatmaId([Random? random]) {
  final source = random ?? Random.secure();
  return base64Url.encode([for (var i = 0; i < 6; i++) source.nextInt(256)]);
}

/// The first and the last verse of the juz [fromJuz] to [toJuz].
(int, int) juzVerses(QuranText quran, int fromJuz, int toJuz) {
  final starts = quran.meta!.juzStarts;
  return (
    quran.indexOf(starts[fromJuz - 1]),
    toJuz >= starts.length
        ? quran.length - 1
        : quran.indexOf(starts[toJuz]) - 1,
  );
}

List<FamilyKhatma> decodeFamilyKhatmas(String? stored) {
  if (stored == null) return const [];
  try {
    return switch (jsonDecode(stored)) {
      final List<Object?> list => [
        for (final item in list) ?FamilyKhatma.fromJson(item),
      ],
      _ => const [],
    };
  } on FormatException {
    return const [];
  }
}

Future<List<FamilyKhatma>> readFamilyKhatmas(AppDatabase db) async =>
    decodeFamilyKhatmas(await db.readValue(familyKhatmasKey));

/// Changes the stored list, the newest first, in one step.
Future<void> changeFamilyKhatmas(
  AppDatabase db,
  List<FamilyKhatma> Function(List<FamilyKhatma>) edit,
) => db.transaction(() async {
  final after = edit(await readFamilyKhatmas(db));
  await db.writeValue(
    familyKhatmasKey,
    jsonEncode([for (final k in after) k.toJson()]),
  );
});
