import 'quran.dart';
import 'record.dart';
import 'translation.dart';

/// Returns every problem found. An empty list means the content is valid.
List<String> validateRecords(List<Json> records, QuranText quran) {
  final errors = <String>[];
  final ids = <Object?>{};
  for (final record in records) {
    final id = record['id'];
    void check(bool ok, String message) {
      if (!ok) errors.add('$id: $message');
    }

    bool filled(String key) => blankToNull(record[key] as String?) != null;

    check(id is String && id.isNotEmpty, 'missing id');
    check(ids.add(id), 'duplicate id');
    check(filled('text'), 'empty text');
    check((record['repeat'] as int? ?? 0) >= 1, 'repeat is less than 1');
    final categories = record['categories'] as List;
    check(
      categories.isNotEmpty && categories.every(allCategories.contains),
      'bad categories $categories',
    );
    final status = record['review_status'];
    check(ReviewStatus.all.contains(status), 'unknown status $status');

    if (isQuran(record)) {
      try {
        check(
          record['text'] == quran.textFor(record['quran_refs'] as List),
          'verse text differs from Tanzil',
        );
      } on FormatException catch (e) {
        errors.add('$id: ${e.message}');
      }
    }
    errors.addAll(validateTranslation(record).map((e) => '$id: $e'));
    if (status == ReviewStatus.approved) {
      check(filled('source_text'), 'approved without a source');
      check(filled('reviewed_by'), 'approved without a reviewer');
      check(filled('reviewed_at'), 'approved without a review date');
      if (!isQuran(record)) {
        check(
          filled('grade') && filled('grade_by'),
          'approved without a grade and its author',
        );
      }
      check(
        record['approval_hash'] == approvalHash(record),
        'changed after approval',
      );
    }
  }
  return errors;
}
