import 'dart:io';

import 'src/importer.dart';
import 'src/record.dart';
import 'src/review.dart';
import 'src/translation.dart';

/// Applies a filled review sheet, of the adhkar or of their translations, to
/// content/adhkar.json.
///
/// Usage: dart run tool/import_review.dart path/to/filled.csv
void main(List<String> args) {
  if (args.length != 1) {
    stderr.writeln('Usage: dart run tool/import_review.dart <file.csv>');
    exit(64);
  }
  final String csv;
  try {
    csv = File(args.single).readAsStringSync();
  } on FileSystemException catch (e) {
    stderr.writeln('$e\nلو الملف محفوظ من Excel، احفظه بنوع "CSV UTF-8".');
    exit(1);
  }
  final records = readRecords();
  final apply = isTranslationSheet(csv) ? applyTranslationReview : applyReview;
  final result = apply(records: records, csv: csv, now: DateTime.now());
  writeRecords(records);
  File(Paths.todo).writeAsStringSync(buildTodo(records, readJson(Paths.rules)));

  stdout.writeln('Applied ${result.applied.length} decisions.');
  if (result.refused.isNotEmpty) {
    stderr.writeln('Refused ${result.refused.length} rows:');
    result.refused.forEach(stderr.writeln);
    exit(1);
  }
}
