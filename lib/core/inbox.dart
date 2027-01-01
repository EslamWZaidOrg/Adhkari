/// The notifications that passed, kept on the phone only: messages of the
/// owner, library news and the app's own reminders that were due. Nothing about
/// reading them leaves the phone. Pure, so that it can be tested.
library;

import 'dart:convert';

import 'package:adhkari/core/day_logic.dart';

/// Older than this is forgotten.
const inboxAge = Duration(days: 30);

/// At most this many lines are kept.
const inboxLimit = 100;

/// This many reminders of one kind on one day become one line.
const inboxGroupFrom = 3;

/// Removed ids that are remembered, so that what was removed does not come
/// back with the next answer of the server.
const _deletedLimit = 300;

/// Notification ids of the spoken dhikr of the iPhone, which comes all day long
/// and would fill the list.
bool isInboxNotification(int id) => id < 2100 || id >= 2200;

enum InboxKind {
  message,
  library,
  wird,
  afterPrayer,
  prayer,
  season,
  review,
  khatma,
  quran,
  share,
  note,
  dhikr,
  reminder;

  /// Said by the owner or the library, not by a reminder of the phone.
  bool get isNews => this == message || this == library;
}

class InboxEntry {
  const InboxEntry({
    required this.id,
    required this.kind,
    required this.at,
    required this.title,
    this.body = '',
    this.titleEn,
    this.bodyEn,
    this.source = '',
    this.payload = '',
    this.until,
    this.read = false,
  });

  final String id;
  final InboxKind kind;

  /// When it came, or was due.
  final DateTime at;
  final String title;
  final String body;

  /// A message of the owner in English, shown when the app is in English.
  final String? titleEn;
  final String? bodyEn;

  /// Where religious words come from.
  final String source;

  /// What a tapped notification would carry.
  final String payload;

  /// When a message of the owner ends.
  final DateTime? until;
  final bool read;

  InboxEntry copyWith({String? title, String? body, bool? read}) => InboxEntry(
    id: id,
    kind: kind,
    at: at,
    title: title ?? this.title,
    body: body ?? this.body,
    titleEn: titleEn,
    bodyEn: bodyEn,
    source: source,
    payload: payload,
    until: until,
    read: read ?? this.read,
  );

  Map<String, Object> toJson() => {
    'id': id,
    'kind': kind.name,
    'at': at.toUtc().toIso8601String(),
    'title': title,
    if (body.isNotEmpty) 'body': body,
    'titleEn': ?titleEn,
    'bodyEn': ?bodyEn,
    if (source.isNotEmpty) 'source': source,
    if (payload.isNotEmpty) 'payload': payload,
    'until': ?until?.toUtc().toIso8601String(),
    if (read) 'read': true,
  };

  /// Null for what cannot be read.
  static InboxEntry? fromJson(Object? json) {
    if (json is! Map) return null;
    final id = json['id'];
    final kind = InboxKind.values.asNameMap()[json['kind']];
    final at = DateTime.tryParse('${json['at']}');
    final title = json['title'];
    if (id is! String || kind == null || at == null || title is! String) {
      return null;
    }
    String? text(String key) => switch (json[key]) {
      final String value => value,
      _ => null,
    };
    return InboxEntry(
      id: id,
      kind: kind,
      at: at.toUtc(),
      title: title,
      body: text('body') ?? '',
      titleEn: text('titleEn'),
      bodyEn: text('bodyEn'),
      source: text('source') ?? '',
      payload: text('payload') ?? '',
      until: DateTime.tryParse(text('until') ?? '')?.toUtc(),
      read: json['read'] == true,
    );
  }
}

class Inbox {
  const Inbox({this.entries = const [], this.deleted = const []});

  final List<InboxEntry> entries;

  /// Ids the user removed.
  final List<String> deleted;
}

List<InboxEntry> _entriesOf(Object? json) => [
  if (json is List)
    for (final e in json) ?InboxEntry.fromJson(e),
];

Object? _decode(String? stored) {
  try {
    return jsonDecode(stored ?? '');
  } on FormatException {
    return null;
  }
}

/// Empty when nothing was stored, or it is damaged.
Inbox parseInbox(String? stored) {
  final json = _decode(stored);
  if (json is! Map) return const Inbox();
  final deleted = json['deleted'];
  return Inbox(
    entries: _entriesOf(json['entries']),
    deleted: [if (deleted is List) ...deleted.whereType<String>()],
  );
}

String encodeInbox(Inbox inbox) => jsonEncode({
  'entries': [for (final e in inbox.entries) e.toJson()],
  'deleted': inbox.deleted,
});

/// The reminders that are planned and not yet due.
List<InboxEntry> parseInboxPlan(String? stored) => _entriesOf(_decode(stored));

String encodeInboxPlan(List<InboxEntry> plan) =>
    jsonEncode([for (final e in plan) e.toJson()]);

/// [inbox] with those of [added] that are new to it and were not removed.
Inbox addToInbox(Inbox inbox, Iterable<InboxEntry> added, DateTime now) {
  final known = {...inbox.deleted, for (final e in inbox.entries) e.id};
  return pruneInbox(
    Inbox(
      entries: [
        ...inbox.entries,
        for (final e in added)
          if (known.add(e.id)) e,
      ],
      deleted: inbox.deleted,
    ),
    now,
  );
}

String messageEntryId(String id) => 'm:$id';

/// Brings the messages in line with an answer of the server. [listed] are all
/// that it names and [fitting] those of them that are for this phone and have
/// started: one that arrives by push and by asking is one entry, by its id.
///
/// A message that the server no longer names was withdrawn. With [complete],
/// the answer also names the messages that ended lately, so a missing one is
/// gone; with [cut], only one that ends after [cut] can be told. A server that
/// names only live ones ([complete] false) tells it of those still running.
Inbox mergeMessages(
  Inbox inbox, {
  required Set<String> listed,
  required List<InboxEntry> fitting,
  required bool complete,
  required DateTime now,
  DateTime? cut,
}) {
  final fresh = {for (final e in fitting) e.id: e};
  bool withdrawn(InboxEntry e) {
    if (e.kind != InboxKind.message || listed.contains(e.id)) return false;
    final until = e.until;
    if (!complete) return until != null && until.isAfter(now);
    return cut == null || (until != null && until.isAfter(cut));
  }

  final kept = [
    for (final e in inbox.entries)
      if (!withdrawn(e))
        // The words may have been edited; when it came stays.
        switch (fresh[e.id]) {
          final next? => InboxEntry(
            id: e.id,
            kind: e.kind,
            at: e.at,
            title: next.title,
            body: next.body,
            titleEn: next.titleEn,
            bodyEn: next.bodyEn,
            source: next.source,
            payload: next.payload,
            until: next.until,
            read: e.read,
          ),
          null => e,
        },
  ];
  return addToInbox(Inbox(entries: kept, deleted: inbox.deleted), fitting, now);
}

/// What of [plan] was due by [now], and what is still to come.
({List<InboxEntry> due, List<InboxEntry> later}) dueOfPlan(
  List<InboxEntry> plan,
  DateTime now,
) => (
  due: [
    for (final e in plan)
      if (!e.at.isAfter(now)) e,
  ],
  later: [
    for (final e in plan)
      if (e.at.isAfter(now)) e,
  ],
);

/// One line of the page: one notification, or the reminders of one kind on one
/// day.
class InboxLine {
  const InboxLine(this.entries);

  /// Newest first.
  final List<InboxEntry> entries;

  InboxEntry get newest => entries.first;
  InboxKind get kind => newest.kind;
  DateTime get at => newest.at;
  int get count => entries.length;
  bool get unread => entries.any((e) => !e.read);
  Set<String> get ids => {for (final e in entries) e.id};
}

/// The lines, the newest day first, and in a day the news before the
/// reminders. [now] leaves out what is ahead of a clock that was set back.
List<InboxLine> inboxLines(Iterable<InboxEntry> entries, DateTime now) {
  final seen = [
    for (final e in entries)
      if (!e.at.isAfter(now)) e,
  ]..sort((a, b) => b.at.compareTo(a.at));
  final days = <String, List<InboxEntry>>{};
  for (final e in seen) {
    (days[dayKey(e.at.toLocal())] ??= []).add(e);
  }
  final lines = <InboxLine>[];
  for (final day in days.values) {
    final kinds = <InboxKind, List<InboxEntry>>{};
    for (final e in day) {
      (kinds[e.kind] ??= []).add(e);
    }
    final ofDay = [
      for (final MapEntry(key: kind, value: of) in kinds.entries)
        if (!kind.isNews && of.length >= inboxGroupFrom)
          InboxLine(of)
        else
          // One whose words were dropped, when it was in a group, says
          // nothing on its own.
          for (final e in of)
            if (e.title.isNotEmpty) InboxLine([e]),
    ];
    ofDay.sort((a, b) {
      final first = (a.kind == InboxKind.message ? 0 : 1).compareTo(
        b.kind == InboxKind.message ? 0 : 1,
      );
      return first != 0 ? first : b.at.compareTo(a.at);
    });
    lines.addAll(ofDay);
  }
  return lines;
}

/// Drops what is too old and the lines beyond the limit, and the words that a
/// grouped line never shows.
Inbox pruneInbox(Inbox inbox, DateTime now) {
  final oldest = now.subtract(inboxAge);
  final young = [
    for (final e in inbox.entries)
      if (e.at.isAfter(oldest)) e,
  ];
  // Also the ones ahead of the clock, which may have been set back.
  final ahead = young.where((e) => e.at.isAfter(now)).take(inboxLimit);
  final lines = inboxLines(young, now).take(inboxLimit);
  final deleted = inbox.deleted;
  return Inbox(
    entries: [
      for (final line in lines) ...[
        line.newest,
        for (final e in line.entries.skip(1)) e.copyWith(title: '', body: ''),
      ],
      ...ahead,
    ],
    deleted: deleted.length > _deletedLimit
        ? deleted.sublist(deleted.length - _deletedLimit)
        : deleted,
  );
}

Inbox markInboxRead(Inbox inbox, DateTime now) => Inbox(
  entries: [
    for (final e in inbox.entries)
      e.at.isAfter(now) ? e : e.copyWith(read: true),
  ],
  deleted: inbox.deleted,
);

Inbox removeFromInbox(Inbox inbox, Set<String> ids) => Inbox(
  entries: [
    for (final e in inbox.entries)
      if (!ids.contains(e.id)) e,
  ],
  deleted: [...inbox.deleted, ...ids],
);

/// Puts [entries] back, which [removeFromInbox] had taken.
Inbox restoreToInbox(Inbox inbox, List<InboxEntry> entries, DateTime now) {
  final back = {for (final e in entries) e.id};
  return addToInbox(
    Inbox(
      entries: inbox.entries,
      deleted: [
        for (final id in inbox.deleted)
          if (!back.contains(id)) id,
      ],
    ),
    entries,
    now,
  );
}
