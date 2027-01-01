/// "How many minutes do you have?": a reading that fits them, from where the
/// user is.
library;

import 'dart:async';

import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/khatma.dart';
import 'package:adhkari/core/quran.dart';
import 'package:adhkari/core/quran_providers.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/khatma/khatma_card.dart';
import 'package:adhkari/features/khatma/khatma_providers.dart';
import 'package:adhkari/features/quran/quran_labels.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

const quranMinuteChoices = [3, 5, 10, 15];

/// The last verse of the reading of some minutes, while that reading is open.
/// The reader says "done for now" after it.
class ReadingEnd extends Notifier<VerseRef?> {
  @override
  VerseRef? build() => null;

  void set(VerseRef? end) => state = end;
}

final readingEndProvider = NotifierProvider<ReadingEnd, VerseRef?>(
  ReadingEnd.new,
);

class QuranTimeChoices extends ConsumerWidget {
  const QuranTimeChoices({super.key});

  Future<void> _read(
    BuildContext context,
    WidgetRef ref,
    Khatma? khatma,
    int minutes,
  ) async {
    final quran = ref.read(quranProvider).value!;
    final text = ref.read(khatmaTextProvider)!;
    final place = ref.read(quranPlaceProvider).value?.ref;
    final from = khatma?.next ?? (place == null ? 0 : quran.indexOf(place));
    final end = quran.refAt(
      minutesEnd(
        text,
        from,
        khatma?.toIndex ?? quran.length - 1,
        minutes,
        ref.read(settingsProvider).secondsPerWord,
      ),
    );
    final l10n = AppLocalizations.of(context);
    final settings = ref.read(settingsProvider);
    final target = ref.read(readingEndProvider.notifier);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          l10n.hifzUntil(
            l10n.verseIn(settings, quran, end),
            settings.number(quran.meta!.pageOf(end)),
          ),
        ),
      ),
    );
    target.set(end);
    await context.push<void>(AppRoutes.quranRead(quran.refAt(from)));
    target.set(null);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Without the pages of the mushaf there is no place to stop at.
    if (ref.watch(khatmaTextProvider) == null) return const SizedBox.shrink();
    final current = homeKhatma(ref);
    final khatma = current != null && current.running ? current : null;
    ref.watch(quranPlaceProvider);
    final l10n = AppLocalizations.of(context);
    final number = ref.watch(settingsProvider).number;
    Widget choice(int minutes) => OutlinedButton(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(AppSpacing.minTouchTarget, 48),
        padding: const EdgeInsetsDirectional.symmetric(horizontal: 8),
      ),
      onPressed: () => unawaited(_read(context, ref, khatma, minutes)),
      // The question above says they are minutes; a screen reader hears it.
      child: Text(
        number(minutes),
        semanticsLabel: l10n.hifzMinutes(minutes, number(minutes)),
      ),
    );
    return Padding(
      padding: const EdgeInsetsDirectional.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.hifzMinutesTitle,
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: AppSpacing.unit),
          Row(
            children: [
              for (final (i, minutes) in quranMinuteChoices.indexed) ...[
                if (i > 0) const SizedBox(width: AppSpacing.unit),
                Expanded(child: choice(minutes)),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
