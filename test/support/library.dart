import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:adhkari/core/library_api.dart';
import 'package:adhkari/core/library_cache.dart';
import 'package:adhkari/features/online_library/library_repository.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

const testLibrary = 'https://library.example.org';

/// One white dot.
final Uint8List dot = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8/5+hHgAHggJ/'
  'PchI7wAAAABJRU5ErkJggg==',
);

Map<String, Object?> imageJson(
  Uint8List bytes, {
  int width = 1080,
  int height = 1920,
  String base = testLibrary,
}) {
  final hash = '${sha256.convert(bytes)}';
  return {
    'url': '$base/media/$hash.png',
    'width': width,
    'height': height,
    'bytes': bytes.length,
    'sha256': hash,
  };
}

/// An item whose words are plain test words, never religious text.
Map<String, Object?> itemJson(
  String id, {
  String type = 'image',
  String? title,
  String source = 'test source',
  Map<String, Object?>? image,
  List<Object?>? body,
  String? category,
}) => {
  'id': id,
  'type': type,
  'category': category,
  'title': title ?? 'title $id',
  'summary': type == 'article' ? 'summary $id' : '',
  'source': source,
  'sourceUrl': null,
  'reviewedBy': '',
  'image': image ?? (type == 'image' ? imageJson(dot) : null),
  'thumb': null,
  'body': ?body,
  'pinned': false,
  'publishedAt': '2026-03-01T00:00:00Z',
};

String pageJson(
  List<Object?> items, {
  int schema = 1,
  String? next,
  List<Object?> categories = const [],
}) => jsonEncode({
  'schema': schema,
  'categories': categories,
  'items': items,
  'next': next,
});

/// A server in memory.
class FakeLibraryTransport implements LibraryTransport {
  /// The body by path and query, such as "/v1/library?type=image".
  final pages = <String, String>{};
  final media = <String, Uint8List>{};
  bool offline = false;

  /// Every message that was sent.
  final posted = <String>[];

  @override
  Future<void> post(Uri url, String json) async {
    if (offline) throw const LibraryException(LibraryProblem.offline);
    posted.add(json);
  }

  /// Every address that was asked for.
  final asked = <Uri>[];

  void publish(Uint8List bytes) =>
      media['/media/${sha256.convert(bytes)}.png'] = bytes;

  @override
  Future<LibraryResponse> get(
    Uri url, {
    String? etag,
    required int maxBytes,
  }) async {
    asked.add(url);
    if (offline) throw const LibraryException(LibraryProblem.offline);
    final path = url.hasQuery ? '${url.path}?${url.query}' : url.path;
    final body =
        media[path] ??
        switch (pages[path]) {
          final text? => utf8.encode(text),
          null => throw const LibraryException(LibraryProblem.notFound),
        };
    final tag = '"${sha256.convert(body)}"';
    return (body: tag == etag ? null : body, etag: tag);
  }
}

/// A library for one test: a server in memory and an empty folder.
class TestLibrary {
  TestLibrary() {
    addTearDown(() {
      if (folder.existsSync()) folder.deleteSync(recursive: true);
    });
    transport.publish(dot);
  }

  final transport = FakeLibraryTransport();
  final Directory folder = Directory.systemTemp.createTempSync('library');

  List<Override> get overrides => [
    libraryUrlProvider.overrideWithValue(testLibrary),
    libraryTransportProvider.overrideWithValue(transport),
    libraryDirProvider.overrideWith((ref) => folder),
  ];
}
