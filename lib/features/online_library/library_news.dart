/// What was added to the online library since the user last saw it, for a
/// notification. The dashboard may tell of it by push; for what it did not, and
/// for a phone without push, the phone asks now and then (LibraryNewsJob.kt).
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/library_api.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/inbox/inbox_store.dart';
import 'package:adhkari/features/online_library/library_repository.dart';
import 'package:adhkari/features/reminders/notification_plan.dart';

const libraryNewsKey = 'libraryNews';

/// Older than this it is no longer news, as when a phone was off for long.
const libraryNewsAge = Duration(days: 7);

/// The newest moment of publishing the user knows of, for each kind, as the
/// server gave it. Pictures and articles are two lists on the screen.
typedef LibrarySeen = Map<LibraryKind, DateTime>;

/// Null when nothing was stored yet, or it is damaged.
LibrarySeen? parseLibrarySeen(String? stored) {
  if (stored == null) return null;
  try {
    final json = jsonDecode(stored);
    if (json is! Map) return null;
    return {
      for (final kind in LibraryKind.values)
        kind:
            DateTime.tryParse('${json[kind.name]}') ??
            DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
    };
  } on FormatException {
    return null;
  }
}

String encodeLibrarySeen(LibrarySeen seen) => jsonEncode({
  for (final MapEntry(:key, :value) in seen.entries)
    key.name: value.toUtc().toIso8601String(),
});

/// [seen] with everything in [items] known.
LibrarySeen withSeen(LibrarySeen? seen, Iterable<LibraryItem> items) {
  final result = {
    for (final kind in LibraryKind.values)
      kind: seen?[kind] ?? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
  };
  for (final item in items) {
    final at = item.publishedAt;
    if (at != null && at.isAfter(result[item.kind]!)) result[item.kind] = at;
  }
  return result;
}

/// The items published after [seen], newest first. The server keeps the first
/// moment of publishing, so hiding and showing an item again is no news.
List<LibraryItem> libraryNews(
  Iterable<LibraryItem> items,
  LibrarySeen seen,
  DateTime now,
) => [
  for (final item in items)
    if (item.publishedAt case final at?
        when at.isAfter(seen[item.kind]!) &&
            now.difference(at) < libraryNewsAge)
      item,
]..sort((a, b) => b.publishedAt!.compareTo(a.publishedAt!));

/// Remembers that the user has seen [items].
Future<void> markLibrarySeen(
  AppDatabase db,
  Iterable<LibraryItem> items,
) async {
  final stored = await db.readValue(libraryNewsKey);
  final next = encodeLibrarySeen(withSeen(parseLibrarySeen(stored), items));
  if (next != stored) await db.writeValue(libraryNewsKey, next);
}

/// Starts to count from [items] if nothing was counted yet, so that a new
/// phone is not told about what was there before it.
Future<void> startLibraryNews(
  AppDatabase db,
  Iterable<LibraryItem> items,
) async {
  if (parseLibrarySeen(await db.readValue(libraryNewsKey)) == null) {
    await markLibrarySeen(db, items);
  }
}

/// Asks the server once and hands what is new to [show], with the small picture
/// of the newest if it could be had. Asks nothing at night or when the user
/// does not want it.
Future<void> checkLibraryNews({
  required AppDatabase db,
  required AppSettings settings,
  required LibraryRepository repository,
  required DateTime now,
  required Future<void> Function(List<LibraryItem> news, Uint8List? picture)
  show,
  DateTime? pushedSince,
  Future<void> Function(List<LibraryItem> items)? listed,
}) async {
  if (settings.muted || !settings.libraryNews || isQuietTime(now)) return;
  final List<LibraryItem> items;
  try {
    items = (await repository.page((kind: null, category: null))).items;
  } on LibraryException {
    // Asked again next time.
    return;
  }
  await listed?.call(items);
  final seen = parseLibrarySeen(await db.readValue(libraryNewsKey));
  final news = seen == null
      ? const <LibraryItem>[]
      : [
          for (final item in libraryNews(items, seen, now))
            // What a push has told of is not said twice.
            if (!wasPushed(item.announced, pushedSince)) item,
        ];
  if (news.isNotEmpty) {
    Uint8List? picture;
    if (news.first.preview case final image?) {
      try {
        picture = await repository.image(image);
      } on LibraryException {
        // The words are enough.
      }
    }
    await show(news, picture);
  }
  // Only after it was shown: a failure above is tried again.
  await markLibrarySeen(db, items);
}
