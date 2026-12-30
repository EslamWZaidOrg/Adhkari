import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/prayer_times.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/home/layout.dart';
import 'package:adhkari/features/qibla/compass_dial.dart';
import 'package:adhkari/features/qibla/compass_listening.dart';
import 'package:adhkari/features/qibla/qibla_screen.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// A small live compass that opens the full one. It says what the phone can
/// tell: how to turn, that it has no compass, or that the city cannot say.
class QiblaCard extends ConsumerStatefulWidget {
  const QiblaCard(this.city, {super.key});

  final City city;

  @override
  ConsumerState<QiblaCard> createState() => _QiblaCardState();
}

class _QiblaCardState extends ConsumerState<QiblaCard> with CompassListening {
  @override
  City get city => widget.city;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final colors = context.colors;
    final settings = ref.watch(settingsProvider);
    final heading = this.heading;
    // With large text the words need the whole width.
    final stacked =
        hasLargeText(context) || MediaQuery.sizeOf(context).width < 340;

    final state = !known
        ? l10n.qiblaCardUnknown
        : noCompass
        ? l10n.qiblaCardNoSensor
        : heading == null
        ? l10n.qiblaCardWaiting
        : aligned
        ? l10n.qiblaAligned
        : near
        ? l10n.locUnsure
        : turnInstruction(
            l10n,
            settings,
            heading: heading,
            bearing: qibla.bearing,
          );

    final dial = CompassDial(
      size: 112,
      heading: heading ?? 0,
      qibla: known ? qibla.bearing : null,
      aligned: aligned,
      letters: compassLetters(l10n),
    );
    final texts = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: stacked
          ? CrossAxisAlignment.center
          : CrossAxisAlignment.start,
      children: [
        Text(l10n.qibla, style: theme.titleLarge),
        const SizedBox(height: 4),
        // The mark says it with the words, not only the color.
        Text.rich(
          TextSpan(
            children: [
              if (aligned)
                WidgetSpan(
                  alignment: PlaceholderAlignment.middle,
                  child: Padding(
                    padding: const EdgeInsetsDirectional.only(end: 6),
                    child: Icon(
                      AppIcons.checkCircle,
                      size: AppIconSize.inline,
                      color: colors.gold,
                    ),
                  ),
                ),
              TextSpan(text: state),
            ],
          ),
          textAlign: stacked ? TextAlign.center : TextAlign.start,
          style: theme.bodyMedium?.copyWith(
            color: aligned ? colors.gold : colors.text,
            fontWeight: FontWeight.w600,
          ),
        ),
        if ((lowAccuracy || disturbed) && heading != null)
          Text(
            disturbed ? l10n.locCardDisturbed : l10n.qiblaLowAccuracy,
            textAlign: stacked ? TextAlign.center : TextAlign.start,
            style: theme.bodySmall,
          ),
        if (known)
          Text(
            l10n.qiblaSummary(degreesLabel(qibla.bearing, settings)),
            textAlign: stacked ? TextAlign.center : TextAlign.start,
            style: theme.bodySmall,
          ),
        const SizedBox(height: 8),
        Text(
          l10n.qiblaOpen,
          style: theme.labelLarge?.copyWith(color: colors.gold),
        ),
      ],
    );

    return AppCard(
      onTap: () => context.push(AppRoutes.qibla),
      child: stacked
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(child: dial),
                const SizedBox(height: 12),
                texts,
              ],
            )
          : Row(
              children: [
                dial,
                const SizedBox(width: 16),
                Expanded(child: texts),
              ],
            ),
    );
  }
}
