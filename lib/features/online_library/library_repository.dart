import 'dart:convert';
import 'dart:typed_data';

import 'package:adhkari/core/library_api.dart';
import 'package:adhkari/core/library_cache.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The server and what the phone keeps of it.
class LibraryRepository {
  LibraryRepository(this.base, this.transport, this.cache);

  final Uri base;
  final LibraryTransport transport;
  final LibraryCache cache;

  LibraryPage? cachedPage(LibraryQuery query, {String? cursor}) => _cached(
    libraryPageUrl(base, query, cursor: cursor),
    (json) => parseLibraryPage(json, base),
  );

  Future<LibraryPage> page(LibraryQuery query, {String? cursor}) => _fetch(
    libraryPageUrl(base, query, cursor: cursor),
    (json) => parseLibraryPage(json, base),
  );

  LibraryItem? cachedItem(String id) =>
      _cached(libraryItemUrl(base, id), (json) => parseLibraryItem(json, base));

  Future<LibraryItem> item(String id) async {
    if (!isLibraryId(id)) {
      throw const LibraryException(LibraryProblem.notFound);
    }
    final url = libraryItemUrl(base, id);
    try {
      return await _fetch(url, (json) => parseLibraryItem(json, base));
    } on LibraryException catch (e) {
      // Taken back by the server: not shown from the phone either.
      if (e.problem == LibraryProblem.notFound) cache.remove('$url');
      rethrow;
    }
  }

  /// The picture, checked against what the server said about it.
  Future<Uint8List> image(LibraryImage image) async {
    final key = 'media:${image.sha256}';
    final kept = cache.read(key);
    if (kept != null) return kept;
    final response = await transport.get(image.url, maxBytes: libraryMaxImage);
    final bytes = response.body;
    if (bytes == null ||
        bytes.length != image.bytes ||
        '${sha256.convert(bytes)}' != image.sha256) {
      throw const LibraryException(LibraryProblem.server);
    }
    cache.write(key, bytes);
    return bytes;
  }

  T? _cached<T>(Uri url, T Function(String) parse) {
    final bytes = cache.read('$url');
    if (bytes == null) return null;
    try {
      return parse(utf8.decode(bytes));
    } on Exception {
      return null;
    }
  }

  /// Asks the server, with the tag of what is kept, and keeps a good answer.
  Future<T> _fetch<T>(Uri url, T Function(String) parse) async {
    final key = '$url';
    final kept = cache.read(key);
    final response = await transport.get(
      url,
      etag: kept == null ? null : cache.etag(key),
      maxBytes: libraryMaxJson,
    );
    final bytes = response.body ?? kept!;
    final String json;
    try {
      json = utf8.decode(bytes);
    } on FormatException {
      throw const LibraryException(LibraryProblem.server);
    }
    final value = parse(json);
    if (response.body != null) cache.write(key, bytes, etag: response.etag);
    return value;
  }
}

final libraryTransportProvider = Provider<LibraryTransport?>((ref) {
  final base = ref.watch(libraryBaseProvider);
  return base == null ? null : HttpLibraryTransport(base);
});

/// Null while the app has no library.
final libraryRepositoryProvider = FutureProvider<LibraryRepository?>((
  ref,
) async {
  final base = ref.watch(libraryBaseProvider);
  final transport = ref.watch(libraryTransportProvider);
  if (base == null || transport == null) return null;
  final cache = await ref.watch(libraryCacheProvider.future);
  return LibraryRepository(base, transport, cache);
}, retry: (_, _) => null);
