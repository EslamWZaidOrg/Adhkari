import 'package:adhkari/features/remote/remote_state.dart';
import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/labels.dart';
import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/clock.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/season.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/home/layout.dart';
import 'package:adhkari/features/prayer/countdown.dart';
import 'package:adhkari/features/reminders/reminder_editor.dart';
import 'package:adhkari/features/season/open_surah.dart';
import 'package:adhkari/features/season/season_settings.dart';
import 'package:adhkari/features/settings/settings_pages.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Records of the content, by id only. One that a build does not have is left
/// out. Which ones belong here is for the reviewer to go over.
const fastingIds = ['hadith-65511', 'hadith-10110', 'hadith-6271'];

/// Said at the sight of the new moon: only as the month begins.
const newMoonId = 'hadith-6177';

const fridayIds = [
  'hadith-3711',
  'hadith-65755',
  'hadith-5433',
  'hadith-65928',
  'hadith-5377',
  'morning-evening-029',
];

const _kahf = 18;

/// The one card of the season, if any: Ramadan before an Eid, before the days
/// that lead to Ramadan, before Friday. It stands under the notice of the home
/// screen, which is more pressing.
class SeasonCard extends ConsumerWidget {
  const SeasonCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    if (!settings.seasons.enabled) return const SizedBox.shrink();
    final now = ref.watch(nowProvider);
    final moment = seasonAt(
      now,
      prayer: settings.prayer,
      shift: ref.watch(hijriShiftProvider),
    );
    final kind = moment.card;
    if (kind == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsetsDirectional.only(top: AppSpacing.unit * 2),
      child: switch (kind) {
        SeasonCardKind.ramadan => _Ramadan(moment),
        SeasonCardKind.eid => _Eid(moment.eid!),
        SeasonCardKind.nearRamadan => _NearRamadan(friday: moment.friday),
        SeasonCardKind.friday => _Friday(night: moment.night),
      },
    );
  }
}

/// Opens the correction of the Hijri date, for who sees the moon another day.
class _FixDate extends StatelessWidget {
  const _FixDate();

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: () => _showDateFix(context),
    child: Text(AppLocalizations.of(context).seasonFixDate),
  );
}

class _NearRamadan extends ConsumerWidget {
  const _NearRamadan({required this.friday});

  final bool friday;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return _Frame(
      icon: AppIcons.moon,
      title: l10n.seasonRamadanSoon,
      children: [
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            if (friday) ..._fridayActions(context, ref),
            const _FixDate(),
          ],
        ),
      ],
    );
  }
}

class _Frame extends StatelessWidget {
  const _Frame({
    required this.icon,
    required this.title,
    required this.children,
  });

  final IconData icon;
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (!hasLargeText(context)) ...[
                ExcludeSemantics(child: IconTile(icon, size: 40)),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(title, style: theme.titleMedium),
                ),
              ),
            ],
          ),
          ...children,
        ],
      ),
    );
  }
}

class _Eid extends StatelessWidget {
  const _Eid(this.eid);

  final Eid eid;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return _Frame(
      icon: AppIcons.sparkle,
      title: eid == Eid.fitr ? l10n.seasonEidFitr : l10n.seasonEidAdha,
      children: [
        const SizedBox(height: 8),
        Text(l10n.seasonEidNote, style: Theme.of(context).textTheme.bodyMedium),
        const SizedBox(height: 4),
        const Align(
          alignment: AlignmentDirectional.centerStart,
          child: _FixDate(),
        ),
      ],
    );
  }
}

class _Friday extends ConsumerWidget {
  const _Friday({required this.night});

  final bool night;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final seasons = ref.watch(settingsProvider.select((s) => s.seasons));
    final city = ref.watch(settingsProvider.select((s) => s.prayer != null));
    final muted = ref.watch(settingsProvider.select((s) => s.muted));
    return _Frame(
      icon: AppIcons.mosque,
      title: night ? l10n.seasonFridayNight : l10n.seasonFriday,
      children: [
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            ..._fridayActions(context, ref),
            TextButton.icon(
              onPressed: () => context.go(AppRoutes.tasbih),
              icon: const Icon(AppIcons.dhikr, size: AppIconSize.inline),
              label: Text(l10n.tabTasbih),
            ),
          ],
        ),
        if (city && !muted && !seasons.friday && !seasons.fridayAsked)
          _Offer(
            text: l10n.seasonFridayOffer,
            accept: (s) => s.copyWith(friday: true, fridayAsked: true),
            decline: (s) => s.copyWith(fridayAsked: true),
          ),
      ],
    );
  }
}

/// The surah, while there is a reader, and the records about Friday.
List<Widget> _fridayActions(BuildContext context, WidgetRef ref) {
  final l10n = AppLocalizations.of(context);
  final content = ref.watch(contentProvider);
  final openSurah = ref.watch(openSurahProvider);
  final records = [for (final id in fridayIds) ?content.byId(id)];
  return [
    if (openSurah != null)
      FilledButton.tonalIcon(
        onPressed: () => openSurah(context, _kahf),
        icon: const Icon(AppIcons.quranDuas, size: AppIconSize.inline),
        label: Text(l10n.seasonKahf),
      ),
    if (records.isNotEmpty)
      TextButton.icon(
        onPressed: () =>
            _showRecords(context, l10n.seasonFridayAdhkar, records),
        icon: const Icon(AppIcons.list, size: AppIconSize.inline),
        label: Text(l10n.seasonFridayAdhkar),
      ),
  ];
}

class _Ramadan extends ConsumerWidget {
  const _Ramadan(this.moment);

  final SeasonMoment moment;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final colors = context.colors;
    final settings = ref.watch(settingsProvider);
    final now = ref.watch(nowProvider);
    final content = ref.watch(contentProvider);
    final day = moment.ramadanDay!;
    final number = settings.number(day);
    final seasons = settings.seasons;
    final fasting = moment.fasting;
    final records = [
      for (final id in [...fastingIds, if (day == 1) newMoonId])
        ?content.byId(id),
    ];
    return _Frame(
      icon: AppIcons.moon,
      title: moment.night
          ? l10n.seasonRamadanNight(number)
          : l10n.seasonRamadanDay(number),
      children: [
        const SizedBox(height: 12),
        if (settings.prayer == null) ...[
          Text(l10n.seasonNoCity, style: theme.bodyMedium),
          const SizedBox(height: 8),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: () => context.push(AppRoutes.cities),
              icon: const Icon(AppIcons.city, size: AppIconSize.inline),
              label: Text(l10n.seasonChooseCity),
            ),
          ),
        ] else if (fasting != null)
          MergeSemantics(
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 16,
              runSpacing: 4,
              children: [
                Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      fasting.iftar ? l10n.seasonIftarAt : l10n.seasonImsakAt,
                      style: theme.bodySmall,
                    ),
                    Text(
                      l10n.timeOf(fasting.at, settings),
                      style: theme.headlineMedium?.copyWith(
                        color: colors.gold,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
                Text(
                  countdownLabel(l10n, settings, now, fasting.at),
                  style: theme.titleMedium,
                ),
              ],
            ),
          ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            if (records.isNotEmpty)
              TextButton.icon(
                onPressed: () =>
                    _showRecords(context, l10n.seasonFastingAdhkar, records),
                icon: const Icon(AppIcons.list, size: AppIconSize.inline),
                label: Text(l10n.seasonFastingAdhkar),
              ),
            if (moment.friday) ..._fridayActions(context, ref),
            const _FixDate(),
          ],
        ),
        if (settings.prayer != null &&
            !settings.muted &&
            !seasons.suhoor &&
            !seasons.iftar &&
            !seasons.ramadanAsked)
          _Offer(
            text: l10n.seasonRamadanOffer,
            accept: (s) =>
                s.copyWith(suhoor: true, iftar: true, ramadanAsked: true),
            decline: (s) => s.copyWith(ramadanAsked: true),
          ),
      ],
    );
  }
}

/// The one offer of the reminders of a season: one tap turns them on.
class _Offer extends ConsumerWidget {
  const _Offer({
    required this.text,
    required this.accept,
    required this.decline,
  });

  final String text;
  final SeasonSettings Function(SeasonSettings) accept;
  final SeasonSettings Function(SeasonSettings) decline;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Padding(
          padding: EdgeInsetsDirectional.symmetric(vertical: 8),
          child: Divider(height: 1),
        ),
        OutlinedButton.icon(
          onPressed: () async {
            final messenger = ScaffoldMessenger.of(context);
            // The card goes once the reminders are on.
            final done = l10n.seasonOfferDone;
            if (!await ensureNotificationsAllowed(
              context,
              ref,
              why: l10n.seasonWhy,
            )) {
              return;
            }
            await saveSeasons(ref, accept);
            messenger.showSnackBar(SnackBar(content: Text(done)));
          },
          icon: const Icon(AppIcons.bell, size: AppIconSize.inline),
          label: Text(text, textAlign: TextAlign.center),
        ),
        TextButton(
          onPressed: () => saveSeasons(ref, decline),
          child: Text(l10n.seasonNoThanks),
        ),
      ],
    );
  }
}

/// The records of a season, each leading to its own page.
Future<void> _showRecords(
  BuildContext context,
  String title,
  List<Dhikr> records,
) {
  final router = GoRouter.of(context);
  return showModalBottomSheet<void>(
    context: context,
    // Above the bottom dock.
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (context) => ListView(
      shrinkWrap: true,
      padding: EdgeInsetsDirectional.only(
        bottom: 16 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(20, 0, 20, 8),
          child: Semantics(
            header: true,
            child: Text(title, style: Theme.of(context).textTheme.titleLarge),
          ),
        ),
        for (final dhikr in records)
          ListTile(
            contentPadding: const EdgeInsetsDirectional.symmetric(
              horizontal: 20,
              vertical: 4,
            ),
            title: Text(
              dhikr.text,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textDirection: TextDirection.rtl,
              style: Theme.of(context).textTheme.bodyLarge
                  ?.copyWith(fontFamily: AppFonts.dhikr),
            ),
            trailing: const Icon(AppIcons.next, size: AppIconSize.inline),
            onTap: () {
              Navigator.of(context).pop();
              router.push(AppRoutes.dhikr(dhikr.id));
            },
          ),
      ],
    ),
  );
}

/// The correction of the Hijri date, the same as in the settings.
Future<void> _showDateFix(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  useRootNavigator: true,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  builder: (context) => const SingleChildScrollView(child: HijriAdjuster()),
);
