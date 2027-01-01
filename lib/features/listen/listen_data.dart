/// The list of readings, the user's choices and whether listening is on.
library;

import 'dart:convert';

import 'package:adhkari/features/remote/remote_app.dart';
import 'package:adhkari/features/remote/remote_state.dart';
import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/recitation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The switch for all of listening. The control panel of the server drives it.
final recitationsEnabledProvider = Provider<bool>(
  (ref) => ref.watch(remoteSwitchProvider(RemoteFeature.recitations)).on,
);

/// Read without `loadString`, which decodes a large asset on another isolate.
final recitationCatalogProvider = FutureProvider<ReadingCatalog>((ref) async {
  final data = await rootBundle.load(recitationCatalogAsset);
  return ReadingCatalog.parse(utf8.decode(Uint8List.sublistView(data)));
});

const recitationSpeeds = [0.75, 1.0, 1.25, 1.5];

class RecitationPrefs {
  const RecitationPrefs({
    this.reading,
    this.favorites = const {},
    this.speed = 1,
    this.continueNext = true,
  });

  /// A damaged value gives the defaults.
  factory RecitationPrefs.decode(String? stored) {
    const defaults = RecitationPrefs();
    if (stored == null) return defaults;
    final Object? json;
    try {
      json = jsonDecode(stored);
    } on FormatException {
      return defaults;
    }
    if (json is! Map) return defaults;
    final favorites = json['favorites'];
    return RecitationPrefs(
      reading: switch (json['reading']) {
        final int id => id,
        _ => null,
      },
      favorites: favorites is List
          ? favorites.whereType<int>().toSet()
          : defaults.favorites,
      speed: switch (json['speed']) {
        final num s when recitationSpeeds.contains(s) => s.toDouble(),
        _ => defaults.speed,
      },
      continueNext: switch (json['next']) {
        final bool next => next,
        _ => defaults.continueNext,
      },
    );
  }

  static const storageKey = 'recitationPrefs';

  /// The last chosen reading.
  final int? reading;
  final Set<int> favorites;
  final double speed;

  /// Whether the next surah follows.
  final bool continueNext;

  RecitationPrefs copyWith({
    int? reading,
    Set<int>? favorites,
    double? speed,
    bool? continueNext,
  }) => RecitationPrefs(
    reading: reading ?? this.reading,
    favorites: favorites ?? this.favorites,
    speed: speed ?? this.speed,
    continueNext: continueNext ?? this.continueNext,
  );

  String encode() => jsonEncode({
    'reading': reading,
    'favorites': favorites.toList(),
    'speed': speed,
    'next': continueNext,
  });
}

final recitationPrefsProvider = StreamProvider<RecitationPrefs>(
  (ref) => ref
      .watch(databaseProvider)
      .watchValue(RecitationPrefs.storageKey)
      .map(RecitationPrefs.decode),
);

Future<RecitationPrefs> readRecitationPrefs(AppDatabase db) async =>
    RecitationPrefs.decode(await db.readValue(RecitationPrefs.storageKey));

/// Reads, changes and writes, so that one choice never undoes another.
Future<void> changeRecitationPrefs(
  AppDatabase db,
  RecitationPrefs Function(RecitationPrefs) change,
) => db.transaction(
  () async => db.writeValue(
    RecitationPrefs.storageKey,
    change(await readRecitationPrefs(db)).encode(),
  ),
);
