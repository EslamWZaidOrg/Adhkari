import 'dart:io';

import 'src/arabic.dart';
import 'src/csv.dart';
import 'src/hadeethenc.dart';
import 'src/prayer_guide.dart';
import 'src/record.dart';

/// Copies the rows we need out of the full HadeethEnc files, unmodified.
///
/// Usage: dart run tool/extract_hadeethenc.dart path/to/ar.csv path/to/en.csv
///
/// The files come from https://hadeethenc.com/ar/browse/download/ar/csv and
/// https://hadeethenc.com/en/browse/download/en/csv. Afterwards update the
/// version and sha256 in content/raw/sources.json.
void main(List<String> args) {
  final [arabicPath, englishPath] = args;
  final arabic = decodeCsv(File(arabicPath).readAsStringSync());
  final english = decodeCsv(File(englishPath).readAsStringSync());
  final selected = {
    ...selectedHadiths(readJson(Paths.hadithSelection)),
    ...guideHadiths(readJson(guideSelection)),
  };

  // Hadiths that resemble our morning and evening adhkar, for the reviewer.
  final textColumn = arabic
      .firstWhere((row) => row.first == 'id')
      .indexOf('hadith_text');
  final texts = [
    for (final r in readRecords())
      // Records without a hadith from the morning and evening dataset.
      if (r['hadith'] == null && (r['origin'] as Map)['dataset'] != 'Tanzil')
        r['text'] as String,
  ];
  _write(
    Paths.hadeethEnc,
    arabic,
    (row) => texts.any((t) => phraseOverlap(t, row[textColumn]) >= 0.5),
  );
  _write(Paths.hadithArabic, arabic, (row) => selected.contains(row.first));
  _write(Paths.hadithEnglish, english, (row) => selected.contains(row.first));
}

void _write(
  String path,
  List<List<String>> rows,
  bool Function(List<String>) keep,
) {
  final header = rows.indexWhere((row) => row.first == 'id') + 1;
  final kept = rows.skip(header).where(keep).toList();
  File(path)
    ..parent.createSync(recursive: true)
    ..writeAsStringSync(encodeCsv([...rows.take(header), ...kept]));
  stdout.writeln('$path: ${kept.length} of ${rows.length - header}');
}
