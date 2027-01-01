import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:adhkari/features/stats/popular.dart';
import 'package:adhkari/core/clock.dart';
import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/library_api.dart';
import 'package:adhkari/features/inbox/inbox_store.dart';
import 'package:adhkari/features/online_library/library_news.dart';
import 'package:adhkari/features/online_library/library_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// News are asked for at every start and return, but not more often than this.
const libraryHomeInterval = Duration(minutes: 1);

/// The newest, for the row of the home screen. It never shows an error there.
typedef LibraryHome = ({List<LibraryItem> items, bool loading});

class LibraryHomeNotifier extends Notifier<LibraryHome> {
  static const LibraryQuery query = (kind: null, category: null);

  bool _busy = false;

  /// The last try of this run, so that a failing one is not repeated at once.
  DateTime? _tried;

  @override
  LibraryHome build() => (items: const [], loading: false);

  /// A forced check that came while another was running.
  bool _again = false;

  /// Shows what the phone has, then asks the server when it is time, or at
  /// once with [force].
  Future<void> check({bool force = false}) async {
    if (_busy) {
      _again = _again || force;
      return;
    }
    _busy = true;
    try {
      final repository = await ref.read(libraryRepositoryProvider.future);
      if (repository == null || !ref.mounted) return;
      final kept = repository.cachedPage(query);
      final items = kept?.items ?? const <LibraryItem>[];
      final now = ref.read(clockProvider)();
      bool recent(DateTime? time) =>
          time != null &&
          !now.isBefore(time) &&
          now.difference(time) < libraryHomeInterval;
      final wait =
          !force &&
          (recent(_tried) ||
              (kept != null && recent(repository.cache.homeChecked)));
      state = (items: items, loading: !wait && kept == null);
      if (wait) return;
      _tried = now;
      try {
        final page = await repository.page(query);
        repository.cache.homeChecked = now;
        final db = ref.read(databaseProvider);
        // Before the counting starts, so that a new phone gets no old lines.
        await storeAnnounced(db, page.items, now);
        await startLibraryNews(db, page.items);
        ref.invalidate(popularProvider);
        if (ref.mounted) state = (items: page.items, loading: false);
      } on LibraryException {
        if (ref.mounted) state = (items: items, loading: false);
      }
    } finally {
      _busy = false;
    }
    if (_again && ref.mounted) {
      _again = false;
      await check(force: true);
    }
  }
}

/// Raised when an open list of the library should be asked for again.
final libraryStaleProvider = NotifierProvider<LibraryStale, int>(
  LibraryStale.new,
);

class LibraryStale extends Notifier<int> {
  @override
  int build() => 0;

  void mark() => state++;
}

final libraryHomeProvider = NotifierProvider<LibraryHomeNotifier, LibraryHome>(
  LibraryHomeNotifier.new,
);

/// One list of the library screen.
class LibraryFeed {
  const LibraryFeed({
    this.items = const [],
    this.categories = const [],
    this.next,
    this.loading = true,
    this.loadingMore = false,
    this.problem,
  });

  final List<LibraryItem> items;
  final List<LibraryCategory> categories;

  /// Where the list goes on, or null at its end.
  final String? next;
  final bool loading;
  final bool loadingMore;

  /// Why the last request failed. What is shown then comes from the phone.
  final LibraryProblem? problem;

  LibraryFeed copyWith({
    List<LibraryItem>? items,
    bool? loading,
    bool? loadingMore,
    LibraryProblem? problem,
  }) => LibraryFeed(
    items: items ?? this.items,
    categories: categories,
    next: next,
    loading: loading ?? this.loading,
    loadingMore: loadingMore ?? this.loadingMore,
    problem: problem,
  );
}

class LibraryFeedNotifier extends Notifier<LibraryFeed> {
  LibraryFeedNotifier(this.query);

  final LibraryQuery query;

  /// Raised by each reload, so that an older answer is dropped.
  int _round = 0;

  @override
  LibraryFeed build() {
    // Not under a long list, whose place the reader would lose.
    ref.listen(libraryStaleProvider, (_, _) {
      if (state.items.length <= 24) unawaited(refresh());
    });
    scheduleMicrotask(refresh);
    return const LibraryFeed();
  }

  Future<void> refresh() async {
    if (!ref.mounted) return;
    final round = ++_round;
    final repository = await ref.read(libraryRepositoryProvider.future);
    if (repository == null || !ref.mounted || round != _round) return;
    final kept = repository.cachedPage(query);
    if (state.items.isEmpty && kept != null) state = _of(kept, loading: true);
    // A page asked for before this reload is dropped, so it is not waited for.
    state = state.copyWith(
      loading: true,
      loadingMore: false,
      problem: state.problem,
    );
    try {
      final page = await repository.page(query);
      if (!ref.mounted || round != _round) return;
      state = _of(page);
      // On the screen now, so no notification has to tell of it.
      if (query.category == null) {
        await markLibrarySeen(ref.read(databaseProvider), page.items);
      }
    } on LibraryException catch (e) {
      if (ref.mounted && round == _round) {
        state = state.copyWith(loading: false, problem: e.problem);
      }
    }
  }

  Future<void> loadMore() async {
    final cursor = state.next;
    if (cursor == null || state.loading || state.loadingMore) return;
    final round = _round;
    state = state.copyWith(loadingMore: true);
    final repository = await ref.read(libraryRepositoryProvider.future);
    if (repository == null || !ref.mounted || round != _round) return;
    LibraryPage? page;
    LibraryProblem? problem;
    try {
      page = await repository.page(query, cursor: cursor);
    } on LibraryException catch (e) {
      problem = e.problem;
      page = repository.cachedPage(query, cursor: cursor);
    }
    if (!ref.mounted || round != _round) return;
    if (page == null) {
      state = state.copyWith(loadingMore: false, problem: problem);
      return;
    }
    // The list may have moved on the server while it was being read.
    final seen = {for (final item in state.items) item.id};
    state = LibraryFeed(
      items: [
        ...state.items,
        for (final item in page.items)
          if (seen.add(item.id)) item,
      ],
      categories: state.categories,
      next: page.next == cursor ? null : page.next,
      loading: false,
      problem: problem,
    );
  }

  LibraryFeed _of(LibraryPage page, {bool loading = false}) => LibraryFeed(
    items: page.items,
    categories: page.categories,
    next: page.next,
    loading: loading,
  );
}

final libraryFeedProvider = NotifierProvider.autoDispose
    .family<LibraryFeedNotifier, LibraryFeed, LibraryQuery>(
      LibraryFeedNotifier.new,
    );

/// The bytes of a picture, or null while there is no getting it.
final libraryImageProvider = FutureProvider.autoDispose
    .family<Uint8List?, LibraryImage>((ref, image) async {
      try {
        final repository = await ref.watch(libraryRepositoryProvider.future);
        return await repository?.image(image);
      } on LibraryException {
        return null;
      }
    }, retry: (_, _) => null);

/// An item with its body: fresh from the server, or as the phone kept it.
final libraryItemProvider = FutureProvider.autoDispose
    .family<LibraryItem, String>((ref, id) async {
      final repository = await ref.watch(libraryRepositoryProvider.future);
      if (repository == null) {
        throw const LibraryException(LibraryProblem.notFound);
      }
      try {
        return await repository.item(id);
      } on LibraryException catch (e) {
        final kept = e.problem == LibraryProblem.notFound
            ? null
            : repository.cachedItem(id);
        if (kept == null) rethrow;
        return kept;
      }
    }, retry: (_, _) => null);

/// What the server finds for some words, in every section.
final librarySearchProvider = FutureProvider.autoDispose
    .family<List<LibraryItem>, String>((ref, words) async {
      final transport = ref.watch(libraryTransportProvider);
      final base = ref.watch(libraryBaseProvider);
      if (transport == null || base == null) return const [];
      final response = await transport.get(
        librarySearchUrl(base, words),
        maxBytes: libraryMaxJson,
      );
      return parseLibraryPage(utf8.decode(response.body!), base).items;
    }, retry: (_, _) => null);
