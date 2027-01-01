import 'dart:io';

import 'record.dart';

/// Read-only access to the Tanzil Uthmani text. Verses are returned verbatim.
class QuranText {
  QuranText._(this._verses, this._names);

  factory QuranText.parse(String xml) {
    if (xml.contains('&')) {
      throw const FormatException('Unexpected XML entity in the Tanzil file');
    }
    final verses = <(int, int), String>{};
    final names = <int, String>{};
    var surah = 0;
    final pattern = RegExp(
      r'<sura index="(\d+)" name="([^"]*)"|<aya index="(\d+)" text="([^"]*)"',
    );
    for (final match in pattern.allMatches(xml)) {
      if (match[1] != null) {
        surah = int.parse(match[1]!);
        names[surah] = match[2]!;
      } else {
        verses[(surah, int.parse(match[3]!))] = match[4]!;
      }
    }
    return QuranText._(verses, names);
  }

  factory QuranText.load([String path = Paths.tanzil]) {
    final quran = QuranText.parse(File(path).readAsStringSync());
    if (quran._verses.length != 6236) {
      throw FormatException(
        'Expected 6236 verses, got ${quran._verses.length}',
      );
    }
    return quran;
  }

  final Map<(int, int), String> _verses;
  final Map<int, String> _names;

  String surahName(int surah) => _names[surah]!;

  int versesIn(int surah) => _verses.keys.where((k) => k.$1 == surah).length;

  /// One verse per line. Throws if a reference does not exist.
  String textFor(List<dynamic> refs) {
    final lines = <String>[];
    for (final ref in refs.cast<Json>()) {
      final from = ref['from'] as int;
      final to = ref['to'] as int;
      if (to < from) throw FormatException('Bad verse range: $ref');
      for (var aya = from; aya <= to; aya++) {
        final verse = _verses[(ref['surah'] as int, aya)];
        if (verse == null) throw FormatException('No such verse: $ref');
        lines.add(verse);
      }
    }
    return lines.join('\n');
  }
}
