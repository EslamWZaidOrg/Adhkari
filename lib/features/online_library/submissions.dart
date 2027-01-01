// What the user sends to the owner: words or a picture for the library, and
// reports of an item. No account and no identifier goes with it; the phone
// alone remembers what it sent. The contract is described in docs/SERVER.md.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:adhkari/core/clock.dart';
import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/library_api.dart';
import 'package:adhkari/features/online_library/library_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The limits of the server (server/src/submissions.ts).
const submitMaxTitle = 80;
const submitMaxText = 3000;
const submitMaxCaption = 500;
const submitMaxSource = 500;
const submitMaxName = 40;
const submitMaxNote = 300;
const submitMaxPicture = 1500000;

enum SubmitKind { hadith, dua, saying }

enum ReportReason {
  wrongText('wrong_text'),
  wrongSource('wrong_source'),
  offensive('offensive'),
  rights('rights'),
  other('other');

  const ReportReason(this.wire);

  final String wire;
}

enum SubmitProblem { offline, tooMany, full, off, picture, server }

class SubmitException implements Exception {
  const SubmitException(this.problem);

  final SubmitProblem problem;

  @override
  String toString() => 'SubmitException(${problem.name})';
}

Uri submissionsUrl(Uri base) =>
    base.replace(path: '${base.path}/v1/submissions');

/// Sends to the library. Tests replace it.
abstract interface class SubmissionSender {
  /// The id the server gave. [picture] is a JPEG or PNG without metadata.
  /// Throws a [SubmitException].
  Future<String> send(Map<String, Object?> fields, {Uint8List? picture});
}

class HttpSubmissionSender implements SubmissionSender {
  HttpSubmissionSender(this.base, {this.timeout = const Duration(seconds: 40)});

  final Uri base;
  final Duration timeout;

  @override
  Future<String> send(Map<String, Object?> fields, {Uint8List? picture}) async {
    final client = HttpClient()
      ..connectionTimeout = timeout
      ..userAgent = 'Adhkari-library/1';
    if (const {'localhost', '127.0.0.1', '10.0.2.2'}.contains(base.host)) {
      client.findProxy = (_) => 'DIRECT';
    }
    try {
      final request = await client
          .postUrl(submissionsUrl(base))
          .timeout(timeout);
      request.followRedirects = false;
      // The server takes nothing without it.
      request.headers.set('X-Adhkari', '1');
      if (picture == null) {
        request.headers.contentType = ContentType.json;
        request.add(utf8.encode(jsonEncode(fields)));
      } else {
        final boundary = 'adhkari-${Random.secure().nextInt(1 << 32)}';
        request.headers.set(
          HttpHeaders.contentTypeHeader,
          'multipart/form-data; boundary=$boundary',
        );
        request.add(multipartBody(boundary, jsonEncode(fields), picture));
      }
      final response = await request.close().timeout(timeout);
      final body = await utf8.decoder.bind(response).join().timeout(timeout);
      return parseSubmitAnswer(response.statusCode, body);
    } on TimeoutException {
      throw const SubmitException(SubmitProblem.offline);
    } on IOException {
      throw const SubmitException(SubmitProblem.offline);
    } on FormatException {
      throw const SubmitException(SubmitProblem.server);
    } finally {
      client.close(force: true);
    }
  }
}

/// The words in "fields" and the file in "picture", as the server reads them.
Uint8List multipartBody(String boundary, String fields, Uint8List picture) {
  final type = picture.length > 1 && picture[0] == 0x89 ? 'png' : 'jpeg';
  final out = BytesBuilder();
  out.add(
    utf8.encode(
      '--$boundary\r\n'
      'Content-Disposition: form-data; name="fields"\r\n\r\n'
      '$fields\r\n'
      '--$boundary\r\n'
      'Content-Disposition: form-data; name="picture"; filename="picture"\r\n'
      'Content-Type: image/$type\r\n\r\n',
    ),
  );
  out.add(picture);
  out.add(utf8.encode('\r\n--$boundary--\r\n'));
  return out.takeBytes();
}

/// The id of an accepted sending, or the [SubmitException] for the answer.
String parseSubmitAnswer(int status, String body) {
  Object? data;
  try {
    data = jsonDecode(body);
  } on FormatException {
    data = null;
  }
  if (status == 201) {
    if (data case {'id': final String id} when isLibraryId(id)) return id;
  }
  final error = data is Map ? data['error'] : null;
  throw SubmitException(switch ((status, error)) {
    (429, _) => SubmitProblem.tooMany,
    (_, 'queue_full' || 'storage_full') => SubmitProblem.full,
    (503, 'off') => SubmitProblem.off,
    (413, _) ||
    (
      422,
      'bad_image' || 'has_metadata' || 'unsupported_image' || 'image_too_big',
    ) => SubmitProblem.picture,
    _ => SubmitProblem.server,
  });
}

/// As the server takes words: it refuses tabs and other control characters,
/// which come along with pasted text. Nothing else is changed.
String tidySubmitted(String words) => words
    .replaceAll(RegExp(r'\r\n?'), '\n')
    .replaceAll('\t', ' ')
    .replaceAll(RegExp(r'[\x00-\x09\x0b-\x1f\x7f]'), '')
    .trim();

/// Takes the EXIF and XMP segments, with the place and the camera, out of a
/// JPEG. Anything else is returned as it is.
Uint8List stripJpegMetadata(Uint8List bytes) {
  if (bytes.length < 4 || bytes[0] != 0xff || bytes[1] != 0xd8) return bytes;
  final out = BytesBuilder()..add([0xff, 0xd8]);
  var at = 2;
  while (at + 4 <= bytes.length && bytes[at] == 0xff && bytes[at + 1] != 0xda) {
    final end = at + 2 + ((bytes[at + 2] << 8) | bytes[at + 3]);
    if (end > bytes.length) return bytes;
    if (bytes[at + 1] != 0xe1) out.add(Uint8List.sublistView(bytes, at, end));
    at = end;
  }
  out.add(Uint8List.sublistView(bytes, at));
  return out.takeBytes();
}

final submissionSenderProvider = Provider<SubmissionSender?>((ref) {
  final base = ref.watch(libraryBaseProvider);
  return base == null ? null : HttpSubmissionSender(base);
});

enum SubmissionState { pending, approved, rejected }

/// One thing this phone sent.
class SentSubmission {
  const SentSubmission({
    required this.id,
    required this.title,
    required this.at,
    this.state = SubmissionState.pending,
    this.reason = '',
    this.itemId,
  });

  final String id;
  final String title;
  final DateTime at;
  final SubmissionState state;

  /// Why it was not taken, as the server names it.
  final String reason;

  /// The item it became.
  final String? itemId;

  SentSubmission answered(Map<Object?, Object?> json) {
    final state = SubmissionState.values.asNameMap()[json['state']];
    if (state == null) return this;
    final reason = json['reason'];
    final item = json['itemId'];
    return SentSubmission(
      id: id,
      title: title,
      at: at,
      state: state,
      reason: reason is String ? reason : '',
      itemId: item is String && isLibraryId(item) ? item : null,
    );
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    'at': at.toIso8601String(),
    'state': state.name,
    'reason': reason,
    'itemId': itemId,
  };

  static SentSubmission? fromJson(Object? json) {
    if (json is! Map) return null;
    final id = json['id'];
    final title = json['title'];
    final at = DateTime.tryParse('${json['at']}');
    if (id is! String || !isLibraryId(id) || title is! String || at == null) {
      return null;
    }
    return SentSubmission(id: id, title: title, at: at).answered(json);
  }
}

const sentSubmissionsKey = 'librarySubmissions';

/// As many as the server answers for at once.
const _kept = 30;

/// What this phone sent, the newest first.
class SentSubmissionsNotifier extends AsyncNotifier<List<SentSubmission>> {
  @override
  Future<List<SentSubmission>> build() async {
    final json = await ref
        .watch(databaseProvider)
        .readValue(sentSubmissionsKey);
    if (json == null) return const [];
    try {
      return [
        for (final entry in jsonDecode(json) as List)
          ?SentSubmission.fromJson(entry),
      ];
    } on Object {
      return const [];
    }
  }

  Future<void> _keep(List<SentSubmission> list) async {
    await ref
        .read(databaseProvider)
        .writeValue(
          sentSubmissionsKey,
          jsonEncode([for (final s in list) s.toJson()]),
        );
    if (ref.mounted) state = AsyncData(list);
  }

  Future<void> add(String id, String title) async {
    final list = await future;
    final sent = SentSubmission(
      id: id,
      title: title,
      at: ref.read(clockProvider)(),
    );
    await _keep([sent, ...list].take(_kept).toList());
  }

  /// Asks what became of them. Without a network nothing changes.
  Future<void> refresh() async {
    final list = await future;
    final transport = ref.read(libraryTransportProvider);
    final base = ref.read(libraryBaseProvider);
    if (list.isEmpty || transport == null || base == null) return;
    try {
      final response = await transport.get(
        submissionsUrl(base)
            .replace(queryParameters: {'ids': list.map((s) => s.id).join(',')}),
        maxBytes: libraryMaxJson,
      );
      final data = jsonDecode(utf8.decode(response.body!));
      final answers = <Object?, Map<Object?, Object?>>{
        if (data case {'schema': 1, 'items': final List<Object?> items})
          for (final item in items)
            if (item is Map) item['id']: item,
      };
      await _keep([
        // Read again: something may have been sent while this was asked.
        for (final s in await future)
          if (answers[s.id] case final answer?) s.answered(answer) else s,
      ]);
    } on LibraryException {
      // Asked again next time.
    } on FormatException {
      // As above.
    }
  }
}

final sentSubmissionsProvider =
    AsyncNotifierProvider<SentSubmissionsNotifier, List<SentSubmission>>(
      SentSubmissionsNotifier.new,
    );
