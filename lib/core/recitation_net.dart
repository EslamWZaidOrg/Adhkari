/// What listening asks of mp3quran.net: the times of the verses and the audio.
/// HTTPS to [recitationHosts] only, and every redirect is followed by hand so
/// that it is checked too.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:adhkari/core/recitation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum RecitationProblem {
  /// Nothing could be reached.
  offline,

  /// It answered with something unusable, or the file cannot be played.
  failed,

  /// The chosen reading does not have that surah.
  missing,
}

class RecitationException implements Exception {
  const RecitationException(this.problem);

  final RecitationProblem problem;

  @override
  String toString() => 'RecitationException(${problem.name})';
}

/// Tests replace it: none of them goes online.
abstract interface class RecitationTransport {
  /// The address of the file after its redirects, for the player of the phone.
  Future<Uri> resolve(Uri url);

  /// The size of the file in bytes.
  Future<int> size(Uri url);

  Future<String> text(Uri url);

  /// Writes the file into [part], going on from what is already there.
  /// [onBytes] says how much of [total] is there. Stops, without an error and
  /// without finishing, when [cancelled] says so.
  Future<void> download(
    Uri url,
    File part, {
    required void Function(int received, int total) onBytes,
    required bool Function() cancelled,
  });
}

class HttpRecitationTransport implements RecitationTransport {
  HttpRecitationTransport({this.timeout = const Duration(seconds: 20)});

  final Duration timeout;

  /// Says nothing about the phone or the person.
  static const userAgent = 'Adhkari/1';
  static const _maxRedirects = 3;
  static const _maxText = 1024 * 1024;

  Future<T> _run<T>(Future<T> Function(HttpClient client) work) async {
    final client = HttpClient()
      ..connectionTimeout = timeout
      ..userAgent = userAgent
      // A length must be the length of the file.
      ..autoUncompress = false;
    try {
      return await work(client);
    } on TimeoutException {
      throw const RecitationException(RecitationProblem.offline);
    } on FileSystemException {
      throw const RecitationException(RecitationProblem.failed);
    } on IOException {
      throw const RecitationException(RecitationProblem.offline);
    } finally {
      client.close(force: true);
    }
  }

  Future<(HttpClientResponse, Uri)> _open(
    HttpClient client,
    String method,
    Uri url, {
    int from = 0,
  }) async {
    var target = url;
    for (var hop = 0; hop <= _maxRedirects; hop++) {
      if (!isRecitationUrl(target)) break;
      final request = await client.openUrl(method, target).timeout(timeout);
      request.followRedirects = false;
      request.headers.set(HttpHeaders.acceptEncodingHeader, 'identity');
      if (from > 0) {
        request.headers.set(HttpHeaders.rangeHeader, 'bytes=$from-');
      }
      final response = await request.close().timeout(timeout);
      if (!const [301, 302, 303, 307, 308].contains(response.statusCode)) {
        return (response, target);
      }
      final location = response.headers.value(HttpHeaders.locationHeader);
      await response.drain<void>().timeout(timeout);
      if (location == null) break;
      target = target.resolve(location);
    }
    throw const RecitationException(RecitationProblem.failed);
  }

  Future<(HttpClientResponse, Uri)> _head(HttpClient client, Uri url) async {
    final (response, target) = await _open(client, 'HEAD', url);
    if (response.statusCode != HttpStatus.ok) {
      throw const RecitationException(RecitationProblem.failed);
    }
    return (response, target);
  }

  @override
  Future<Uri> resolve(Uri url) =>
      _run((client) async => (await _head(client, url)).$2);

  @override
  Future<int> size(Uri url) => _run((client) async {
    final length = (await _head(client, url)).$1.contentLength;
    if (length <= 0) {
      throw const RecitationException(RecitationProblem.failed);
    }
    return length;
  });

  @override
  Future<String> text(Uri url) => _run((client) async {
    final (response, _) = await _open(client, 'GET', url);
    if (response.statusCode != HttpStatus.ok) {
      throw const RecitationException(RecitationProblem.failed);
    }
    final body = <int>[];
    await for (final chunk in response.timeout(timeout)) {
      body.addAll(chunk);
      if (body.length > _maxText) {
        throw const RecitationException(RecitationProblem.failed);
      }
    }
    return utf8.decode(body, allowMalformed: true);
  });

  @override
  Future<void> download(
    Uri url,
    File part, {
    required void Function(int received, int total) onBytes,
    required bool Function() cancelled,
  }) => _run((client) async {
    part.parent.createSync(recursive: true);
    var have = part.existsSync() ? part.lengthSync() : 0;
    var (response, _) = await _open(client, 'GET', url, from: have);
    if (response.statusCode == HttpStatus.requestedRangeNotSatisfiable) {
      // What is there is not a start of this file.
      part.deleteSync();
      have = 0;
      (response, _) = await _open(client, 'GET', url);
    }
    final int total;
    if (response.statusCode == HttpStatus.partialContent) {
      final range = RegExp(r'^bytes (\d+)-\d+/(\d+)$').firstMatch(
        response.headers.value(HttpHeaders.contentRangeHeader) ?? '',
      );
      if (range == null || int.parse(range[1]!) != have) {
        throw const RecitationException(RecitationProblem.failed);
      }
      total = int.parse(range[2]!);
    } else if (response.statusCode == HttpStatus.ok) {
      // From the start, whatever was asked.
      have = 0;
      total = response.contentLength;
    } else {
      throw const RecitationException(RecitationProblem.failed);
    }
    if (total <= 0) throw const RecitationException(RecitationProblem.failed);
    final sink = part.openWrite(
      mode: have > 0 ? FileMode.append : FileMode.write,
    );
    try {
      await for (final chunk in response.timeout(timeout)) {
        if (cancelled()) return;
        sink.add(chunk);
        have += chunk.length;
        onBytes(have, total);
        // So that a slow disk does not fill the memory.
        await sink.flush();
      }
    } finally {
      await sink.close();
    }
    if (have != total) {
      throw const RecitationException(RecitationProblem.offline);
    }
  });
}

final recitationTransportProvider = Provider<RecitationTransport>(
  (ref) => HttpRecitationTransport(),
);
