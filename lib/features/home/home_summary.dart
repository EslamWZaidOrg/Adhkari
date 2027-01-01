import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/clock.dart';
import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/khatma.dart';
import 'package:adhkari/core/quran_providers.dart';
import 'package:adhkari/core/ramadan_countdown.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/home/today_card.dart';
import 'package:adhkari/features/khatma/khatma_card.dart';
import 'package:adhkari/features/khatma/khatma_labels.dart';
import 'package:adhkari/features/khatma/khatma_providers.dart';
import 'package:adhkari/features/my_wird/my_wird_controller.dart';
import 'package:adhkari/features/quran/quran_labels.dart';
import 'package:adhkari/features/remote/remote_state.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Under "today", a quiet card with one slim row for each of: Ramadan coming,
/// the place in the Quran or the khatma, and the user's own wird. A row is
/// there only when it has something to say, and without rows there is no card.
class HomeSummary extends ConsumerWidget {
  const HomeSummary({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rows = [
      ?_ramadan(context, ref),
      ?_quran(context, ref),
      ?_myWird(context, ref),
    ];
    if (rows.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsetsDirectional.only(top: AppSpacing.gap),
      child: ListGroup(children: rows),
    );
  }

  Widget? _ramadan(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final ramadan = ramadanAt(
      ref.watch(nowProvider),
      prayer: settings.prayer,
      shift: ref.watch(hijriShiftProvider),
    );
    if (ramadan == null) return null;
    // The card of the season says these days itself.
    if (settings.seasons.enabled &&
        (ramadan.day != null || (ramadan.left ?? 0) <= 2)) {
      return null;
    }
    final l10n = AppLocalizations.of(context);
    final left = ramadan.left;
    return _Row(
      key: const ValueKey('summary-ramadan'),
      icon: AppIcons.moon,
      title: left == null ? l10n.sumRamadan : l10n.sumRamadanLeft,
      detail: left == null
          ? l10n.sumRamadanDay(settings.number(ramadan.day!))
          : l10n.sumDays(left, settings.number(left)),
      onTap: () => context.push(AppRoutes.progress),
    );
  }

  /// The part of today of a khatma, else where the reading stopped.
  Widget? _quran(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    const key = ValueKey('summary-quran');
    final khatma = homeKhatma(ref);
    if (khatma == null) {
      final place = ref.watch(quranPlaceProvider).value;
      if (place == null) return null;
      return _Row(
        key: key,
        icon: AppIcons.quran,
        title: l10n.quranContinueReading,
        detail: l10n.placeOf(
          settings,
          place.surahName,
          place.latinName,
          place.ref.ayah,
        ),
        onTap: () => context.push(AppRoutes.quranRead(place.ref)),
      );
    }
    final (title, detail, open) = _khatma(context, ref, khatma);
    return _Row(
      key: key,
      icon: AppIcons.quran,
      title: title,
      detail: detail,
      onTap: open,
    );
  }

  (String, String, VoidCallback) _khatma(
    BuildContext context,
    WidgetRef ref,
    Khatma khatma,
  ) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    // Loads the text of the Quran, which only a khatma needs here.
    final text = ref.watch(khatmaTextProvider);
    final quran = ref.watch(quranProvider).value;
    final part = watchTodayPart(ref, khatma);
    final name = l10n.khatmaName(khatma);
    void screen() => context.push(AppRoutes.khatma);

    if (khatma.finished) {
      return (
        khatma.shared ? l10n.khatmaPartFinishedTitle : l10n.khatmaFinishedTitle,
        name,
        () => context.push(AppRoutes.khatmaDone(khatma.id)),
      );
    }
    if (khatma.paused) return (name, l10n.khatmaPaused, screen);
    if (part == null || text == null || quran == null) {
      return (name, '', screen);
    }
    if (part.upcoming) {
      return (
        name,
        l10n.khatmaStartsOn(l10n.dayName(settings, khatma.startDay)),
        screen,
      );
    }
    if (part.done) return (l10n.khatmaDoneToday, name, screen);
    final from = text.pageOf(part.from);
    final to = text.pageOf(part.to);
    return (
      l10n.khatmaToday,
      from == to
          ? l10n.khatmaPage(settings.number(from))
          : l10n.khatmaPages(settings.number(from), settings.number(to)),
      () => context.push(AppRoutes.quranRead(quran.refAt(khatma.next))),
    );
  }

  Widget? _myWird(BuildContext context, WidgetRef ref) {
    final wird = ref.watch(myWirdProvider);
    final counts = ref.watch(myWirdCountsProvider);
    if (wird == null || wird.isEmpty) return null;
    final l10n = AppLocalizations.of(context);
    final number = ref.watch(settingsProvider).number;
    final done = myWirdDone(wird, counts);
    final finished = done >= wird.length;
    return _Row(
      key: const ValueKey('summary-wird'),
      icon: AppIcons.myWird,
      title: l10n.sumMyWird,
      detail: finished
          ? l10n.done
          : l10n.progressOf(number(done), number(wird.length)),
      trailing: finished
          ? const DoneMark(size: 28)
          : ProgressRing(value: done / wird.length, size: 28, stroke: 3),
      onTap: () => context.push(AppRoutes.myWird),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.icon,
    required this.title,
    required this.detail,
    required this.onTap,
    this.trailing,
    super.key,
  });

  final IconData icon;
  final String title;
  final String detail;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final theme = Theme.of(context).textTheme;
    return Semantics(
      container: true,
      button: true,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: AppSpacing.minTouchTarget,
          ),
          child: Padding(
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: AppSpacing.card,
              vertical: 4,
            ),
            child: Row(
              children: [
                Icon(icon, size: AppIconSize.normal, color: colors.gold),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: theme.titleSmall),
                      if (detail.isNotEmpty)
                        Text(detail, style: theme.bodySmall),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.unit),
                if (trailing case final trailing?) ...[
                  trailing,
                  const SizedBox(width: AppSpacing.unit),
                ],
                Icon(
                  AppIcons.next,
                  size: AppIconSize.inline,
                  color: colors.textMuted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
