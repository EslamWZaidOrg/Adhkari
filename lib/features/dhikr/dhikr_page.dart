import 'package:adhkari/app/labels.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/dhikr/dhikr_text.dart';
import 'package:adhkari/features/dhikr/documentation_sheet.dart';
import 'package:adhkari/features/dhikr/occasion_heading.dart';
import 'package:adhkari/features/dhikr/reading_scroll.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The text of one dhikr as both reading screens show it, scrolling on its own.
class DhikrPage extends ConsumerWidget {
  const DhikrPage(this.dhikr, {this.footer = const [], super.key});

  final Dhikr dhikr;

  /// Follows the text on the screen of a single dhikr.
  final List<Widget> footer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final occasion = l10n.occasionOf(dhikr);
    final english = settings.language == AppLanguage.english
        ? dhikr.english
        : null;
    final virtue = english?.virtue ?? dhikr.shownVirtue;
    return ReadingScroll(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!dhikr.reviewed)
            const Center(
              child: Padding(
                padding: EdgeInsetsDirectional.only(
                  bottom: AppSpacing.unit * 2,
                ),
                child: UnreviewedBadge(),
              ),
            ),
          if (occasion != null) OccasionHeading(occasion),
          DhikrText(dhikr, fontSize: settings.readingFontSize),
          if (namesVerses(dhikr)) ...[
            const SizedBox(height: AppSpacing.unit * 1.5),
            DhikrNote(
              [
                for (final r in dhikr.quranRefs)
                  l10n.verseReference(r, settings.number),
              ].join('\n'),
            ),
          ],
          // Who recorded a hadith, which has no counter below to read about.
          if (!dhikr.isCounted)
            if (attributionFor(dhikr, settings) case final by
                when by.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.unit * 1.5),
              DhikrNote(by),
            ],
          DhikrTranslation(dhikr),
          // Read once is said by the counter itself.
          if (dhikr.isCounted && dhikr.repeat > 1) ...[
            const SizedBox(height: AppSpacing.unit * 2),
            Text(
              l10n.timesOf(dhikr.repeat, settings),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.labelLarge
                  ?.copyWith(color: context.colors.gold),
            ),
          ],
          // Only on the screen of a single dhikr: a session stays calm, and
          // has the documentation sheet.
          if (footer.isNotEmpty)
            if (virtue != null) ...[
              const SizedBox(height: AppSpacing.unit * 2),
              DhikrVirtue(virtue),
            ],
          ...footer,
        ],
      ),
    );
  }
}
