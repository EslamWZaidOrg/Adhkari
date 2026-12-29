import 'package:adhkari/core/content.dart';

/// The site that the license of the encyclopedia's records asks us to name.
const String hadeethEncSite = 'HadeethEnc.com';

/// The license also asks for the version of the texts. A test compares it with
/// content/raw/sources.json.
const String hadeethEncCredit = '$hadeethEncSite v1.9.0';

/// The site that the license of the Quran text asks us to name.
const String tanzilCredit = 'Tanzil.net';

/// The sites that the text of [dhikr] comes from, as their licenses ask.
List<String> creditsOf(Dhikr dhikr) => [
  if (dhikr.isQuran) tanzilCredit,
  if (citesHadeethEnc(dhikr)) hadeethEncCredit,
];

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
/// line, its verses if it has any, who recorded it, and the app name with the
/// sites that its text comes from. Missing fields are left out; nothing is
/// added or changed.
String composeShareText(
  Dhikr dhikr, {
  required String appName,
  String? source,
  List<String> references = const [],
}) {
  final attribution = attributionOf(dhikr, source: source);
  return [
    ?dhikr.textBefore,
    dhikr.text,
    '',
    ...references,
    if (attribution.isNotEmpty) attribution,
    [appName, ...creditsOf(dhikr)].join(' · '),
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

  List<String> get lines {
    final details = [
      ...references,
      if (attribution.isNotEmpty) attribution,
      ?times,
      if (virtue case final virtue?) '$virtueLabel: $virtue',
    ];
    return [
      ?occasion,
      ?dhikr.textBefore,
      dhikr.text,
      ?translation,
      if (details.isNotEmpty) ...['', ...details],
    ];
  }
}

/// The text of [items] with what the user chose to show, every text exactly as
/// stored. The sites that the texts come from are named once at the end,
/// whatever was switched off: their licenses ask for it.
String composeChosenText(
  List<ShareTextItem> items, {
  String? title,
  String? appName,
}) {
  final last = [
    ?appName,
    ...{for (final item in items) ...creditsOf(item.dhikr)},
  ].join(' · ');
  return [
    ?title,
    for (final (i, item) in items.indexed) ...[
      if (i > 0 || title != null) '',
      ...item.lines,
    ],
    if (last.isNotEmpty) ...[
      if (items.length > 1 || items.single.lines.length == 1) '',
      last,
    ],
  ].join('\n');
}
