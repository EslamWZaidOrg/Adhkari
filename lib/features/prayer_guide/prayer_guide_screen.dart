import 'package:adhkari/app/back_fallback.dart';
import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/labels.dart';
import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/arabic_text.dart';
import 'package:adhkari/core/clock.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/prayer_times.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/core/tafsir.dart';
import 'package:adhkari/features/dhikr/dhikr_text.dart';
import 'package:adhkari/features/dhikr/share_text.dart';
import 'package:adhkari/features/prayer/countdown.dart';
import 'package:adhkari/features/prayer_guide/prayer_guide.dart';
import 'package:adhkari/features/reminders/prayer_editor.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// One prayer: its time, its alert, what the sources say of it and the adhkar
/// around it. A section with no sourced text is not shown.
class PrayerGuideScreen extends ConsumerWidget {
  const PrayerGuideScreen(this.prayer, {super.key});

  final PrayerTime prayer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final content = ref.watch(contentProvider);
    final guide = ref.watch(prayerGuideProvider);
    const gap = SizedBox(height: AppSpacing.unit * 2);

    final adhkar = [
      if (content.has(WirdKind.afterPrayer))
        (l10n.wirdAfterPrayer, AppRoutes.session(WirdKind.afterPrayer)),
      for (final chapter in const [Chapter.prayer, Chapter.adhan])
        if (content.inChapter(chapter).isNotEmpty)
          (l10n.chapterName(chapter), AppRoutes.chapter(chapter)),
    ];

    return BackFallback(
      location: AppRoutes.prayerTimes,
      title: l10n.prayerName(prayer),
      body: ListView(
        padding: EdgeInsetsDirectional.fromSTEB(
          AppSpacing.screenMargin,
          AppSpacing.unit,
          AppSpacing.screenMargin,
          AppSpacing.unit * 4 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          if (settings.prayer case final city?) ...[_Time(prayer, city), gap],
          ListGroup(
            children: [
              SwitchListTile(
                contentPadding: const EdgeInsetsDirectional.symmetric(
                  horizontal: 16,
                ),
                title: Text(l10n.guideAlert),
                value: settings.prayerAlerts.rings(prayer),
                onChanged: (on) =>
                    togglePrayerAlert(context, ref, on: on, prayer: prayer),
              ),
              NavRow(
                icon: AppIcons.adhan,
                title: l10n.adhanTitle,
                subtitle: l10n.adhanEntry,
                onTap: () => context.push(AppRoutes.adhan),
              ),
            ],
          ),
          ...guide.when(
            data: (guide) {
              final sections = guide.of(prayer);
              return [
                if (sections.isNotEmpty) ...[
                  gap,
                  ListGroup(
                    children: [
                      for (final MapEntry(key: section, value: quotes)
                          in sections.entries)
                        _Section(
                          section,
                          quotes,
                          hadithVersion: guide.hadithVersion,
                        ),
                    ],
                  ),
                ],
              ];
            },
            error: (_, _) => [gap, Text(l10n.guideFailed)],
            loading: () => const [],
          ),
          if (adhkar.isNotEmpty) ...[
            gap,
            SectionHeader(l10n.guideAdhkar),
            const SizedBox(height: AppSpacing.unit),
            ListGroup(
              children: [
                for (final (title, route) in adhkar)
                  NavRow(title: title, onTap: () => context.push(route)),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// When the prayer is today, or tomorrow once the day is over, as the list of
/// times has it. No word on when its time ends: that needs a source.
class _Time extends ConsumerWidget {
  const _Time(this.prayer, this.city);

  final PrayerTime prayer;
  final PrayerSettings city;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final settings = ref.watch(settingsProvider);
    final day = upcomingPrayer(city, ref.watch(nowProvider)).day;
    final at = day[prayer]!;
    final next = prayer == PrayerTime.isha
        ? PrayerTime.fajr
        : PrayerTime.values[prayer.index + 1];
    final nextAt = prayer == PrayerTime.isha
        ? city.timesOn(DateTime(at.year, at.month, at.day + 1))[next]!
        : day[next]!;
    return AppCard(
      variant: AppCardVariant.hero,
      child: MergeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.guideTime, style: theme.bodySmall),
            Text(
              l10n.timeOf(at, settings),
              style: theme.headlineMedium?.copyWith(
                color: context.colors.gold,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            Text(
              l10n.guideThen(
                l10n.prayerName(next),
                l10n.timeOf(nextAt, settings),
              ),
              style: theme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

/// A hadith longer than this is folded until asked for.
const _foldOver = 420;

/// One heading of the page, closed until asked for, so that the page stays
/// short. Its summary lines are read without opening it.
class _Section extends StatelessWidget {
  const _Section(this.section, this.quotes, {required this.hadithVersion});

  final GuideSection section;
  final List<GuideQuote> quotes;
  final String hadithVersion;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final summaries = [
      for (final quote in quotes)
        if (quote case GuideHadith(:final summary?)) summary,
    ];
    return ExpansionTile(
      key: ValueKey(section),
      // No lines of its own: the card already divides the rows.
      shape: const Border(),
      collapsedShape: const Border(),
      title: Semantics(
        header: true,
        child: Text(switch (section) {
          GuideSection.times => l10n.guideTimes,
          GuideSection.rakaat => l10n.guideRakaat,
          GuideSection.sunnah => l10n.guideSunnah,
          GuideSection.voice => l10n.guideVoice,
          GuideSection.howTo => l10n.guideHowTo,
          GuideSection.virtue => l10n.guideVirtue,
          GuideSection.verses => l10n.guideVerses,
          GuideSection.hadiths => l10n.guideHadiths,
        }, style: Theme.of(context).textTheme.titleMedium),
      ),
      subtitle: summaries.isEmpty
          ? null
          : Text(
              summaries.map((line) => '«$line»').join('\n'),
              textDirection: TextDirection.rtl,
              textAlign: TextAlign.start,
              style: Theme.of(context).textTheme.bodySmall,
            ),
      expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
      childrenPadding: const EdgeInsetsDirectional.fromSTEB(16, 0, 16, 16),
      children: [
        for (final (i, quote) in quotes.indexed) ...[
          if (i > 0) ...[
            const SizedBox(height: AppSpacing.unit),
            const GoldDivider(),
          ],
          const SizedBox(height: AppSpacing.unit),
          _Quote(
            quote,
            number: section == GuideSection.howTo ? i + 1 : null,
            hadithVersion: hadithVersion,
          ),
        ],
      ],
    );
  }
}

/// A verse with its tafsir, or a hadith with its grade and explanation, each
/// with its source.
class _Quote extends ConsumerWidget {
  const _Quote(this.quote, {required this.hadithVersion, this.number});

  final GuideQuote quote;
  final String hadithVersion;

  /// Of a step of the prayer.
  final int? number;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final colors = context.colors;
    final settings = ref.watch(settingsProvider);
    final size = settings.readingFontSize;
    Widget religious(String text, String font, double fontSize) => Text(
      text,
      textDirection: TextDirection.rtl,
      textScaler: dhikrScaler(context, fontSize),
      style: TextStyle(
        fontFamily: font,
        fontSize: fontSize,
        height: font == AppFonts.quran ? 2.2 : dhikrLineHeight,
        color: colors.text,
      ),
    );
    Widget source(String text) => Padding(
      padding: const EdgeInsetsDirectional.only(top: 8),
      child: Text(
        text,
        style: theme.bodySmall?.copyWith(color: colors.textSecondary),
      ),
    );
    Widget folded(String title, List<Widget> children) => ExpansionTile(
      shape: const Border(),
      collapsedShape: const Border(),
      tilePadding: EdgeInsetsDirectional.zero,
      expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
      title: Text(title, style: theme.labelLarge),
      children: children,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: switch (quote) {
        GuideVerse(:final surahName, :final ayah, :final tafsir) => [
          religious(
            '${quote.text} \u06DD${formatNumber(ayah, eastern: true)}',
            AppFonts.quran,
            size,
          ),
          source('$surahName: ${formatNumber(ayah, eastern: true)}'),
          const SizedBox(height: AppSpacing.unit),
          religious(tafsir, AppFonts.dhikr, size * 0.8),
          source(l10n.tafsirSource(tafsirSite, tafsirVersion)),
          source(tanzilCredit),
        ],
        GuideHadith(
          number: final hadith,
          :final explanation,
          :final grade,
          :final takhrij,
          :final step,
          :final summary,
          :final summaryField,
        ) =>
          [
            if (step != null)
              Padding(
                padding: const EdgeInsetsDirectional.only(bottom: 8),
                child: Text(
                  '${settings.number(number!)}. ${_stepName(l10n, step)}',
                  style: theme.titleSmall?.copyWith(color: colors.gold),
                ),
              ),
            if (summary != null) ...[
              religious('«$summary»', AppFonts.dhikr, size),
              source(switch (summaryField!) {
                SummaryField.text => l10n.guideFromText,
                SummaryField.explanation => l10n.guideFromSharh,
                SummaryField.benefits => l10n.guideFromBenefits,
              }),
              const SizedBox(height: AppSpacing.unit),
            ],
            if (quote.text.length > _foldOver)
              folded(l10n.guideReadHadith, [
                religious(quote.text, AppFonts.dhikr, size * 0.8),
              ])
            else
              religious(quote.text, AppFonts.dhikr, size * 0.8),
            source('$grade · $takhrij'),
            source(l10n.guideHadithSource(hadith, hadithVersion)),
            if (explanation.isNotEmpty)
              folded(l10n.guideSharh, [
                religious(explanation, AppFonts.dhikr, size * 0.75),
                source(l10n.guideSharhSource(hadithVersion)),
              ]),
          ],
      },
    );
  }
}

String _stepName(AppLocalizations l10n, String step) => switch (step) {
  'summary' => l10n.guideStepSummary,
  'wudu' => l10n.guideStepWudu,
  'opening' => l10n.guideStepOpening,
  'hands' => l10n.guideStepHands,
  'dua' => l10n.guideStepDua,
  'fatiha' => l10n.guideStepFatiha,
  'surah' => l10n.guideStepSurah,
  'bowing' => l10n.guideStepBowing,
  'bowing_words' => l10n.guideStepBowingWords,
  'rising' => l10n.guideStepRising,
  'prostration' => l10n.guideStepProstration,
  'between' => l10n.guideStepBetween,
  'tashahhud' => l10n.guideStepTashahhud,
  'blessing' => l10n.guideStepBlessing,
  'before_salam' => l10n.guideStepBeforeSalam,
  'salam' => l10n.guideStepSalam,
  _ => '',
};
