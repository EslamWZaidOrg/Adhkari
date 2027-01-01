import 'dart:convert';
import 'dart:io';

import 'src/quran.dart';
import 'src/record.dart';
import 'src/tafsir.dart';

/// Copies the number and the text of the tafsir of every verse, unmodified,
/// into one file. Their copy of the verses is left out: the app has Tanzil's.
///
/// Usage: dart run tool/extract_quranenc.dart path/to/folder
///
/// The folder holds 1.json to 114.json, from
/// https://quranenc.com/api/v1/translation/sura/arabic_moyassar/{surah}.
/// Afterwards update the version and sha256 in content/raw/sources.json and
/// the version in lib/core/tafsir.dart.
void main(List<String> args) {
  final [folder] = args;
  final rows = <Json>[];
  for (var surah = 1; surah <= 114; surah++) {
    final source = File('$folder/$surah.json').readAsStringSync();
    for (final row in (jsonDecode(source)['result'] as List).cast<Json>()) {
      final footnotes = row['footnotes'] as String?;
      if (footnotes != null && footnotes.isNotEmpty) {
        // They would have to be shown with the text.
        throw FormatException('Footnote at $surah:${row['aya']}');
      }
      rows.add({
        'sura': int.parse(row['sura'] as String),
        'aya': int.parse(row['aya'] as String),
        'translation': row['translation'] as String,
      });
    }
  }
  tafsirBySurah(rows, QuranText.load());
  File(Paths.tafsir)
    ..parent.createSync(recursive: true)
    ..writeAsStringSync('[\n${rows.map(jsonEncode).join(',\n')}\n]\n');
  stdout.writeln('${Paths.tafsir}: ${rows.length} verses');
}
