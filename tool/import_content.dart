import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

import 'src/csv.dart';
import 'src/importer.dart';
import 'src/owner_file.dart';
import 'src/quran.dart';
import 'src/record.dart';
import 'src/translation.dart';

/// Reads content/raw/ and writes content/adhkar.json. Safe to run again:
/// earlier review decisions are kept while their source is unchanged.
void main() {
  final manifest = readJson(Paths.manifest);
  for (final source in (manifest['sources'] as List).cast<Json>()) {
    final path = source['file'] as String;
    final actual = sha256.convert(File(path).readAsBytesSync()).toString();
    if (actual != source['sha256']) {
      stderr.writeln('$path does not match its sha256 in ${Paths.manifest}');
      exit(1);
    }
  }
  final seenArabic = (manifest['sources'] as List).cast<Json>().firstWhere(
    (s) => s['file'] == Paths.seenArabic,
  );
  final rules = readJson(Paths.rules);
  final quran = QuranText.load();
  final base = importSeenArabic(
    items: (jsonDecode(File(Paths.seenArabic).readAsStringSync()) as List)
        .cast<Json>(),
    rules: rules,
    quran: quran,
    commit: seenArabic['version'] as String,
    previous: readRecords(),
  );
  final result = _importOwnerFile(manifest, quran, base);
  final reopenedTranslations = importEnglish(
    records: result.records,
    items: (jsonDecode(
      File(Paths.seenArabicEnglish).readAsStringSync(),
    ) as List).cast<Json>(),
  );
  writeRecords(result.records);
  File(Paths.todo).writeAsStringSync(buildTodo(result.records, rules));

  stdout.writeln('Imported ${result.records.length} records.');
  if (result.reopened.isNotEmpty) {
    stdout.writeln('Back to pending: ${result.reopened.join(', ')}');
  }
  if (reopenedTranslations.isNotEmpty) {
    stdout.writeln(
      'Translations back to pending: ${reopenedTranslations.join(', ')}',
    );
  }
}

/// Adds the file with sleep, waking and after-prayer adhkar when it exists.
ImportResult _importOwnerFile(
  Json manifest,
  QuranText quran,
  ImportResult base,
) {
  final file = File(Paths.ownerFile);
  if (!file.existsSync()) return base;
  final sources = (manifest['sources'] as List).cast<Json>();
  if (!sources.any((s) => s['file'] == Paths.ownerFile)) {
    stderr.writeln(
      'Add ${Paths.ownerFile} to ${Paths.manifest} with its origin, license '
      'and sha256: ${sha256.convert(file.readAsBytesSync())}',
    );
    exit(1);
  }
  final added = importOwnerFile(
    csv: decodeCsv(file.readAsStringSync()),
    quran: quran,
    previous: base.records,
  );
  return ImportResult(added.records, [...base.reopened, ...added.reopened]);
}
