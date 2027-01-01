/// Anonymous totals for the owner of the app: that a copy was installed, that
/// it was opened today, and what was shared from it. With the first two go the
/// version of the app and, coarsely, where it came from. Nothing says who or
/// which phone: there is no identifier, and the server keeps only the sum of a
/// day.
library;

import 'dart:convert';

import 'package:adhkari/core/app_info.dart';
import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/library_api.dart';
import 'package:flutter/services.dart';

const usageCountsKey = 'usageCounts';
const popularKey = 'popularShares';

/// The id under which sharing the app itself is counted.
const appShareId = 'app';

/// How a library item is named among the shared things.
String librarySharedId(String itemId) => 'lib:$itemId';

class UsageCounts {
  const UsageCounts({
    this.installed = false,
    this.openDay,
    this.shares = const {},
  });

  /// Damaged data counts as nothing stored.
  factory UsageCounts.parse(String? stored) {
    try {
      final json = stored == null ? null : jsonDecode(stored);
      if (json is! Map) return const UsageCounts();
      return UsageCounts(
        installed: json['installed'] == true,
        openDay: json['openDay'] is String ? json['openDay'] as String : null,
        shares: {
          if (json['shares'] case final Map<String, dynamic> shares)
            for (final MapEntry(:key, :value) in shares.entries)
              if (value is int && value > 0) key: value,
        },
      );
    } on FormatException {
      return const UsageCounts();
    }
  }

  /// The install was told to the server.
  final bool installed;

  /// The last day of which an opening was told.
  final String? openDay;

  /// Shares that were not told yet.
  final Map<String, int> shares;

  String encode() => jsonEncode({
    'installed': installed,
    'openDay': openDay,
    'shares': shares,
  });
}

/// The most that one message carries, as the server takes it.
const _maxIds = 50;
const _maxEach = 100;

/// One change at a time: a share may come while a message is on its way.
Future<void> _queue = Future<void>.value();

Future<void> _inTurn(Future<void> Function() step) =>
    _queue = _queue.then((_) => step()).catchError((Object _) {});

Future<UsageCounts> _read(AppDatabase db) async =>
    UsageCounts.parse(await db.readValue(usageCountsKey));

/// [how] it left the app: 'whatsapp', 'copy', 'save' and so on.
Future<void> noteShare(AppDatabase db, String id, String how) =>
    _inTurn(() async {
      final counts = await _read(db);
      final key = '$id@$how';
      await db.writeValue(
        usageCountsKey,
        UsageCounts(
          installed: counts.installed,
          openDay: counts.openDay,
          shares: {...counts.shares, key: (counts.shares[key] ?? 0) + 1},
        ).encode(),
      );
    });

/// Sends what was not sent yet. [opened] is the day the app is in front of the
/// user, or null from the background. [source] says where the app came from;
/// without a window to ask it through, [installs] is false and the install is
/// told at the next opening. Fails quietly: tried again later. The trial app
/// counts nothing.
Future<void> sendCounts(
  AppDatabase db,
  LibraryTransport transport,
  Uri base, {
  String? opened,
  Future<String> Function()? source,
  bool installs = true,
}) => _inTurn(() async {
  if (appFlavor == 'dev') return;
  final counts = await _read(db);
  final isNewDay = opened != null && opened != counts.openDay;
  final install = installs && !counts.installed;
  final shares = {
    for (final MapEntry(:key, :value) in counts.shares.entries.take(_maxIds))
      key: value.clamp(1, _maxEach),
  };
  if (!install && !isNewDay && shares.isEmpty) return;
  final from = install || isNewDay ? await source?.call() : null;
  try {
    await transport.post(
      countUrl(base),
      jsonEncode({
        'schema': librarySchema,
        'install': install,
        'open': isNewDay,
        'shares': shares,
        if (install || isNewDay) 'version': appVersion,
        'source': ?from,
      }),
    );
  } on LibraryException {
    return;
  }
  await db.writeValue(
    usageCountsKey,
    UsageCounts(
      installed: counts.installed || install,
      openDay: isNewDay ? opened : counts.openDay,
      shares: {
        for (final MapEntry(:key, :value) in counts.shares.entries)
          if (!shares.containsKey(key)) key: value,
      },
    ).encode(),
  );
});

/// Reads what is shared most and keeps it. What is kept stays when the server
/// cannot be asked.
Future<List<String>> fetchPopular(
  AppDatabase db,
  LibraryTransport transport,
  Uri base,
) async {
  try {
    final response = await transport.get(
      popularUrl(base),
      maxBytes: libraryMaxJson,
    );
    final body = response.body;
    if (body != null) await db.writeValue(popularKey, utf8.decode(body));
  } on LibraryException {
    // As above.
  } on FormatException {
    // Not text.
  }
  return parsePopular(await db.readValue(popularKey) ?? '');
}
