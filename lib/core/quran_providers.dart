/// The Quran and the place reached in it, for the screens.
library;

import 'dart:convert';

import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/quran.dart';
import 'package:adhkari/core/quran_search.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

QuranText _decode(Uint8List bytes) => decodeQuran(utf8.decode(bytes));

List<String> _lines(Uint8List bytes) => utf8.decode(bytes).split('\n');

/// Loaded when first asked for, away from the UI thread. Nothing at the start
/// of the app may watch it. Tests override it.
final quranProvider = FutureProvider<QuranText>((ref) async {
  final data = await rootBundle.load(quranAsset);
  return compute(_decode, Uint8List.sublistView(data));
});

/// The search, over the verses that the build folded.
final quranSearchProvider = FutureProvider<QuranSearch>((ref) async {
  final quran = await ref.watch(quranProvider.future);
  final data = await rootBundle.load(quranSearchAsset);
  final folded = await compute(_lines, Uint8List.sublistView(data));
  return QuranSearch(quran, folded: folded);
});

/// Where the user last read. The name of the surah is kept with it, so that the
/// home screen can say it without loading the Quran.
class QuranPlace {
  const QuranPlace(this.ref, this.surahName, {this.latinName});

  final VerseRef ref;
  final String surahName;
  final String? latinName;

  static const storageKey = 'quranPlace';

  /// Null for a damaged value.
  static QuranPlace? decode(String? stored) {
    if (stored == null) return null;
    try {
      return switch (jsonDecode(stored)) {
        {'surah': final int s, 'ayah': final int a, 'name': final String n} &&
            final json =>
          QuranPlace(VerseRef(s, a), n, latinName: json['latin'] as String?),
        _ => null,
      };
    } on FormatException {
      return null;
    }
  }

  String encode() => jsonEncode({
    'surah': ref.surah,
    'ayah': ref.ayah,
    'name': surahName,
    'latin': latinName,
  });
}

Future<void> saveQuranPlace(AppDatabase db, QuranPlace place) =>
    db.writeValue(QuranPlace.storageKey, place.encode());

/// Null until something was read.
final quranPlaceProvider = StreamProvider<QuranPlace?>(
  (ref) => ref
      .watch(databaseProvider)
      .watchValue(QuranPlace.storageKey)
      .map(QuranPlace.decode),
);

final quranBookmarksProvider = StreamProvider<List<QuranBookmark>>(
  (ref) => ref.watch(databaseProvider).watchQuranBookmarks(),
);
