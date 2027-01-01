/// The words of a khatma, and the messages that carry a part of it.
library;

import 'package:adhkari/app/labels.dart';
import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/khatma_code.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/core/wird_code.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';

extension KhatmaLabels on AppLocalizations {
  /// "Juz 4" or "juz 4 to 6".
  String juzRange(AppSettings settings, int from, int to) => from == to
      ? quranJuzName(settings.number(from))
      : khatmaJuzRange(settings.number(from), settings.number(to));

  /// The title that its organizer gave, or what it is.
  String khatmaName(Khatma khatma) => khatma.name.isNotEmpty
      ? khatma.name
      : khatma.shared
      ? khatmaFamily
      : khatmaTitle;

  String dayName(AppSettings settings, String day) =>
      date(parseDayKey(day), settings);
}

/// Opens the part of [code] in the app through the page of the app. The part
/// after "#" never reaches a server.
String khatmaLink(String page, String code) =>
    '$page${page.endsWith('/') ? '' : '/'}#k=$code';

/// The message of an invitation or of a part that was read: who sends it, which
/// juz, how to open it, and the code on its own marked line.
String composeKhatmaMessage(
  AppLocalizations l10n,
  AppSettings settings,
  KhatmaPartCode part, {
  String? page,
}) {
  final code = encodeKhatmaCode(part)!;
  final name = cleanWirdName(part.name);
  final juz = l10n.juzRange(settings, part.fromJuz, part.toJuz);
  final title = cleanWirdName(part.title);
  return [
    if (part.kind == KhatmaCodeKind.invite) ...[
      name.isEmpty ? l10n.khatmaInvite : l10n.khatmaInviteFrom(name),
      if (title.isNotEmpty) title,
      juz,
      if (part.endDay case final end?)
        l10n.khatmaUntil(l10n.dayName(settings, end)),
    ] else
      name.isEmpty
          ? l10n.khatmaDoneMessage(juz)
          : l10n.khatmaDoneFrom(name, juz),
    if (page != null) ...['', l10n.familyMessageLink, khatmaLink(page, code)],
    '',
    l10n.khatmaMessageHow,
    '',
    '$khatmaCodeMarker$code',
  ].join('\n');
}
