import 'dart:convert';

import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/library_api.dart';
import 'package:adhkari/features/online_library/library_repository.dart';
import 'package:adhkari/features/stats/usage_counts.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The ids of what people share most, as last heard. Empty without a library.
final popularProvider = FutureProvider<List<String>>((ref) async {
  final transport = ref.watch(libraryTransportProvider);
  final base = ref.watch(libraryBaseProvider);
  if (transport == null || base == null) return const [];
  return fetchPopular(ref.watch(databaseProvider), transport, base);
}, retry: (_, _) => null);

/// What the owner set for the card of the most shared, beside the counted
/// [ids]. The hidden ones are already left out by the server.
class PopularBoard {
  const PopularBoard({
    this.ids = const [],
    this.pinned = const [],
    this.titleAr,
    this.titleEn,
  });

  /// What was really shared most, the most first.
  final List<String> ids;

  /// The owner's picks, in his order. [title] comes with library items only.
  /// One that is not in [ids] was not counted, and must not be called shared.
  final List<({String id, String? title})> pinned;

  /// The owner's title of the card, if he wrote one.
  final String? titleAr;
  final String? titleEn;
}

PopularBoard parsePopularBoard(String json) {
  final ids = parsePopular(json);
  try {
    final data = jsonDecode(json);
    if (data is! Map || data['schema'] != librarySchema) {
      return const PopularBoard();
    }
    final id = RegExp(r'^[A-Za-z0-9:_-]{1,80}$');
    String? words(Object? value) =>
        value is String && value.isNotEmpty && value.length <= 120
        ? value
        : null;
    final title = data['title'];
    return PopularBoard(
      ids: ids,
      pinned: [
        if (data['pinned'] case final List<Object?> list)
          for (final entry in list.take(10))
            if (entry case {'id': final String value} when id.hasMatch(value))
              (id: value, title: words((entry as Map)['title'])),
      ],
      titleAr: title is Map ? words(title['ar']) : null,
      titleEn: title is Map ? words(title['en']) : null,
    );
  } on FormatException {
    return const PopularBoard();
  }
}

/// As [popularProvider], with the owner's picks and title.
final popularBoardProvider = FutureProvider<PopularBoard>((ref) async {
  await ref.watch(popularProvider.future);
  final kept = await ref.watch(databaseProvider).readValue(popularKey);
  return parsePopularBoard(kept ?? '');
}, retry: (_, _) => null);
