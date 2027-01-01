import 'dart:convert';

/// A message with plain test words, never religious text.
Map<String, Object?> messageJson(
  String id, {
  String? title,
  String? body,
  String? titleEn,
  String? bodyEn,
  Map<String, Object?>? action,
  Map<String, Object?> extra = const {},
}) => {
  'id': id,
  'kind': 'news',
  'title': {'ar': title ?? 'عنوان $id', 'en': ?titleEn},
  'body': {'ar': body ?? 'نص $id', 'en': ?bodyEn},
  'platform': 'all',
  'startsAt': '2026-03-09T00:00:00Z',
  'endsAt': '2026-03-20T00:00:00Z',
  'notify': false,
  'push': false,
  'action': ?action,
  ...extra,
};

String appJson({
  List<Object?> messages = const [],
  Map<String, Object?> switches = const {},
  List<Object?> hijri = const [],
  Map<String, Object?> latest = const {},
  int schema = 1,
}) => jsonEncode({
  'schema': schema,
  'messages': messages,
  'switches': switches,
  'hijri': hijri,
  'latest': latest,
});
