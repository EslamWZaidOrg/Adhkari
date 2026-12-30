import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/clock.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/features/dhikr/share_text.dart';
import 'package:go_router/go_router.dart';
import 'package:adhkari/app/router.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/home/layout.dart';
import 'package:adhkari/features/share/app_share_sheet.dart';
import 'package:adhkari/features/share/share_sheet.dart';
import 'package:adhkari/features/share_today/share_pick.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The hadith about calling others to what is good.
const sharingHadithId = 'hadith-3373';

/// How often the user shared, with a warm word, another dhikr to send and the
/// app itself. It invites where there is nothing to count yet: no zero, no
/// target and no ranking.
class SharesCard extends ConsumerWidget {
  const SharesCard(this.shown, {super.key});

  /// The dhikr of the picture card, so that this one offers another. Null when
  /// the content has nothing to send.
  final Dhikr? shown;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final settings = ref.watch(settingsProvider);
    final day = ref.watch(todayProvider);
    final stats = settings.shareStats;
    final today = stats.on(day);
    final offersApp = !settings.seniorMode && settings.appOffer.showsOn(day);
    final shown = this.shown;
    final other = shown == null
        ? null
        : otherShare(
            dailySharePool(ref.watch(contentProvider)),
            day,
            shown: shown.id,
            sent: today,
          );

    return AppCard(
      padding: EdgeInsetsDirectional.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 16, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    stats.total == 0
                        ? l10n.homeSharesTitleNew
                        : l10n.homeSharesTitle,
                    style: theme.titleLarge,
                  ),
                ),
                if (stats.total > 0) ...[
                  const SizedBox(height: 12),
                  _Numbers([
                    if (today > 0)
                      (l10n.homeSharesToday, settings.number(today)),
                    (l10n.homeSharesTotal, settings.number(stats.total)),
                  ]),
                ],
                const SizedBox(height: 8),
                Text(
                  stats.total == 0
                      ? l10n.homeSharesInvite
                      : today > 0
                      ? l10n.homeSharesThanks
                      : l10n.homeSharesAgain,
                  style: theme.bodyMedium,
                ),
                // Why it is worth it, in the words of the content only.
                if (ref.watch(contentProvider).byId(sharingHadithId)
                    case final hadith?) ...[
                  const SizedBox(height: 12),
                  _Why(hadith),
                ],
                if (other != null) ...[
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: () => showShareSheet(context, other),
                    icon: const Icon(AppIcons.share, size: AppIconSize.inline),
                    label: Text(
                      l10n.homeShareAnother,
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const Divider(height: 1),
          // Once a day the app is suggested by name; after that the quiet row.
          if (offersApp)
            const DailyAppOffer()
          else
            const ShareAppRow(grouped: false),
        ],
      ),
    );
  }
}

/// A saying of the content with who recorded it, leading to its page.
class _Why extends StatelessWidget {
  const _Why(this.dhikr);

  final Dhikr dhikr;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final source = attributionOf(dhikr, source: dhikr.source);
    return Semantics(
      container: true,
      button: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.medium),
        onTap: () => context.push(AppRoutes.dhikr(dhikr.id)),
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border.all(color: context.colors.border),
            borderRadius: BorderRadius.circular(AppRadius.medium),
          ),
          child: Padding(
            padding: const EdgeInsetsDirectional.all(12),
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    dhikr.text,
                    style: theme.bodyLarge?.copyWith(
                      fontFamily: AppFonts.dhikr,
                      height: 1.9,
                    ),
                  ),
                  if (source.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(source, style: theme.bodySmall),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Large figures side by side, under one another with large text.
class _Numbers extends StatelessWidget {
  const _Numbers(this.numbers);

  final List<(String, String)> numbers;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final colors = context.colors;
    Widget tile((String, String) number) => Semantics(
      container: true,
      label: '${number.$1}: ${number.$2}',
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.gold.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(AppRadius.medium),
        ),
        child: Padding(
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: 12,
            vertical: 8,
          ),
          child: Column(
            children: [
              Text(
                number.$2,
                style: theme.displaySmall?.copyWith(
                  color: colors.gold,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              Text(
                number.$1,
                textAlign: TextAlign.center,
                style: theme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
    if (hasLargeText(context)) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, number) in numbers.indexed) ...[
            if (i > 0) const SizedBox(height: 8),
            tile(number),
          ],
        ],
      );
    }
    return Row(
      children: [
        for (final (i, number) in numbers.indexed) ...[
          if (i > 0) const SizedBox(width: 12),
          Expanded(child: tile(number)),
        ],
      ],
    );
  }
}
