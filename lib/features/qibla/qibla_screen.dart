import 'dart:async';
import 'dart:math';

import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/labels.dart';
import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/clock.dart';
import 'package:adhkari/core/compass.dart';
import 'package:adhkari/core/prayer_times.dart';
import 'package:adhkari/core/qibla.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/home/layout.dart';
import 'package:adhkari/features/qibla/compass_dial.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The direction of the Kaaba from the chosen city, with the compass of the
/// phone where it has one.
class QiblaScreen extends ConsumerWidget {
  const QiblaScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final city = ref.watch(settingsProvider.select((s) => s.prayer?.city));
    return Scaffold(
      appBar: AppBar(title: Text(l10n.qibla)),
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
            Center(
              child: StarMedallion(
                size: 160,
                child: Icon(
                  AppIcons.compass,
                  size: AppIconSize.feature,
                  color: context.colors.gold,
                ),
              ),
            ),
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

class _QiblaState extends ConsumerState<_Qibla> {
  /// How often a screen reader hears a new instruction at most.
  static const _speakEvery = Duration(seconds: 4);

  late final _qibla = qiblaFrom(widget.city.latitude, widget.city.longitude);
  late final _lifecycle = AppLifecycleListener(
    onHide: () {
      _hidden = true;
      _listenIfVisible();
    },
    onShow: () {
      _hidden = false;
      _listenIfVisible();
    },
  );
  StreamSubscription<CompassReading>? _readings;
  bool _hidden = false;
  bool _current = true;

  /// Null until the compass says something.
  double? _heading;
  bool _lowAccuracy = false;
  bool _noCompass = false;
  bool _aligned = false;
  String _spoken = '';
  DateTime? _spokenAt;

  bool get _known => _qibla.km >= qiblaUnknownWithinKm;

  @override
  void initState() {
    super.initState();
    // Creates the listener, which starts to hear from now on.
    _lifecycle;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Another screen on top of this one stops the sensor too.
    _current = ModalRoute.isCurrentOf(context) ?? true;
    _listenIfVisible();
  }

  void _listenIfVisible() {
    final wanted = _known && _current && !_hidden && !_noCompass;
    if (!wanted) {
      _readings?.cancel();
      _readings = null;
      return;
    }
    _readings ??= ref
        .read(compassProvider)(widget.city)
        .listen(
          _onReading,
          onError: (Object _) {
            setState(() {
              _noCompass = true;
              _heading = null;
              _aligned = false;
            });
            _listenIfVisible();
          },
        );
  }

  void _onReading(CompassReading reading) {
    final heading = smoothHeading(_heading, reading.heading);
    final aligned = isAligned(heading, _qibla.bearing, was: _aligned);
    final settings = ref.read(settingsProvider);
    if (aligned && !_aligned && settings.haptics) {
      HapticFeedback.lightImpact();
    }
    final changedState = aligned != _aligned;
    final now = ref.read(clockProvider)();
    var spoken = _spoken;
    if (changedState ||
        _spokenAt == null ||
        now.difference(_spokenAt!) >= _speakEvery) {
      // Rounded, so that a small tremble is not news.
      spoken = _instruction(heading, aligned, settings, step: 5);
      if (spoken != _spoken) _spokenAt = now;
    }
    setState(() {
      _heading = heading;
      _lowAccuracy = reading.lowAccuracy;
      _aligned = aligned;
      _spoken = spoken;
    });
  }

  String _degrees(double value, AppSettings settings) =>
      '${settings.number(value.round() % 360)}°';

  String _instruction(
    double heading,
    bool aligned,
    AppSettings settings, {
    int step = 1,
  }) {
    final l10n = AppLocalizations.of(context);
    if (aligned) return l10n.qiblaAligned;
    final turn = turnBetween(heading, _qibla.bearing);
    final size = max(step, (turn.abs() / step).round() * step);
    final degrees = _degrees(size.toDouble(), settings);
    return turn > 0
        ? l10n.qiblaTurnRight(degrees)
        : l10n.qiblaTurnLeft(degrees);
  }

  @override
  void dispose() {
    _readings?.cancel();
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final colors = context.colors;
    final settings = ref.watch(settingsProvider);
    final heading = _heading;
    final bearing = _degrees(_qibla.bearing, settings);

    final status = !_known
        ? _Message(l10n.qiblaAtMakkah)
        : _noCompass
        ? _Message(l10n.qiblaNoSensor(bearing))
        : heading == null
        ? _Message(l10n.qiblaWaiting)
        : Semantics(
            container: true,
            liveRegion: true,
            label: _spoken,
            child: ExcludeSemantics(
              child: _Instruction(
                _instruction(heading, _aligned, settings),
                aligned: _aligned,
              ),
            ),
          );

    return ListView(
      padding: EdgeInsetsDirectional.fromSTEB(
        AppSpacing.screenMargin,
        AppSpacing.unit,
        AppSpacing.screenMargin,
        AppSpacing.unit * 3 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        if (_lowAccuracy && heading != null) ...[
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
        AppEntrance(
          child: AppCard(
            variant: AppCardVariant.hero,
            // The dial has lines of its own.
            pattern: false,
            padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 16, 20),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Semantics(
                        header: true,
                        child: Text(
                          l10n.cityName(widget.city),
                          style: theme.titleLarge,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => context.push(AppRoutes.cities),
                      tooltip: l10n.changeCity,
                      icon: Icon(AppIcons.edit, color: colors.gold),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                LayoutBuilder(
                  builder: (context, constraints) => Semantics(
                    container: true,
                    label: _known ? l10n.qiblaSummary(bearing) : null,
                    child: ExcludeSemantics(
                      child: CompassDial(
                        size: min(constraints.maxWidth, 304),
                        heading: heading ?? 0,
                        qibla: _known ? _qibla.bearing : null,
                        aligned: _aligned,
                        letters: [
                          l10n.compassNorth,
                          l10n.compassEast,
                          l10n.compassSouth,
                          l10n.compassWest,
                        ],
                        child: _known
                            ? Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    bearing,
                                    style: theme.headlineMedium?.copyWith(
                                      color: colors.gold,
                                    ),
                                  ),
                                  Text(
                                    l10n.qiblaFromNorth,
                                    style: theme.bodySmall,
                                  ),
                                ],
                              )
                            : null,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                status,
                const SizedBox(height: 8),
                const GoldDivider(),
                const SizedBox(height: 8),
                Text(
                  l10n.qiblaDistance(settings.number(_qibla.km.round())),
                  textAlign: TextAlign.center,
                  style: theme.bodySmall,
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 16, 0),
          child: Text(
            _known && _qibla.km < qiblaRoughWithinKm
                ? '${l10n.qiblaNearMakkah}\n${l10n.qiblaNote}'
                : l10n.qiblaNote,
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
  const _Instruction(this.text, {required this.aligned});

  final String text;
  final bool aligned;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final colors = context.colors;
    // With large text the words need the whole width, so the mark goes above.
    final large = hasLargeText(context);
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: AppSpacing.minTouchTarget),
      child: Flex(
        direction: large ? Axis.vertical : Axis.horizontal,
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (aligned) ...[
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: colors.gold,
                shape: BoxShape.circle,
              ),
              child: Icon(
                AppIcons.check,
                size: AppIconSize.inline,
                color: colors.onGold,
              ),
            ),
            const SizedBox(width: 8, height: 8),
          ],
          Flexible(
            child: Text(
              text,
              textAlign: TextAlign.center,
              style: theme.titleLarge?.copyWith(
                color: aligned ? colors.gold : colors.text,
              ),
            ),
          ),
        ],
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
