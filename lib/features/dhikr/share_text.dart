import 'package:adhkari/core/content.dart';

/// The site that the license of the encyclopedia's records asks us to name.
const String hadeethEncSite = 'HadeethEnc.com';

/// The site that the license of the Quran text asks us to name.
const String tanzilCredit = 'Tanzil.net';

/// The grade of the record and who gave it, or an empty text.
String gradeLineOf(Dhikr dhikr) => [?dhikr.grade, ?dhikr.gradeBy].join('، ');

bool citesHadeethEnc(Dhikr dhikr) =>
    dhikr.gradeBy == hadeethEncSite ||
    (dhikr.source?.contains(hadeethEncSite) ?? false);

/// Who recorded the dhikr, then its grade, on one line, or an empty text.
///
/// The line of [source] that only names the encyclopedia and the number there
/// is left out, and so are the two lines of a record taken from Tanzil, which
/// name its verses and the project: both are shown apart. What remains is one line for almost every record; the few that
/// join several hadiths have one for each, and all of them are kept. Nothing
/// inside a line is shortened.
String attributionOf(Dhikr dhikr, {String? source, bool grade = true}) {
  final lines = [
    for (final line in (source ?? '').split('\n'))
      if (line.trim().isNotEmpty) line.trim(),
  ];
  final fromTanzil = lines.any((line) => line.contains(tanzilCredit));
  bool shownApart(String line) =>
      line.contains(hadeethEncSite) ||
      (fromTanzil &&
          (line.contains(tanzilCredit) ||
              dhikr.quranRefs.any((r) => line.contains(r.surahName))));
  final recorders = lines.where((line) => !shownApart(line)).join(' ');
  // The dot stays with the words before it when the line wraps.
  return [
    if (recorders.isNotEmpty) recorders,
    if (grade) ?dhikr.grade,
  ].join('\u00A0· ');
}

/// The text that is copied or shared: the dhikr exactly as stored, a blank
/// line, its verses if it has any, who recorded it, and the app name. Missing fields are left out; nothing is
/// added or changed.
String composeShareText(
  Dhikr dhikr, {
  required String appName,
  String? source,
  List<String> references = const [],
  String? link,
}) {
  final attribution = attributionOf(dhikr, source: source);
  return [
    ?dhikr.textBefore,
    dhikr.text,
    '',
    ...references,
    if (attribution.isNotEmpty) attribution,
    appName,
    ?link,
  ].join('\n');
}

/// What the share sheet sends of one dhikr as text. A null or empty field was
/// switched off by the user, or the record has none.
class ShareTextItem {
  const ShareTextItem(
    this.dhikr, {
    this.occasion,
    this.translation,
    this.references = const [],
    this.attribution = '',
    this.times,
    this.virtue,
    this.virtueLabel = '',
  });

  final Dhikr dhikr;
  final String? occasion;
  final String? translation;
  final List<String> references;
  final String attribution;
  final String? times;
  final String? virtue;
  final String virtueLabel;

  List<String> get _details => [
    ...references,
    if (attribution.isNotEmpty) attribution,
    ?times,
    if (virtue case final virtue?) '$virtueLabel: $virtue',
  ];

  bool get hasDetails => _details.isNotEmpty;

  List<String> get lines => [
    ?occasion,
    ?dhikr.textBefore,
    dhikr.text,
    ?translation,
    if (hasDetails) ...['', ..._details],
  ];
}

/// The text of [items] with what the user chose to show, every text exactly as
/// stored, and always the name of the app at the end, then its public [link]
/// while it has one.
String composeChosenText(
  List<ShareTextItem> items, {
  String? title,
  required String appName,
  String? link,
}) => [
  ?title,
  for (final (i, item) in items.indexed) ...[
    if (i > 0 || title != null) '',
    ...item.lines,
  ],
  if (items.length > 1 || !items.single.hasDetails) '',
  appName,
  ?link,
].join('\n');
