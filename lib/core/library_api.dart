// The only part of the app that goes online: the library, and the anonymous
// totals. It talks to one server, with no cookies, ids or device data. The
// contract is described in docs/SERVER.md.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The server of the library, without a slash at its end. Where the
/// provider gives null the app has no library at all: no section, no screen and
/// no request.
const String libraryUrl = 'https://adhkari-library.adhkari-app.workers.dev';

/// For trials: `--dart-define=LIBRARY_URL=https://...`.
const _definedUrl = String.fromEnvironment('LIBRARY_URL');

/// The address in use, for the work that runs without the providers.
const libraryAddress = _definedUrl == '' ? libraryUrl : _definedUrl;

final libraryUrlProvider = Provider<String?>((_) => libraryAddress);

/// The address the requests go to, or null when there is no usable one.
final libraryBaseProvider = Provider<Uri?>(
  (ref) => libraryBaseOf(ref.watch(libraryUrlProvider)),
);

/// The hosts of this machine, for trials of a debug build.
const _localHosts = {'localhost', '127.0.0.1', '10.0.2.2'};

/// [url] as an address the library may talk to: https, or in a debug build
/// plain http to this machine.
Uri? libraryBaseOf(String? url, {bool debug = kDebugMode}) {
  if (url == null) return null;
  final uri = Uri.tryParse(url.replaceFirst(RegExp(r'/+$'), ''));
  if (uri == null || uri.host.isEmpty || uri.userInfo.isNotEmpty) return null;
  if (uri.hasQuery || uri.hasFragment) return null;
  final allowed =
      uri.scheme == 'https' ||
      (debug && uri.scheme == 'http' && _localHosts.contains(uri.host));
  return allowed ? uri : null;
}

/// Whether [url] is on the server of [base]: nothing else is ever asked.
bool isLibraryUrl(Uri base, Uri url) =>
    url.scheme == base.scheme &&
    url.host == base.host &&
    url.port == base.port &&
    url.userInfo.isEmpty;

/// The version of the contract that this app understands.
const librarySchema = 1;
const libraryMaxJson = 2 * 1024 * 1024;
const libraryMaxImage = 5 * 1024 * 1024;

enum LibraryProblem {
  /// The server could not be reached.
  offline,

  /// It answered with something unusable.
  server,

  /// The item is not there any more.
  notFound,

  /// The server speaks a newer version of the contract.
  tooOld,
}

class LibraryException implements Exception {
  const LibraryException(this.problem);

  final LibraryProblem problem;

  @override
  String toString() => 'LibraryException(${problem.name})';
}

enum LibraryKind { image, article }

/// A picture on the server. Two are the same picture when their hash is.
@immutable
class LibraryImage {
  const LibraryImage({
    required this.url,
    required this.width,
    required this.height,
    required this.bytes,
    required this.sha256,
  });

  final Uri url;
  final int width;
  final int height;
  final int bytes;
  final String sha256;

  double get aspect => width / height;

  @override
  bool operator ==(Object other) =>
      other is LibraryImage && other.sha256 == sha256 && other.url == url;

  @override
  int get hashCode => Object.hash(sha256, url);
}

enum LibraryBlockKind { heading, paragraph, quote, listItem }

class LibraryBlock {
  const LibraryBlock(this.kind, this.text, {this.source});

  final LibraryBlockKind kind;
  final String text;
  final String? source;
}

typedef PushedNews = ({String id, String text, DateTime at, bool one});

PushedNews? _announced(Object? json) {
  if (json is! Map) return null;
  final id = json['id'];
  final text = _text(json['text']);
  final at = DateTime.tryParse(_text(json['at']));
  if (id is! String || !isLibraryId(id) || text.isEmpty || at == null) {
    return null;
  }
  return (id: id, text: text, at: at.toUtc(), one: json['one'] == true);
}

/// A picture or an article. Every text is shown exactly as the server sent it.
class LibraryItem {
  const LibraryItem({
    required this.id,
    required this.kind,
    required this.title,
    this.category,
    this.summary = '',
    this.source = '',
    this.sourceUrl,
    this.reviewedBy = '',
    this.image,
    this.thumb,
    this.body = const [],
    this.pinned = false,
    this.publishedAt,
    this.announced,
  });

  final String id;
  final LibraryKind kind;
  final String? category;
  final String title;
  final String summary;
  final String source;
  final Uri? sourceUrl;
  final String reviewedBy;
  final LibraryImage? image;
  final LibraryImage? thumb;
  final List<LibraryBlock> body;
  final bool pinned;
  final DateTime? publishedAt;

  /// The push that told of it; [one] when it told of nothing else.
  final PushedNews? announced;

  /// The small picture for a list.
  LibraryImage? get preview => thumb ?? image;
}

class LibraryCategory {
  const LibraryCategory({
    required this.id,
    required this.nameAr,
    required this.nameEn,
  });

  final String id;
  final String nameAr;
  final String nameEn;

  String name(String language) =>
      language == 'ar' || nameEn.isEmpty ? nameAr : nameEn;
}

class LibraryPage {
  const LibraryPage({
    this.categories = const [],
    this.items = const [],
    this.next,
  });

  final List<LibraryCategory> categories;
  final List<LibraryItem> items;
  final String? next;
}

/// What a list asks for.
typedef LibraryQuery = ({LibraryKind? kind, String? category});

Uri libraryPageUrl(Uri base, LibraryQuery query, {String? cursor}) {
  final parameters = {
    'type': ?query.kind?.name,
    'category': ?query.category,
    'cursor': ?cursor,
  };
  return base.replace(
    path: '${base.path}/v1/library',
    queryParameters: parameters.isEmpty ? null : parameters,
  );
}

/// The server takes the first words of a very long search.
Uri librarySearchUrl(Uri base, String words) => base.replace(
  path: '${base.path}/v1/library',
  queryParameters: {'q': String.fromCharCodes(words.runes.take(60))},
);

Uri libraryItemUrl(Uri base, String id) =>
    base.replace(path: '${base.path}/v1/items/$id');

/// Ids go into addresses, so only plain ones are accepted.
final _id = RegExp(r'^[A-Za-z0-9_-]{1,80}$');
final _hash = RegExp(r'^[0-9a-f]{64}$');

bool isLibraryId(String id) => _id.hasMatch(id);

Map<String, dynamic> _envelope(String json) {
  final Object? data;
  try {
    data = jsonDecode(json);
  } on FormatException {
    throw const LibraryException(LibraryProblem.server);
  }
  if (data is! Map<String, dynamic>) {
    throw const LibraryException(LibraryProblem.server);
  }
  final schema = data['schema'];
  if (schema is! int) throw const LibraryException(LibraryProblem.server);
  if (schema > librarySchema) {
    throw const LibraryException(LibraryProblem.tooOld);
  }
  return data;
}

/// Reads a list. A damaged item is left out; the rest stays.
LibraryPage parseLibraryPage(String json, Uri base) {
  final data = _envelope(json);
  final items = data['items'];
  if (items is! List) throw const LibraryException(LibraryProblem.server);
  final categories = data['categories'];
  final next = data['next'];
  return LibraryPage(
    categories: [
      if (categories is List)
        for (final c in categories) ?_category(c),
    ],
    items: [for (final item in items) ?_item(item, base)],
    next: next is String && next.isNotEmpty ? next : null,
  );
}

LibraryItem parseLibraryItem(String json, Uri base) =>
    _item(_envelope(json)['item'], base) ??
    (throw const LibraryException(LibraryProblem.server));

String _text(Object? value) => value is String ? value : '';

LibraryCategory? _category(Object? json) {
  if (json is! Map) return null;
  final id = json['id'];
  final nameAr = _text(json['nameAr']);
  if (id is! String || !isLibraryId(id) || nameAr.isEmpty) return null;
  return LibraryCategory(id: id, nameAr: nameAr, nameEn: _text(json['nameEn']));
}

LibraryItem? _item(Object? json, Uri base) {
  if (json is! Map) return null;
  final id = json['id'];
  final kind = LibraryKind.values.asNameMap()[json['type']];
  final title = _text(json['title']);
  if (id is! String || !isLibraryId(id) || kind == null || title.isEmpty) {
    return null;
  }
  final image = _image(json['image'], base);
  if (kind == LibraryKind.image && image == null) return null;
  final category = json['category'];
  final body = json['body'];
  final link = Uri.tryParse(_text(json['sourceUrl']));
  return LibraryItem(
    id: id,
    kind: kind,
    title: title,
    category: category is String && category.isNotEmpty ? category : null,
    summary: _text(json['summary']),
    source: _text(json['source']),
    sourceUrl: link != null && link.scheme == 'https' && link.host.isNotEmpty
        ? link
        : null,
    reviewedBy: _text(json['reviewedBy']),
    image: image,
    thumb: _image(json['thumb'], base),
    body: [
      if (body is List)
        for (final block in body) ?_block(block),
    ],
    pinned: json['pinned'] == true,
    publishedAt: DateTime.tryParse(_text(json['publishedAt'])),
    announced: _announced(json['announced']),
  );
}

LibraryBlock? _block(Object? json) {
  if (json is! Map) return null;
  final text = _text(json['text']);
  if (text.isEmpty) return null;
  final source = _text(json['source']);
  return LibraryBlock(
    switch (json['t']) {
      'h' => LibraryBlockKind.heading,
      'quote' => LibraryBlockKind.quote,
      'li' => LibraryBlockKind.listItem,
      _ => LibraryBlockKind.paragraph,
    },
    text,
    source: source.isEmpty ? null : source,
  );
}

LibraryImage? _image(Object? json, Uri base) {
  if (json is! Map) return null;
  final url = Uri.tryParse(_text(json['url']));
  final width = json['width'];
  final height = json['height'];
  final bytes = json['bytes'];
  final sha256 = _text(json['sha256']).toLowerCase();
  if (url == null || !isLibraryUrl(base, url) || !_hash.hasMatch(sha256)) {
    return null;
  }
  if (width is! int || height is! int || bytes is! int) return null;
  if (width < 1 || height < 1 || width > 8192 || height > 8192) return null;
  if (bytes < 1 || bytes > libraryMaxImage) return null;
  return LibraryImage(
    url: url,
    width: width,
    height: height,
    bytes: bytes,
    sha256: sha256,
  );
}

/// An answer of the server. [body] is null when what the app has still holds.
typedef LibraryResponse = ({Uint8List? body, String? etag});

/// How the app reaches the server. Tests replace it.
abstract interface class LibraryTransport {
  /// Throws a [LibraryException].
  Future<LibraryResponse> get(Uri url, {String? etag, required int maxBytes});

  /// Sends the anonymous totals. Throws a [LibraryException].
  Future<void> post(Uri url, String json);
}

/// What the owner tells every copy of the app. It takes no parameter: the
/// server cannot know who asks.
Uri appUrl(Uri base) => base.replace(path: '${base.path}/v1/app');

/// Where the totals go, and where the most shared are read.
Uri countUrl(Uri base) => base.replace(path: '${base.path}/v1/count');
Uri popularUrl(Uri base) => base.replace(path: '${base.path}/v1/popular');

/// The ids of what was shared most, the most first. Empty when the answer is
/// not what is expected.
List<String> parsePopular(String json) {
  try {
    final data = jsonDecode(json);
    if (data is! Map || data['schema'] != librarySchema) return const [];
    final id = RegExp(r'^[A-Za-z0-9:_-]{1,80}$');
    return [
      if (data['items'] case final List<Object?> items)
        for (final item in items.take(20))
          if (item case {'id': final String value} when id.hasMatch(value))
            value,
    ];
  } on FormatException {
    return const [];
  }
}

/// GET requests to the server of [base] and to nowhere else.
class HttpLibraryTransport implements LibraryTransport {
  HttpLibraryTransport(this.base, {this.timeout = const Duration(seconds: 15)});

  final Uri base;

  /// For connecting, for the answer and for each wait between its pieces.
  final Duration timeout;

  /// Says nothing about the phone or the person.
  static const userAgent = 'Adhkari-library/1';
  static const _maxRedirects = 3;

  @override
  Future<LibraryResponse> get(
    Uri url, {
    String? etag,
    required int maxBytes,
  }) async {
    final client = HttpClient()
      ..connectionTimeout = timeout
      ..userAgent = userAgent;
    // A proxy of the machine cannot reach this machine for a trial.
    if (_localHosts.contains(base.host)) client.findProxy = (_) => 'DIRECT';
    try {
      var target = url;
      for (var hop = 0; hop <= _maxRedirects; hop++) {
        if (!isLibraryUrl(base, target)) break;
        final request = await client.getUrl(target).timeout(timeout);
        request.followRedirects = false;
        if (etag != null) {
          request.headers.set(HttpHeaders.ifNoneMatchHeader, etag);
        }
        final response = await request.close().timeout(timeout);
        final status = response.statusCode;
        if (const [301, 302, 303, 307, 308].contains(status)) {
          final location = response.headers.value(HttpHeaders.locationHeader);
          if (location == null) break;
          target = target.resolve(location);
          continue;
        }
        if (status == HttpStatus.notModified && etag != null) {
          return (body: null, etag: etag);
        }
        if (status == HttpStatus.notFound) {
          throw const LibraryException(LibraryProblem.notFound);
        }
        if (status != HttpStatus.ok || response.contentLength > maxBytes) break;
        final body = BytesBuilder(copy: false);
        await for (final chunk in response.timeout(timeout)) {
          body.add(chunk);
          if (body.length > maxBytes) {
            throw const LibraryException(LibraryProblem.server);
          }
        }
        return (
          body: body.takeBytes(),
          etag: response.headers.value(HttpHeaders.etagHeader),
        );
      }
      throw const LibraryException(LibraryProblem.server);
    } on TimeoutException {
      throw const LibraryException(LibraryProblem.offline);
    } on IOException {
      throw const LibraryException(LibraryProblem.offline);
    } finally {
      client.close(force: true);
    }
  }

  /// Sends [json]. Nothing is followed and no answer is read but its status.
  @override
  Future<void> post(Uri url, String json) async {
    if (!isLibraryUrl(base, url)) {
      throw const LibraryException(LibraryProblem.server);
    }
    final client = HttpClient()
      ..connectionTimeout = timeout
      ..userAgent = userAgent;
    if (_localHosts.contains(base.host)) client.findProxy = (_) => 'DIRECT';
    try {
      final request = await client.postUrl(url).timeout(timeout);
      request.followRedirects = false;
      request.headers.contentType = ContentType.json;
      request.add(utf8.encode(json));
      final response = await request.close().timeout(timeout);
      await response.drain<void>().timeout(timeout);
      if (response.statusCode ~/ 100 != 2) {
        throw const LibraryException(LibraryProblem.server);
      }
    } on TimeoutException {
      throw const LibraryException(LibraryProblem.offline);
    } on IOException {
      throw const LibraryException(LibraryProblem.offline);
    } finally {
      client.close(force: true);
    }
  }
}
