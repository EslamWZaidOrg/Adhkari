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
            data: (guide) => [
              for (final MapEntry(key: section, value: quotes)
                  in guide.of(prayer).entries) ...[
                gap,
                SectionHeader(switch (section) {
                  GuideSection.rakaat => l10n.guideRakaat,
                  GuideSection.sunnah => l10n.guideSunnah,
                  GuideSection.voice => l10n.guideVoice,
                  GuideSection.howTo => l10n.guideHowTo,
                  GuideSection.verses => l10n.guideVerses,
                  GuideSection.hadiths => l10n.guideHadiths,
                }),
                for (final quote in quotes) ...[
                  const SizedBox(height: AppSpacing.unit),
                  _Quote(quote, hadithVersion: guide.hadithVersion),
                ],
              ],
            ],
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

/// A verse with its tafsir, or a hadith with its grade, each with its source.
class _Quote extends ConsumerWidget {
  const _Quote(this.quote, {required this.hadithVersion});

  final GuideQuote quote;
  final String hadithVersion;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final colors = context.colors;
    final size = ref.watch(settingsProvider.select((s) => s.readingFontSize));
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

    return AppCard(
      child: Column(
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
            const GoldDivider(),
            const SizedBox(height: AppSpacing.unit),
            religious(tafsir, AppFonts.dhikr, size * 0.8),
            source(l10n.tafsirSource(tafsirSite, tafsirVersion)),
            source(tanzilCredit),
          ],
          GuideHadith(:final number, :final grade, :final takhrij) => [
            religious(quote.text, AppFonts.dhikr, size * 0.8),
            source('$grade · $takhrij'),
            source(l10n.guideHadithSource(number, hadithVersion)),
          ],
        },
      ),
    );
  }
}
