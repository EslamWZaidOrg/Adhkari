import 'dart:io';

import 'src/quran.dart';
import 'src/record.dart';
import 'src/validator.dart';

/// Fails when content/adhkar.json breaks a content rule.
void main() {
  final records = readRecords();
  final errors = [
    if (records.isEmpty) '${Paths.adhkar} is missing or empty',
    ...validateRecords(records, QuranText.load()),
  ];
  if (errors.isNotEmpty) {
    errors.forEach(stderr.writeln);
    exit(1);
  }
  final approved = records
      .where((r) => r['review_status'] == ReviewStatus.approved)
      .length;
  final translations = records
      .map((r) => r['translation_en'] as Json?)
      .where((t) => t?['review_status'] == ReviewStatus.approved)
      .length;
  stdout.writeln(
    'Content is valid: ${records.length} records, $approved approved, '
    '$translations approved translations.',
  );
}
