import 'package:adhkari/core/wird_code.dart';
import 'package:adhkari/features/my_wird/send_wird_sheet.dart';
import 'package:adhkari/features/my_wird/sender.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';

const _page = 'https://example.org/app/';

void main() {
  final ar = lookupAppLocalizations(const Locale('ar'));
  final en = lookupAppLocalizations(const Locale('en'));
  final counted = devContent.adhkar.firstWhere(
    (d) => d.isCounted && d.occasion != null,
  );
  final hadith = devContent.adhkar.firstWhere((d) => !d.isCounted);

  test('the greeting names the sender, or nobody', () {
    for (final l10n in [ar, en]) {
      for (final (count, isHadith) in [(1, false), (1, true), (3, false)]) {
        final named = senderGreeting(
          l10n,
          name: ' Mona\n',
          count: count,
          hadith: isHadith,
        );
        final plain = senderGreeting(
          l10n,
          name: '  ',
          count: count,
          hadith: isHadith,
        );
        expect(named, contains('Mona'));
        expect(named, isNot(contains('\n')));
        expect(plain, isNot(contains('Mona')));
        expect(plain.trim(), isNotEmpty);
      }
    }
  });

  test('the link message has a title and a link, and no words', () {
    for (final dhikr in [counted, hadith]) {
      for (final l10n in [ar, en]) {
        final text = composeDhikrLinkMessage(
          l10n,
          dhikr,
          page: _page,
          name: 'Mona',
        )!;
        expect(text, contains(sharedTitleOf(l10n, dhikr)!));
        expect(text, isNot(contains(dhikr.text)));
        expect(text.split('\n').last, startsWith('$_page#w='));
        // The code is the format of a wird, so an older version reads it too.
        final sent = findWirdCode(text) as SharedWird;
        expect(sent.name, 'Mona');
        expect(sent.entries, [(id: dhikr.id, times: dhikr.repeat)]);
      }
    }
  });

  test('every record can travel as a link', () {
    for (final dhikr in devContent.adhkar) {
      expect(
        composeDhikrLinkMessage(ar, dhikr, page: _page),
        isNotNull,
        reason: dhikr.id,
      );
      expect(sharedTitleOf(ar, dhikr), isNotNull, reason: dhikr.id);
    }
  });

  test('a wird message of one dhikr speaks of a dhikr', () {
    final code = encodeWirdCode([(id: counted.id, times: 2)])!;
    final text = composeWirdMessage(ar, code: code, count: 1);
    expect(text, startsWith(ar.passDhikr));
  });

  test('the answer is owed once everything was read', () {
    expect(replyDue({}, {'a'}), isFalse);
    expect(replyDue({'a', 'b'}, {'a'}), isFalse);
    expect(replyDue({'a', 'b'}, {'a', 'b', 'c'}), isTrue);
  });
}
