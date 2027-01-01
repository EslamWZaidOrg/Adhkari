import 'package:adhkari/core/tafsir.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../tool/src/quran.dart';
import '../../tool/src/tafsir.dart';

class _Bundle extends CachingAssetBundle {
  final loaded = <String>[];
  bool broken = false;

  @override
  Future<ByteData> load(String key) {
    loaded.add(key);
    if (broken) return Future.error(StateError('no file'));
    return rootBundle.load(key);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final surahs = readTafsir(QuranText.load());

  test('gives the text of a verse, of a small and of a large surah', () async {
    final tafsir = Tafsir();
    for (final (s, a) in [(1, 1), (2, 255), (2, 286), (114, 6)]) {
      expect(await tafsir.of(s, a), surahs[s - 1][a - 1]);
    }
  });

  test('refuses a verse that does not exist', () {
    final tafsir = Tafsir();
    for (final (s, a) in [(0, 1), (115, 1), (1, 0), (1, 8)]) {
      expect(tafsir.of(s, a), throwsRangeError);
    }
  });

  test('reads a surah once and keeps only the last three', () async {
    final bundle = _Bundle();
    final tafsir = Tafsir(bundle: bundle);
    expect(bundle.loaded, isEmpty);
    for (final s in [110, 110, 111, 112, 110, 113, 111]) {
      await tafsir.of(s, 1);
    }
    expect(bundle.loaded, [
      for (final s in [110, 111, 112, 113, 111])
        'assets/content/tafsir/$s.json.gz',
    ]);
  });

  test('tries again after a failure', () async {
    final bundle = _Bundle()..broken = true;
    final tafsir = Tafsir(bundle: bundle);
    await expectLater(tafsir.of(1, 1), throwsStateError);
    bundle.broken = false;
    expect(await tafsir.of(1, 1), surahs[0][0]);
  });

  test('how long the first tafsir takes on this computer', () async {
    for (final s in [1, 2]) {
      final watch = Stopwatch()..start();
      await Tafsir(bundle: _Bundle()).of(s, 1);
      // ignore: avoid_print
      print('surah $s: ${watch.elapsedMicroseconds / 1000} ms');
    }
  });
}
