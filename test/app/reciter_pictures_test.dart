import 'dart:io';

import 'package:adhkari/core/recitation.dart';
import 'package:adhkari/features/listen/reciter_avatar.dart';
import 'package:adhkari/features/listen/reciter_credits_screen.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every bundled picture has its licence and its reciter', () {
    final credits = parsePictureCredits(
      File(reciterSourcesAsset).readAsStringSync(),
    );
    final files = {
      for (final file in Directory('assets/reciters').listSync())
        if (file.path.endsWith('.webp'))
          int.parse(file.uri.pathSegments.last.split('.').first),
    };
    final readings = ReadingCatalog.parse(
      File(recitationCatalogAsset).readAsStringSync(),
    ).readings;
    expect(files, bundledReciterPictures);
    expect({for (final c in credits) c.reciter}, files);
    expect(credits, hasLength(files.length));
    for (final c in credits) {
      expect(c.license.trim(), isNotEmpty, reason: '${c.reciter}');
      // A licence that asks for credit is linked.
      if (c.license.startsWith('CC')) {
        expect(c.licenseUrl, startsWith('https://'), reason: '${c.reciter}');
      }
      expect(c.author.trim(), isNotEmpty);
      expect(c.page, startsWith('https://commons.wikimedia.org/'));
      expect(
        readings.any((r) => r.reciter == c.reciter),
        isTrue,
        reason: '${c.reciter}',
      );
    }
  });
}
