import 'dart:io';
import 'dart:math';

import 'package:adhkari/core/family_khatma.dart';
import 'package:adhkari/core/khatma_code.dart';
import 'package:adhkari/core/quran.dart';
import 'package:adhkari/core/wird_code.dart';
import 'package:flutter_test/flutter_test.dart';

const _invite = KhatmaPartCode(
  kind: KhatmaCodeKind.invite,
  id: 'AbCd_-12',
  part: 2,
  parts: 7,
  fromJuz: 6,
  toJuz: 10,
  title: 'بيت العيلة',
  name: 'أحمد',
  endDay: '2027-03-09',
);

void main() {
  test('a code reads back as it was written', () {
    for (final kind in KhatmaCodeKind.values) {
      final code = encodeKhatmaCode(
        KhatmaPartCode(
          kind: kind,
          id: _invite.id,
          part: 30,
          parts: 30,
          fromJuz: 30,
          toJuz: 30,
        ),
      )!;
      final read = decodeKhatmaCode(code) as KhatmaPartCode;
      expect((read.kind, read.part, read.endDay), (kind, 30, null));
    }
    final read =
        decodeKhatmaCode(encodeKhatmaCode(_invite)!) as KhatmaPartCode;
    expect(read.id, _invite.id);
    expect(read.title, _invite.title);
    expect(read.name, _invite.name);
    expect((read.fromJuz, read.toJuz), (6, 10));
    expect(read.endDay, '2027-03-09');
    expect(encodeKhatmaCode(_invite)!.length, lessThan(100));
  });

  test('values no khatma can have are not written', () {
    for (final (part, parts, from, to, id) in [
      (0, 7, 1, 2, _invite.id),
      (8, 7, 1, 2, _invite.id),
      (1, 31, 1, 2, _invite.id),
      (1, 7, 0, 2, _invite.id),
      (1, 7, 3, 2, _invite.id),
      (1, 7, 1, 31, _invite.id),
      (1, 7, 1, 2, 'short'),
    ]) {
      expect(
        encodeKhatmaCode(
          KhatmaPartCode(
            kind: KhatmaCodeKind.invite,
            id: id,
            part: part,
            parts: parts,
            fromJuz: from,
            toJuz: to,
          ),
        ),
        isNull,
      );
    }
  });

  test('a changed or cut code is refused and never throws', () {
    final code = encodeKhatmaCode(_invite)!;
    for (var i = 0; i < code.length; i++) {
      final other = code[i] == 'A' ? 'B' : 'A';
      final changed = code.replaceRange(i, i + 1, other);
      expect(decodeKhatmaCode(changed), isA<KhatmaCodeFailure>());
      expect(decodeKhatmaCode(code.substring(0, i)), isA<KhatmaCodeFailure>());
    }
    final random = Random(7);
    for (var i = 0; i < 2000; i++) {
      final text = String.fromCharCodes([
        for (var j = random.nextInt(80); j > 0; j--) 45 + random.nextInt(78),
      ]);
      decodeKhatmaCode(text);
    }
    expect(decodeKhatmaCode('A' * 500), isA<KhatmaCodeFailure>());
  });

  test('is found in a message, a link and by itself', () {
    final code = encodeKhatmaCode(_invite)!;
    for (final text in [
      'hello\nADHKARI-KHATMA:$code\nbye',
      'adhkari://khatma/$code',
      'https://adhkariapp.pages.dev/#k=$code',
      '  $code  ',
    ]) {
      expect(findKhatmaCode(text), isA<KhatmaPartCode>(), reason: text);
    }
    expect(findKhatmaCode('#k=broken'), isA<KhatmaCodeFailure>());
    expect(findKhatmaCode('nothing here'), isNull);
    expect(findKhatmaCode('x' * 30000), isNull);
  });

  test('a wird and a khatma do not pass for each other', () {
    final wird = encodeWirdCode([(id: 'hadith-1', times: 3)])!;
    expect(findKhatmaCode('ADHKARI-WIRD:$wird'), isNull);
    expect(findKhatmaCode(wird), isNull);
    // What an app from before the khatma says of the new code.
    final seen = findWirdCode('ADHKARI-KHATMA:${encodeKhatmaCode(_invite)}');
    expect(
      (seen as WirdCodeFailure).problem,
      WirdCodeProblem.newerVersion,
    );
  });

  test('the juz are divided whole and evenly', () {
    for (var people = 1; people <= 30; people++) {
      final parts = divideJuz(List.filled(people, ''));
      expect(parts.length, people);
      expect(parts.first.fromJuz, 1);
      expect(parts.last.toJuz, 30);
      final sizes = [for (final p in parts) p.toJuz - p.fromJuz + 1];
      expect(
        sizes.reduce(max) - sizes.reduce(min),
        lessThanOrEqualTo(1),
      );
      for (var i = 1; i < parts.length; i++) {
        expect(parts[i].fromJuz, parts[i - 1].toJuz + 1);
      }
    }
  });

  test('the verses of the juz join up', () {
    final quran = decodeQuran(File(quranAsset).readAsStringSync());
    var next = 0;
    for (var juz = 1; juz <= 30; juz++) {
      final (from, to) = juzVerses(quran, juz, juz);
      expect(from, next);
      next = to + 1;
    }
    expect(next, quran.length);
  });

  test('a family khatma is kept and read back, damage aside', () {
    final khatma = FamilyKhatma(
      id: newKhatmaId(Random(1)),
      title: 't',
      endDay: '2027-03-09',
      members: divideJuz(['a', 'b', 'c']),
    ).withDone(1, true);
    final back = FamilyKhatma.fromJson(khatma.toJson())!;
    expect(back.doneCount, 1);
    expect(back.memberOf(11), 1);
    expect(back.has(back.invite(1)), isTrue);
    expect(back.has(_invite), isFalse);
    expect(encodeKhatmaCode(back.invite(0, from: 'x')), isNotNull);
    expect(decodeFamilyKhatmas('[{"id":1},"x"]'), isEmpty);
    expect(decodeFamilyKhatmas('{'), isEmpty);
  });
}
