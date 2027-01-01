import 'dart:convert';
import 'dart:io';

import 'quran.dart';
import 'record.dart';

/// The texts of [path] by surah, in the order of the verses. Throws unless
/// every verse of [quran] has exactly one text, in its place.
List<List<String>> readTafsir(QuranText quran, [String path = Paths.tafsir]) =>
    tafsirBySurah(
      (jsonDecode(File(path).readAsStringSync()) as List).cast<Json>(),
      quran,
    );

List<List<String>> tafsirBySurah(List<Json> rows, QuranText quran) {
  final surahs = <List<String>>[];
  var index = 0;
  for (var surah = 1; surah <= 114; surah++) {
    final verses = <String>[];
    for (var aya = 1; aya <= quran.versesIn(surah); aya++, index++) {
      final row = index < rows.length ? rows[index] : null;
      final text = row?['translation'] as String?;
      if (row?['sura'] != surah || row?['aya'] != aya || text == null) {
        throw FormatException('Tafsir: expected $surah:$aya, found $row');
      }
      if (text.trim().isEmpty) {
        throw FormatException('Tafsir: $surah:$aya is empty');
      }
      verses.add(text);
    }
    surahs.add(verses);
  }
  if (index != rows.length) {
    throw FormatException('Tafsir: ${rows.length - index} rows too many');
  }
  return surahs;
}

/// One gzipped JSON list of texts for each surah, so that the app opens only
/// what is read. Returns the bytes written.
int writeTafsirAssets(List<List<String>> surahs, String folder) {
  final directory = Directory(folder);
  if (directory.existsSync()) directory.deleteSync(recursive: true);
  directory.createSync(recursive: true);
  var size = 0;
  for (final (i, verses) in surahs.indexed) {
    final bytes = GZipCodec(level: 9).encode(utf8.encode(jsonEncode(verses)));
    File('$folder/${i + 1}.json.gz').writeAsBytesSync(bytes);
    size += bytes.length;
  }
  return size;
}
