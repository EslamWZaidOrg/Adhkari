import 'dart:math';

import 'package:adhkari/app/back_fallback.dart';
import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/clock.dart';
import 'package:adhkari/core/prayer_times.dart';
import 'package:adhkari/core/qibla.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/home/layout.dart';
import 'package:adhkari/features/prayer/city_button.dart';
import 'package:adhkari/features/qibla/compass_dial.dart';
import 'package:adhkari/features/qibla/compass_listening.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The north, east, south and west of the dial.
List<String> compassLetters(AppLocalizations l10n) => [
  l10n.compassNorth,
  l10n.compassEast,
  l10n.compassSouth,
  l10n.compassWest,
];

/// "136°", in the digits of the app.
String degreesLabel(double value, AppSettings settings) =>
    '${settings.number(value.round() % 360)}°';

/// Which way to turn from [heading] to [bearing], in steps of [step] degrees.
String turnInstruction(
  AppLocalizations l10n,
  AppSettings settings, {
  required double heading,
  required double bearing,
  int step = 1,
}) {
  final turn = turnBetween(heading, bearing);
  final size = max(step, (turn.abs() / step).round() * step);
  final degrees = degreesLabel(size.toDouble(), settings);
  return turn > 0 ? l10n.qiblaTurnRight(degrees) : l10n.qiblaTurnLeft(degrees);
}

/// Closer than this to the qibla, the guidance asks for a gentle hand.
const _closeWithin = 25.0;

class QiblaScreen extends ConsumerWidget {
  const QiblaScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final city = ref.watch(settingsProvider.select((s) => s.prayer?.city));
    return BackFallback(
      location: AppRoutes.prayerTab,
      title: l10n.qibla,
      body: city == null
          ? const _NoCity()
          : _Qibla(city, key: ValueKey((city.latitude, city.longitude))),
    );
  }
}

class _NoCity extends StatelessWidget {
  const _NoCity();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsetsDirectional.all(AppSpacing.screenMargin),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Center(child: IconTile(AppIcons.compass, size: 96)),
            const SizedBox(height: 24),
            Text(
              l10n.qiblaIntro,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: () => context.push(AppRoutes.cities),
              child: Text(l10n.chooseCity),
            ),
          ],
        ),
      ),
    );
  }
}

class _Qibla extends ConsumerStatefulWidget {
  const _Qibla(this.city, {super.key});

  final City city;

  @override
  ConsumerState<_Qibla> createState() => _QiblaState();
}

class _QiblaState extends ConsumerState<_Qibla> with CompassListening {
  /// How often a screen reader hears a new instruction at most.
  static const _speakEvery = Duration(seconds: 4);

  String _spoken = '';
  DateTime? _spokenAt;

  @override
  City get city => widget.city;

  @override
  void heard(double heading, {required bool aligned, required bool changed}) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.read(settingsProvider);
    if (aligned && changed && settings.haptics) HapticFeedback.lightImpact();
    final now = ref.read(clockProvider)();
    if (!changed &&
        _spokenAt != null &&
        now.difference(_spokenAt!) < _speakEvery) {
      return;
    }
    // Rounded, so that a small tremble is not news.
    final spoken = aligned
        ? l10n.qiblaAligned
        : turnInstruction(
            l10n,
            settings,
            heading: heading,
            bearing: qibla.bearing,
            step: 5,
          );
    if (spoken != _spoken) {
      _spoken = spoken;
      _spokenAt = now;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final colors = context.colors;
    final settings = ref.watch(settingsProvider);
    final heading = this.heading;
    final bearing = degreesLabel(qibla.bearing, settings);
    final large = hasLargeText(context);

    final Widget status;
    if (!known) {
      status = _Message(l10n.qiblaAtMakkah);
    } else if (noCompass) {
      status = _Message(l10n.qiblaNoSensor(bearing));
    } else if (heading == null) {
      status = _Message(l10n.qiblaWaiting);
    } else {
      final turn = turnBetween(heading, qibla.bearing);
      status = Semantics(
        container: true,
        liveRegion: true,
        label: _spoken,
        child: ExcludeSemantics(
          child: _Instruction(
            aligned
                ? l10n.qiblaAligned
                : turnInstruction(
                    l10n,
                    settings,
                    heading: heading,
                    bearing: qibla.bearing,
                  ),
            icon: aligned
                ? AppIcons.check
                : turn > 0
                ? AppIcons.turnRight
                : AppIcons.turnLeft,
            guidance: aligned
                ? l10n.qiblaGuideAligned
                : turn.abs() <= _closeWithin
                ? l10n.qiblaGuideClose
                : l10n.qiblaGuideTurn,
            aligned: aligned,
          ),
        ),
      );
    }

    final facts = [
      if (known) _Fact(l10n.qiblaDirectionLabel, bearing),
      _Fact(
        l10n.qiblaDistanceLabel,
        l10n.qiblaKm(settings.number(qibla.km.round())),
      ),
    ];

    return ListView(
      padding: EdgeInsetsDirectional.fromSTEB(
        AppSpacing.screenMargin,
        AppSpacing.unit,
        AppSpacing.screenMargin,
        AppSpacing.unit * 3 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        if (lowAccuracy && heading != null) ...[
          AppCard(
            variant: AppCardVariant.outlined,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(AppIcons.info, color: colors.gold),
                const SizedBox(width: 12),
                Expanded(
                  child: Semantics(
                    liveRegion: true,
                    child: Text(l10n.qiblaLowAccuracy),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
        Center(child: CityButton(widget.city)),
        const SizedBox(height: 8),
        AppEntrance(
          child: AppCard(
            variant: AppCardVariant.hero,
            // The dial has lines of its own.
            pattern: false,
            padding: const EdgeInsetsDirectional.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                status,
                const SizedBox(height: 16),
                Center(
                  child: LayoutBuilder(
                    builder: (context, constraints) => Semantics(
                      container: true,
                      label: known ? l10n.qiblaSummary(bearing) : null,
                      child: CompassDial(
                        size: min(constraints.maxWidth, 360),
                        heading: heading ?? 0,
                        qibla: known ? qibla.bearing : null,
                        aligned: aligned,
                        showTurn: heading != null,
                        letters: compassLetters(l10n),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        // Side by side, or under one another when the words need the room.
        if (large || facts.length == 1)
          for (final fact in facts)
            Padding(
              padding: const EdgeInsetsDirectional.only(bottom: 8),
              child: fact,
            )
        else
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: facts.first),
                const SizedBox(width: 12),
                Expanded(child: facts.last),
              ],
            ),
          ),
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 16, 0),
          child: Text(
            known && qibla.km < qiblaRoughWithinKm
                ? '${l10n.qiblaNearMakkah}\n${l10n.qiblaNote}'
                : l10n.qiblaNote,
            textAlign: TextAlign.center,
            style: theme.bodySmall,
          ),
        ),
      ],
    );
  }
}

/// What to do now. Facing the qibla has a filled mark and its own words, not
/// only its own color.
class _Instruction extends StatelessWidget {
  const _Instruction(
    this.text, {
    required this.icon,
    required this.guidance,
    required this.aligned,
  });

  final String text;
  final IconData icon;
  final String guidance;
  final bool aligned;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final colors = context.colors;
    return Column(
      children: [
        // With large text the turn mark gives its room to the words; the check
        // of facing the qibla always stays.
        if (aligned || !hasLargeText(context))
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: aligned
                  ? colors.gold
                  : colors.goldBright.withValues(alpha: 0.14),
              border: Border.all(color: colors.gold.withValues(alpha: 0.4)),
              shape: BoxShape.circle,
            ),
            child: Icon(
              icon,
              size: AppIconSize.feature,
              color: aligned ? colors.onGold : colors.gold,
            ),
          ),
        const SizedBox(height: 8),
        Text(
          text,
          textAlign: TextAlign.center,
          style: theme.headlineSmall?.copyWith(
            color: aligned ? colors.gold : colors.text,
          ),
        ),
        Text(guidance, textAlign: TextAlign.center, style: theme.bodySmall),
      ],
    );
  }
}

/// A number with its name.
class _Fact extends StatelessWidget {
  const _Fact(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return MergeSemantics(
      child: AppCard(
        child: Column(
          children: [
            Text(label, textAlign: TextAlign.center, style: theme.bodySmall),
            Text(
              value,
              textAlign: TextAlign.center,
              style: theme.titleLarge?.copyWith(color: context.colors.gold),
            ),
          ],
        ),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    textAlign: TextAlign.center,
    style: Theme.of(context).textTheme.bodyLarge,
  );
}
