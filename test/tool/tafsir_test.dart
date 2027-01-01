import 'dart:convert';
import 'dart:io';

import 'package:adhkari/core/tafsir.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../tool/src/quran.dart';
import '../../tool/src/record.dart';
import '../../tool/src/tafsir.dart';

void main() {
  final quran = QuranText.load();
  final rows = (jsonDecode(File(Paths.tafsir).readAsStringSync()) as List)
      .cast<Json>();

  test('every verse of Tanzil has exactly one text, in order', () {
    final order = <(int, int)>[];
    var surah = 0;
    for (final m in RegExp(
      r'<sura index="(\d+)"|<aya index="(\d+)"',
    ).allMatches(File(Paths.tanzil).readAsStringSync())) {
      if (m[1] != null) {
        surah = int.parse(m[1]!);
      } else {
        order.add((surah, int.parse(m[2]!)));
      }
    }
    expect(order, hasLength(6236));
    expect([for (final r in rows) (r['sura'], r['aya'])], order);
    final surahs = readTafsir(quran);
    expect(surahs, hasLength(114));
    expect(surahs.expand((s) => s), [for (final r in rows) r['translation']]);
  });

  test('a missing, moved, doubled or empty text is refused', () {
    for (final broken in [
      rows.sublist(1),
      rows.sublist(0, rows.length - 1),
      [rows[1], rows[0], ...rows.skip(2)],
      [...rows, rows.last],
      [
        {...rows.first, 'translation': ' '},
        ...rows.skip(1),
      ],
    ]) {
      expect(() => tafsirBySurah(broken, quran), throwsFormatException);
    }
  });

  test('the file and the version are the recorded ones', () {
    final source = (readJson(Paths.manifest)['sources'] as List)
        .cast<Json>()
        .singleWhere((s) => s['file'] == Paths.tafsir);
    expect(
      sha256.convert(File(Paths.tafsir).readAsBytesSync()).toString(),
      source['sha256'],
    );
    expect(source['version'], startsWith('V$tafsirVersion '));
  });

  test('the assets hold the same texts', () {
    final folder = Directory.systemTemp.createTempSync('tafsir');
    addTearDown(() => folder.deleteSync(recursive: true));
    final surahs = readTafsir(quran);
    final size = writeTafsirAssets(surahs, folder.path);
    expect(size, lessThan(700 * 1024));
    for (var s = 1; s <= 114; s++) {
      final bytes = File('${folder.path}/$s.json.gz').readAsBytesSync();
      expect(jsonDecode(utf8.decode(gzip.decode(bytes))), surahs[s - 1]);
    }
  });
}
