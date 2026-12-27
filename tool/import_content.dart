import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

import 'src/importer.dart';
import 'src/quran.dart';
import 'src/record.dart';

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
  final result = importSeenArabic(
    items: (jsonDecode(File(Paths.seenArabic).readAsStringSync()) as List)
        .cast<Json>(),
    rules: rules,
    quran: QuranText.load(),
    commit: seenArabic['version'] as String,
    previous: readRecords(),
  );
  writeRecords(result.records);
  File(Paths.todo).writeAsStringSync(buildTodo(result.records, rules));

  stdout.writeln('Imported ${result.records.length} records.');
  if (result.reopened.isNotEmpty) {
    stdout.writeln('Back to pending: ${result.reopened.join(', ')}');
  }
}
