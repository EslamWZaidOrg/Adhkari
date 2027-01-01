import 'dart:io';

import 'src/bundler.dart';
import 'src/prayer_guide.dart';
import 'src/quran.dart';
import 'src/quran_bundle.dart';
import 'src/record.dart';
import 'src/tafsir.dart';
import 'src/validator.dart';

/// Writes assets/content/{dev,prod}/adhkar.json and the Quran asset. Gradle runs this before every
/// build, so an invalid or unapproved production build fails.
/// The owner's decision for the first release: ship the adhkar still waiting
/// for review too (docs/DECISIONS.md). Set to false to gate production again.
const _includeUnreviewed = true;

void main(List<String> args) {
  if (args.length != 1 || !{'dev', 'prod'}.contains(args.single)) {
    stderr.writeln('Usage: dart run tool/bundle_content.dart <dev|prod>');
    exit(64);
  }
  final flavor = args.single;
  writeQuranAsset();
  final output = File('assets/content/$flavor/adhkar.json');
  if (output.existsSync()) output.deleteSync();

  final records = readRecords();
  final quran = QuranText.load();
  final errors = validateRecords(records, quran);
  if (errors.isNotEmpty) {
    errors.forEach(stderr.writeln);
    exit(1);
  }
  try {
    final bundle = buildBundle(
      records,
      production: flavor == 'prod',
      quran: quran,
      includeUnreviewed: _includeUnreviewed,
    );
    writeJson(output.path, bundle);
    stdout.writeln('${(bundle['adhkar'] as List).length} records in $output');
    // The same for both flavors: a published text, copied unchanged.
    final size = writeTafsirAssets(readTafsir(quran), 'assets/content/tafsir');
    stdout.writeln('Tafsir: ${size ~/ 1024} KB');
    writePrayerGuideAsset(
      'assets/content/$flavor/prayer_guide.json',
      quran: quran,
      approvedOnly: flavor == 'prod' && !_includeUnreviewed,
    );
  } on FormatException catch (e) {
    stderr.writeln(e.message);
    exit(1);
  } on StateError catch (e) {
    stderr.writeln(e.message);
    exit(1);
  }
}
