import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/labels.dart';
import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/home/layout.dart';
import 'package:adhkari/features/session/session_controller.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Whether today's wird is finished. A finished wird that was started over
/// counts as open again.
bool isWirdFinished(WirdProgress? progress) =>
    progress != null &&
    progress.completed &&
    (progress.done == 0 || progress.done == progress.total);

/// Today's wirds as rings, each opening its wird: side by side, wrapping when
/// they do not fit, and as rows with large text or [large].
class TodayCard extends StatelessWidget {
  const TodayCard(this.kinds, {this.large = false, super.key});

  final List<WirdKind> kinds;

  /// Bigger rows, for the senior mode.
  final bool large;

  /// The narrowest a ring with its name can be at the normal text size.
  static const _minCell = 58.0;

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final rows = large || hasLargeText(context);
    return AppCard(
      padding: const EdgeInsetsDirectional.all(4),
      child: Material(
        type: MaterialType.transparency,
        child: rows
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final kind in kinds) _WirdRing(kind, row: true),
                ],
              )
            : LayoutBuilder(
                builder: (context, constraints) {
                  final fits =
                      constraints.maxWidth / kinds.length >= _minCell * scale;
                  final columns = fits ? kinds.length : 3;
                  // A little less than the share, so that rounding never
                  // pushes a ring to the next line.
                  final width = (constraints.maxWidth / columns)
                      .floorToDouble();
                  return Wrap(
                    alignment: WrapAlignment.center,
                    children: [
                      for (final kind in kinds)
                        SizedBox(width: width, child: _WirdRing(kind)),
                    ],
                  );
                },
              ),
      ),
    );
  }
}

class _WirdRing extends ConsumerWidget {
  const _WirdRing(this.kind, {this.row = false});

  final WirdKind kind;

  /// The ring beside its full name, in place of above its short one.
  final bool row;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final colors = context.colors;
    final number = ref.watch(settingsProvider).number;
    final progress = ref.watch(wirdProgressProvider(kind));
    final total = progress?.total ?? ref.watch(contentProvider).of(kind).length;
    final finished = isWirdFinished(progress);
    final done = finished ? total : progress?.done ?? 0;
    final name = l10n.wirdName(kind);
    final count = l10n.progressOf(number(done), number(total));

    final ring = ProgressRing(
      value: total == 0 ? 0 : done / total,
      size: row ? 52 : 44,
      stroke: 3,
      // A filled disc with a check: done is told apart by shape, not only by
      // color.
      child: finished
          ? DoneMark(key: ValueKey('done-${kind.name}'), size: row ? 36 : 30)
          : Icon(
              AppIcons.wird(kind),
              size: AppIconSize.normal,
              color: colors.textSecondary,
            ),
    );
    final label = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: row
          ? CrossAxisAlignment.start
          : CrossAxisAlignment.center,
      children: [
        Text(
          row ? name : l10n.wirdShortName(kind),
          textAlign: row ? TextAlign.start : TextAlign.center,
          style: row ? theme.titleSmall : theme.labelMedium,
        ),
        Text(
          finished ? l10n.done : count,
          textAlign: TextAlign.center,
          style: theme.bodySmall?.copyWith(
            color: finished ? colors.gold : null,
            fontWeight: finished ? FontWeight.w600 : null,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );

    void open() => context.push(AppRoutes.session(kind));
    return Semantics(
      key: ValueKey('ring-${kind.name}'),
      container: true,
      button: true,
      label: finished ? l10n.wirdDone(name) : '$name، $count',
      onTap: open,
      excludeSemantics: true,
      child: InkWell(
        onTap: open,
        borderRadius: BorderRadius.circular(AppRadius.medium),
        child: Padding(
          padding: EdgeInsetsDirectional.symmetric(
            horizontal: 2,
            vertical: row ? 8 : 4,
          ),
          child: row
              ? Row(
                  children: [
                    const SizedBox(width: 8),
                    ring,
                    const SizedBox(width: 12),
                    Expanded(child: label),
                  ],
                )
              : Column(children: [ring, const SizedBox(height: 2), label]),
        ),
      ),
    );
  }
}

/// A check in a gold disc: the mark of a finished wird.
class DoneMark extends StatelessWidget {
  const DoneMark({this.size = 36, super.key});

  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(shape: BoxShape.circle, color: colors.gold),
      child: Icon(AppIcons.check, size: size * 0.6, color: colors.onGold),
    );
  }
}
