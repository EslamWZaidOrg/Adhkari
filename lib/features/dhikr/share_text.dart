import 'package:adhkari/core/content.dart';

/// The grade of the record and who gave it, or an empty text.
String gradeLineOf(Dhikr dhikr) => [?dhikr.grade, ?dhikr.gradeBy].join('، ');

/// The text that is copied or shared: the dhikr exactly as stored, a blank
/// line, what the record says about where it comes from, and the app name.
/// [warning] marks a text that no reviewer has approved.
/// Missing fields are left out; nothing is added or changed.
String composeShareText(
  Dhikr dhikr, {
  required String appName,
  String? warning,
  String? source,
  List<String> references = const [],
}) {
  final grade = gradeLineOf(dhikr);
  return [
    ?dhikr.textBefore,
    dhikr.text,
    '',
    ...references,
    ?source,
    if (grade.isNotEmpty) grade,
    ?warning,
    appName,
  ].join('\n');
}
