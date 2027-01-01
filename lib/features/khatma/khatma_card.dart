/// The card of a khatma: today's part, a ring and one button.
library;

import 'dart:async';

import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/khatma.dart';
import 'package:adhkari/core/quran_providers.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/khatma/khatma_labels.dart';
import 'package:adhkari/features/khatma/khatma_providers.dart';
import 'package:adhkari/features/quran/quran_labels.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class KhatmaCard extends ConsumerWidget {
  const KhatmaCard(
    this.khatma, {
    this.quiet = false,
    this.leadsToKhatma = false,
    super.key,
  });

  final Khatma khatma;

  /// The button is outlined where another one leads the screen.
  final bool quiet;

  /// A tap beside the button opens the screen of the khatma.
  final bool leadsToKhatma;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final settings = ref.watch(settingsProvider);
    final number = settings.number;
    final text = ref.watch(khatmaTextProvider);
    final quran = ref.watch(quranProvider).value;
    final part = watchTodayPart(ref, khatma);
    final percent = (khatma.fraction * 100).floor();

    final lines = <Widget>[];
    String? action;
    VoidCallback? onAction;
    void read() => context.push(AppRoutes.quranRead(quran!.refAt(khatma.next)));

    Widget line(String words, [TextStyle? style]) =>
        Text(words, style: style ?? theme.bodyMedium);

    if (khatma.finished) {
      lines.add(
        line(
          khatma.shared
              ? l10n.khatmaPartFinishedTitle
              : l10n.khatmaFinishedTitle,
          theme.titleMedium,
        ),
      );
      action = l10n.khatmaOpen;
      onAction = () => context.push(AppRoutes.khatmaDone(khatma.id));
    } else if (khatma.paused) {
      lines.add(line(l10n.khatmaPaused));
      action = l10n.khatmaResume;
      onAction = () => unawaited(
        ref
            .read(databaseProvider)
            .updateKhatma(resumedKhatma(khatma, ref.read(khatmaDayProvider))),
      );
    } else if (part != null && text != null && quran != null) {
      final from = text.pageOf(part.from);
      final to = text.pageOf(part.to);
      lines.add(
        line(
          part.upcoming
              ? l10n.khatmaStartsOn(l10n.dayName(settings, khatma.startDay))
              : part.done
              ? l10n.khatmaDoneToday
              : l10n.khatmaToday,
          theme.labelLarge?.copyWith(color: context.colors.gold),
        ),
      );
      if (!part.done) {
        lines
          ..add(
            line(
              from == to
                  ? l10n.khatmaPage(number(from))
                  : l10n.khatmaPages(number(from), number(to)),
              theme.titleMedium,
            ),
          )
          ..add(
            line(
              l10n.verseIn(settings, quran, quran.refAt(khatma.next)),
              theme.bodySmall,
            ),
          );
      }
      action = part.done ? l10n.khatmaReadMore : l10n.khatmaRead;
      onAction = read;
    }

    return AppCard(
      onTap: leadsToKhatma ? () => context.push(AppRoutes.khatma) : null,
      padding: const EdgeInsetsDirectional.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              ProgressRing(
                value: khatma.fraction,
                child: Text(
                  l10n.khatmaPercent(number(percent)),
                  style: theme.labelLarge,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l10n.khatmaName(khatma), style: theme.titleSmall),
                    Text(
                      khatma.endDay != null
                          ? l10n.khatmaUntil(
                              l10n.dayName(settings, khatma.endDay!),
                            )
                          : l10n.khatmaDaily(number(khatma.minutesPerDay ?? 0)),
                      style: theme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...lines,
          if (action != null) ...[
            const SizedBox(height: 12),
            if (quiet || (part?.done ?? false))
              OutlinedButton(
                onPressed: onAction,
                child: Text(action, textAlign: TextAlign.center),
              )
            else
              FilledButton.icon(
                onPressed: onAction,
                icon: const Icon(AppIcons.quran, size: AppIconSize.inline),
                label: Text(action, textAlign: TextAlign.center),
              ),
          ],
        ],
      ),
    );
  }
}

/// The khatma that the home screen shows: a running one whose part of today is
/// not read, else any running one, else one finished today.
Khatma? homeKhatma(WidgetRef ref) {
  final all = ref.watch(khatmasProvider).value ?? const [];
  if (all.isEmpty) return null;
  final running = [
    for (final k in all)
      if (k.running) k,
  ];
  if (running.isEmpty) {
    final day = ref.watch(khatmaDayProvider);
    return all.where((k) => k.finished && k.progressDay == day).firstOrNull;
  }
  if (running.length == 1) return running.first;
  return running
          .where((k) => !(watchTodayPart(ref, k)?.done ?? false))
          .firstOrNull ??
      running.first;
}

/// The khatmas on the Quran tab, or the way to start one.
class KhatmaSection extends ConsumerWidget {
  const KhatmaSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final loaded = ref.watch(khatmasProvider);
    // Not the offer for a moment and then the card.
    if (loaded.isLoading) return const SizedBox.shrink();
    final day = ref.watch(khatmaDayProvider);
    // One that was finished today stays for the rest of the day.
    final open = [
      for (final k in loaded.value ?? const <Khatma>[])
        if (!k.finished || k.progressDay == day) k,
    ];
    return Padding(
      padding: const EdgeInsetsDirectional.only(top: 12),
      child: open.isEmpty
          ? ListGroup(
              children: [
                NavRow(
                  icon: AppIcons.quran,
                  title: l10n.khatmaStartCard,
                  subtitle: l10n.khatmaStartCardNote,
                  // Straight to the choices, so that two taps start one.
                  onTap: () => context.push(
                    (loaded.value?.isEmpty ?? true)
                        ? AppRoutes.khatmaNew
                        : AppRoutes.khatma,
                  ),
                ),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, khatma) in open.indexed) ...[
                  if (i > 0) const SizedBox(height: 12),
                  KhatmaCard(
                    khatma,
                    quiet: true,
                    leadsToKhatma: true,
                    key: ValueKey(khatma.id),
                  ),
                ],
              ],
            ),
    );
  }
}
