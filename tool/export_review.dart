import 'dart:convert';
import 'dart:io';

import 'src/csv.dart';
import 'src/hadeethenc.dart';
import 'src/record.dart';
import 'src/review.dart';
import 'src/translation.dart';

/// Writes the review sheet for a non-technical reviewer (UTF-8 with BOM).
void main() {
  final items = (jsonDecode(File(Paths.seenArabic).readAsStringSync()) as List)
      .cast<Json>();
  final records = readRecords();
  final csv = buildReviewCsv(
    records: records,
    rules: withHadithFlags(
      readJson(Paths.rules),
      readJson(Paths.hadithSelection),
    ),
    hadithByOrder: {
      for (final item in items)
        '${item['order']}': item['hadith_text'] as String? ?? '',
    },
    hadeethEnc: rowsAsMaps(
      decodeCsv(File(Paths.hadeethEnc).readAsStringSync()),
      'id',
    ),
  );
  File(Paths.reviewCsv)
    ..parent.createSync(recursive: true)
    ..writeAsStringSync(csv);
  File(Paths.translationCsv).writeAsStringSync(buildTranslationCsv(records));
  stdout.writeln(
    'Wrote ${records.length} rows to ${Paths.reviewCsv}, and the '
    'translations to ${Paths.translationCsv}',
  );
}
