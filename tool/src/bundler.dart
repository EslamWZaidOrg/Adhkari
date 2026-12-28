import 'dart:convert';

import 'package:crypto/crypto.dart';

import 'quran.dart';
import 'record.dart';

const _appFields = [
  'id',
  'categories',
  'order',
  'text_before',
  'text',
  'quran_refs',
  'repeat',
  'virtue',
  'source_text',
  'grade',
  'grade_by',
  'vocabulary',
  'priority',
  'review_status',
];

/// Selects what ships in the app. Production gets approved records only and
/// refuses to build without any; development gets all but rejected ones.
Json buildBundle(
  List<Json> records, {
  required bool production,
  required QuranText quran,
}) {
  final kept = records
      .where(
        (r) => production
            ? r['review_status'] == ReviewStatus.approved
            : r['review_status'] != ReviewStatus.rejected,
      )
      .map(
        (r) => {
          for (final field in _appFields) field: r[field],
          'quran_refs': [
            for (final ref in (r['quran_refs'] as List).cast<Json>())
              {...ref, 'surah_name': quran.surahName(ref['surah'] as int)},
          ],
        },
      )
      .toList();
  if (production && kept.isEmpty) {
    throw StateError('No approved content. A production build is not allowed.');
  }
  return {
    'schema_version': 1,
    'content_version': sha256
        .convert(utf8.encode(jsonEncode(kept)))
        .toString()
        .substring(0, 8),
    'adhkar': kept,
  };
}
