import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/labels.dart';
import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/home/layout.dart';
import 'package:adhkari/features/session/session_controller.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Today's progress of the timed wirds as rings. Opens the calendar.
class TodayCard extends ConsumerWidget {
  const TodayCard(this.kinds, {super.key});

  final List<WirdKind> kinds;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stacked = hasLargeText(context);
    return AppCard(
      onTap: () => context.push(AppRoutes.progress),
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: 12,
        vertical: 16,
      ),
      child: stacked
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, kind) in kinds.indexed) ...[
                  if (i > 0) const SizedBox(height: 16),
                  _Progress(kind, stacked: true),
                ],
              ],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final kind in kinds) Expanded(child: _Progress(kind)),
              ],
            ),
    );
  }
}

class _Progress extends ConsumerWidget {
  const _Progress(this.kind, {this.stacked = false});

  final WirdKind kind;
  final bool stacked;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final colors = context.colors;
    final number = ref.watch(settingsProvider).number;
    final progress = ref.watch(wirdProgressProvider(kind));
    final total = progress?.total ?? 0;
    // A finished wird that was started over counts as open again, as above.
    final completed =
        (progress?.completed ?? false) &&
        (progress!.done == 0 || progress.done == total);
    final done = completed ? total : progress?.done ?? 0;
    final name = l10n.wirdName(kind);

    final ring = ProgressRing(
      value: total == 0 ? 0 : done / total,
      size: stacked ? 48 : 60,
      stroke: 3,
      child: Icon(
        completed ? AppIcons.check : AppIcons.wird(kind),
        semanticLabel: completed ? l10n.wirdDone(name) : null,
        size: AppIconSize.normal,
        color: completed ? colors.gold : colors.textSecondary,
      ),
    );
    final label = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: stacked
          ? CrossAxisAlignment.start
          : CrossAxisAlignment.center,
      children: [
        Text(name, textAlign: TextAlign.center, style: theme.labelMedium),
        Text(
          l10n.progressOf(number(done), number(total)),
          textAlign: TextAlign.center,
          style: theme.bodySmall?.copyWith(
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );

    return stacked
        ? Row(
            children: [
              ring,
              const SizedBox(width: 12),
              Expanded(child: label),
            ],
          )
        : Column(children: [ring, const SizedBox(height: 8), label]);
  }
}
