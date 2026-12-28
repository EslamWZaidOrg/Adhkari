import 'package:adhkari/core/content.dart';

/// The site that the license of the encyclopedia's records asks us to name.
const String hadeethEncSite = 'HadeethEnc.com';

/// The license also asks for the version of the texts. A test compares it with
/// content/raw/sources.json.
const String hadeethEncCredit = '$hadeethEncSite v1.9.0';

/// The grade of the record and who gave it, or an empty text.
String gradeLineOf(Dhikr dhikr) => [?dhikr.grade, ?dhikr.gradeBy].join('، ');

bool citesHadeethEnc(Dhikr dhikr) =>
    dhikr.gradeBy == hadeethEncSite ||
    (dhikr.source?.contains(hadeethEncSite) ?? false);

/// Who recorded the dhikr, then its grade, on one line, or an empty text.
///
/// The line of [source] that only names the encyclopedia and the number there
/// is left out. What remains is one line for almost every record; the few that
/// join several hadiths have one for each, and all of them are kept. Nothing
/// inside a line is shortened.
String attributionOf(Dhikr dhikr, {String? source}) {
  final recorders = [
    for (final line in (source ?? '').split('\n'))
      if (line.trim().isNotEmpty && !line.contains(hadeethEncSite)) line.trim(),
  ].join(' ');
  return [if (recorders.isNotEmpty) recorders, ?dhikr.grade].join(' · ');
}

/// The text that is copied or shared: the dhikr exactly as stored, a blank
/// line, its verses if it has any, who recorded it, and the app name with the
/// site that its records come from. [warning] marks a text that no reviewer has
/// approved. Missing fields are left out; nothing is added or changed.
String composeShareText(
  Dhikr dhikr, {
  required String appName,
  String? warning,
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
    ?warning,
    citesHadeethEnc(dhikr) ? '$appName · $hadeethEncCredit' : appName,
  ].join('\n');
}
