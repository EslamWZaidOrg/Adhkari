/// The last answer of the server, kept in the database so that it holds without
/// a network, and the asking for a new one. Nothing about the phone is sent.
library;

import 'dart:convert';

import 'package:adhkari/core/app_info.dart';
import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/host.dart';
import 'package:adhkari/core/library_api.dart';
import 'package:adhkari/features/inbox/inbox_store.dart';
import 'package:adhkari/features/remote/remote_app.dart';

const remoteAppKey = 'remoteApp';
const remoteHandledKey = 'remoteHandled';
const remoteNotifiedKey = 'remoteNotified';

/// As often as the home screen may ask the library for news.
const remoteInterval = Duration(minutes: 1);

/// A switch that the server has not confirmed for this long is let go.
const switchMaxAge = Duration(days: 14);

class StoredRemote {
  const StoredRemote({this.body, this.etag, this.answered, this.tried});

  factory StoredRemote.parse(String? stored) {
    try {
      final json = jsonDecode(stored ?? '');
      if (json is! Map) return const StoredRemote();
      return StoredRemote(
        body: json['body'] is String ? json['body'] as String : null,
        etag: json['etag'] is String ? json['etag'] as String : null,
        answered: DateTime.tryParse('${json['answered']}'),
        tried: DateTime.tryParse('${json['tried']}'),
      );
    } on FormatException {
      return const StoredRemote();
    }
  }

  final String? body;
  final String? etag;

  /// When the server last answered, and when it was last asked.
  final DateTime? answered;
  final DateTime? tried;

  String encode() => jsonEncode({
    'body': body,
    'etag': etag,
    'answered': answered?.toIso8601String(),
    'tried': tried?.toIso8601String(),
  });

  /// What holds at [now]: with no answer everything works as shipped.
  RemoteApp at(DateTime now) {
    final app = parseRemoteApp(body ?? '') ?? const RemoteApp();
    if (answered != null && now.difference(answered!) < switchMaxAge) {
      return app;
    }
    return RemoteApp(
      messages: app.messages,
      hijri: app.hijri,
      latest: app.latest,
      reciters: app.reciters,
      past: app.past,
      pastCut: app.pastCut,
    );
  }
}

Future<StoredRemote> readRemote(AppDatabase db) async =>
    StoredRemote.parse(await db.readValue(remoteAppKey));

/// Asks the server when it is time, or at once with [force], and keeps a good
/// answer. Without one what is kept stays.
Future<StoredRemote> fetchRemote(
  AppDatabase db,
  LibraryTransport transport,
  Uri base,
  DateTime now, {
  bool force = false,
}) async {
  final kept = await readRemote(db);
  final tried = kept.tried;
  if (!force &&
      tried != null &&
      !now.isBefore(tried) &&
      now.difference(tried) < remoteInterval) {
    return kept;
  }
  var next = StoredRemote(
    body: kept.body,
    etag: kept.etag,
    answered: kept.answered,
    tried: now,
  );
  try {
    final response = await transport.get(
      appUrl(base),
      etag: kept.body == null ? null : kept.etag,
      maxBytes: remoteMaxJson,
    );
    final bytes = response.body;
    final body = bytes == null ? kept.body : utf8.decode(bytes);
    if (parseRemoteApp(body ?? '') != null) {
      next = StoredRemote(
        body: body,
        etag: response.etag ?? kept.etag,
        answered: now,
        tried: now,
      );
    }
  } on LibraryException {
    // Asked again next time.
  } on FormatException {
    // Not text.
  }
  await db.writeValue(remoteAppKey, next.encode());
  if (next.answered == now) {
    await storeMessages(
      db,
      next.at(now),
      platform: isIOS ? 'ios' : 'android',
      version: appVersion,
      now: now,
    );
  }
  return next;
}

/// Ids of messages that were closed, or notified, the last hundred.
Future<Set<String>> readIds(AppDatabase db, String key) async {
  try {
    final stored = jsonDecode(await db.readValue(key) ?? '[]');
    return stored is List ? stored.whereType<String>().toSet() : {};
  } on FormatException {
    return {};
  }
}

Future<void> addId(AppDatabase db, String key, String id) async {
  final ids = [...await readIds(db, key), id];
  await db.writeValue(
    key,
    jsonEncode(ids.sublist(ids.length > 100 ? ids.length - 100 : 0)),
  );
}
