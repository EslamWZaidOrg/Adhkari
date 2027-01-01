import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Where the tafsir comes from and which version of it this is. Their terms ask
/// for both wherever it is shown; a test compares the version with
/// content/raw/sources.json.
const tafsirSite = 'QuranEnc.com';
const tafsirVersion = '1.0.1';

/// A surah of fewer compressed bytes is read at once: starting an isolate for
/// it would take longer.
const _isolateAbove = 16 * 1024;

List<String> _decode(Uint8List bytes) =>
    (jsonDecode(utf8.decode(gzip.decode(bytes))) as List).cast<String>();

/// Reads the tafsir one surah at a time, from the files that
/// tool/bundle_content.dart writes. Nothing is loaded before it is asked for.
class Tafsir {
  Tafsir({AssetBundle? bundle}) : _bundle = bundle ?? rootBundle;

  final AssetBundle _bundle;

  /// The surahs read last, the oldest first.
  final _surahs = <int, Future<List<String>>>{};
  static const _kept = 3;

  /// The tafsir of one verse, exactly as published.
  Future<String> of(int surah, int ayah) async {
    RangeError.checkValueInInterval(surah, 1, 114, 'surah');
    final verses = await _surah(surah);
    RangeError.checkValueInInterval(ayah, 1, verses.length, 'ayah');
    return verses[ayah - 1];
  }

  Future<List<String>> _surah(int surah) {
    final kept = _surahs.remove(surah);
    if (kept != null) return _surahs[surah] = kept;
    if (_surahs.length >= _kept) _surahs.remove(_surahs.keys.first);
    final loading = _load(surah);
    _surahs[surah] = loading;
    // A failure is not kept, so that the next time tries again.
    loading.then<void>(
      (_) {},
      onError: (Object _) {
        _surahs.remove(surah);
      },
    );
    return loading;
  }

  Future<List<String>> _load(int surah) async {
    final data = await _bundle.load('assets/content/tafsir/$surah.json.gz');
    final bytes = data.buffer.asUint8List(
      data.offsetInBytes,
      data.lengthInBytes,
    );
    return bytes.length < _isolateAbove
        ? _decode(bytes)
        : Isolate.run(() => _decode(bytes));
  }
}

final tafsirProvider = Provider<Tafsir>((ref) => Tafsir());
