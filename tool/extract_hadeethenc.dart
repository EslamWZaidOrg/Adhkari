import 'dart:io';

import 'src/arabic.dart';
import 'src/csv.dart';
import 'src/record.dart';

/// Keeps only the HadeethEnc rows that resemble one of our adhkar, unmodified.
///
/// Usage: dart run tool/extract_hadeethenc.dart path/to/full.csv
void main(List<String> args) {
  final rows = decodeCsv(File(args.single).readAsStringSync());
  final headerIndex = rows.indexWhere((row) => row.first == 'id');
  final textColumn = rows[headerIndex].indexOf('hadith_text');
  final texts = [for (final r in readRecords()) r['text'] as String];

  final kept = rows
      .skip(headerIndex + 1)
      .where(
        (row) => texts.any((t) => phraseOverlap(t, row[textColumn]) >= 0.5),
      )
      .toList();
  File(Paths.hadeethEnc)
    ..parent.createSync(recursive: true)
    ..writeAsStringSync(encodeCsv([...rows.take(headerIndex + 1), ...kept]));
  stdout.writeln('Kept ${kept.length} of ${rows.length - headerIndex - 1}.');
}
