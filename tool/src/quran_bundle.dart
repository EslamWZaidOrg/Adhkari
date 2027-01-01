import 'dart:io';

import 'package:adhkari/core/arabic_text.dart';
import 'package:adhkari/core/quran.dart';

const _text = 'content/raw/tanzil/quran-uthmani.xml';
const _data = 'content/raw/tanzil/quran-data.xml';

/// The copyright block at the head of the Tanzil text.
String tanzilNotice(String xml) {
  final block = RegExp('<!--(.*?)-->', dotAll: true).firstMatch(xml)?[1];
  if (block == null || !block.contains('Tanzil Project')) {
    throw const FormatException('The Tanzil notice is missing');
  }
  return [
    for (final line in block.split('\n'))
      line.replaceFirst(RegExp(r'^#=*\s?'), '').trimRight(),
  ].where((line) => line.isNotEmpty).join('\n');
}

/// The text with its metadata, when that file is there. Throws unless it has
/// every surah and verse.
QuranText readTanzil({String text = _text, String data = _data}) {
  final surahs = parseTanzilText(File(text).readAsStringSync());
  final quran = File(data).existsSync()
      ? withTanzilData(surahs, File(data).readAsStringSync())
      : QuranText(surahs);
  if (quran.surahs.length != surahCount || quran.length != verseCount) {
    throw FormatException(
      'Expected $surahCount surahs and $verseCount verses, got '
      '${quran.surahs.length} and ${quran.length}',
    );
  }
  return quran;
}

/// The folded verses that search reads, so that a phone need not fold them.
/// They are no copy of the text to be read: letters are dropped and merged.
String encodeQuranSearch(QuranText quran) =>
    foldUthmaniLines([for (final s in quran.surahs) ...s.verses]).join('\n');

/// Writes [quranAsset] and [quranSearchAsset], the same for both flavors and
/// both platforms.
void writeQuranAsset() {
  final quran = readTanzil();
  _write(
    quranAsset,
    encodeQuran(quran, notice: tanzilNotice(File(_text).readAsStringSync())),
  );
  _write(quranSearchAsset, encodeQuranSearch(quran));
}

void _write(String path, String content) {
  final output = File(path);
  // Gradle runs this for each flavor: leave an asset that is up to date alone.
  if (output.existsSync() && output.readAsStringSync() == content) return;
  output.parent.createSync(recursive: true);
  output.writeAsStringSync(content);
}
