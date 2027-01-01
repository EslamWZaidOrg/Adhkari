import 'dart:math';

import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/labels.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/host.dart';
import 'package:adhkari/core/platform.dart';
import 'package:adhkari/core/arabic_text.dart';
import 'package:adhkari/core/clock.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/dhikr/dhikr_text.dart';
import 'package:adhkari/features/library/library_screen.dart';
import 'package:adhkari/features/tasbih/tasbih_controller.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The subha: a ring of 33 beads that pass one by one, with the dhikrs under it.
class TasbihScreen extends ConsumerStatefulWidget {
  const TasbihScreen({super.key});

  @override
  ConsumerState<TasbihScreen> createState() => _TasbihScreenState();
}

class _TasbihScreenState extends ConsumerState<TasbihScreen> {
  late final PlatformBridge _platform = ref.read(platformProvider);

  @override
  void dispose() {
    _takeKeys(false);
    super.dispose();
  }

  /// The volume keys count while the beads are what the user looks at.
  void _takeKeys(bool take) {
    final mine = _platform.onVolumeKey == _onKey;
    if (take == mine) return;
    _platform
      ..onVolumeKey = take ? _onKey : null
      ..captureVolumeKeys(take).ignore();
  }

  void _onKey() {
    // A volume key must not count behind a sheet or a dialog.
    final shell = Navigator.of(context).context;
    if (!(ModalRoute.of(context)?.isCurrent ?? true)) return;
    if (!(ModalRoute.of(shell)?.isCurrent ?? true)) return;
    _count();
  }

  void _count() {
    final tasbih = ref.read(tasbihProvider).value;
    if (tasbih == null) return;
    if (ref.read(settingsProvider).haptics) {
      final next = tasbih.count + 1;
      final roundEnds =
          tasbih.shownMode == TasbihMode.rounds && next % tasbihRound == 0;
      _platform.vibrate(strong: roundEnds || next == tasbih.goal).ignore();
    }
    ref.read(tasbihProvider.notifier).count();
  }

  void _openSheet(Widget sheet) => showAppSheet<void>(
    context: context,
    // Above the bottom dock.
    useRootNavigator: true,
    builder: (_) => sheet,
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    // Not the count: only the beads and their number move with a tap.
    final (id, mode, goal) = ref.watch(
      tasbihProvider.select((t) {
        final s = t.value ?? const TasbihState();
        return (s.dhikr, s.shownMode, s.goal);
      }),
    );
    final content = ref.watch(contentProvider);
    final dhikr = id == null ? null : content.byId(id);
    _takeKeys(
      !isIOS &&
          settings.volumeCount &&
          // False on another tab and under another screen.
          TickerMode.valuesOf(context).enabled &&
          (ModalRoute.isCurrentOf(context) ?? true),
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.tabTasbih),
        actionsPadding: const EdgeInsetsDirectional.only(end: AppSpacing.unit),
        actions: [
          IconButton(
            onPressed: () => _openSheet(const _PresetsSheet()),
            tooltip: l10n.presets,
            icon: const Icon(AppIcons.list),
          ),
          IconButton(
            onPressed: () => _openSheet(const _LogSheet()),
            tooltip: l10n.tasbihLog,
            icon: const Icon(AppIcons.history),
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          // What the dock covers is not room for the beads.
          final dock = MediaQuery.paddingOf(context).bottom;
          final height = constraints.maxHeight - dock;
          final size = min(
            constraints.maxWidth - AppSpacing.screenMargin * 2,
            (height * 0.54).clamp(232.0, 360.0),
          );
          return SingleChildScrollView(
            padding: EdgeInsetsDirectional.fromSTEB(
              AppSpacing.screenMargin,
              0,
              AppSpacing.screenMargin,
              AppSpacing.unit * 2 + dock,
            ),
            child: Column(
              children: [
                Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: AppSpacing.unit,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => _openSheet(const _ModeSheet()),
                      icon: const Icon(
                        AppIcons.target,
                        size: AppIconSize.inline,
                      ),
                      label: Text(switch (mode) {
                        TasbihMode.rounds => l10n.tasbihModeRounds(
                          settings.number(tasbihRound),
                        ),
                        TasbihMode.open => l10n.tasbihModeOpen,
                        TasbihMode.target =>
                          goal == null
                              ? l10n.setTarget
                              : l10n.tasbihTarget(settings.number(goal)),
                      }, textAlign: TextAlign.center),
                    ),
                    if (dhikr != null)
                      IconButton(
                        onPressed: ref
                            .read(tasbihProvider.notifier)
                            .removePreset,
                        tooltip: l10n.removePreset,
                        icon: const Icon(
                          AppIcons.close,
                          size: AppIconSize.inline,
                        ),
                      ),
                  ],
                ),
                InkWell(
                  key: const ValueKey('tasbih-counter'),
                  // The beads below carry the semantics.
                  excludeFromSemantics: true,
                  enableFeedback: false,
                  borderRadius: BorderRadius.circular(AppRadius.large),
                  onTap: _count,
                  child: Column(
                    children: [
                      if (dhikr != null) ...[
                        const SizedBox(height: AppSpacing.unit),
                        ConstrainedBox(
                          constraints: BoxConstraints(
                            // At least one whole line of the text.
                            maxHeight: max(
                              dhikrScaler(
                                    context,
                                    settings.readingFontSize,
                                  ).scale(settings.readingFontSize) *
                                  dhikrStyle(context, dhikr, 1).height!,
                              height * 0.22,
                            ),
                          ),
                          child: _PresetText(
                            dhikr,
                            fontSize: settings.readingFontSize,
                            key: ValueKey(dhikr.id),
                          ),
                        ),
                      ],
                      const SizedBox(height: AppSpacing.unit),
                      _Beads(size: size, onCount: _count),
                      const _Status(),
                    ],
                  ),
                ),
                const _Actions(),
                const SizedBox(height: AppSpacing.unit),
                const _DhikrButtons(),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// The ring of beads with the number in its middle. It alone is redrawn on a
/// tap, and the sliding of a bead only repaints.
class _Beads extends ConsumerStatefulWidget {
  const _Beads({required this.size, required this.onCount});

  final double size;
  final VoidCallback onCount;

  @override
  ConsumerState<_Beads> createState() => _BeadsState();
}

class _BeadsState extends ConsumerState<_Beads>
    with SingleTickerProviderStateMixin {
  late final _slide = AnimationController(
    vsync: this,
    duration: AppMotion.slow,
    value: 1,
  );
  late final _curve = CurvedAnimation(parent: _slide, curve: AppMotion.curve);
  double _from = 0;
  int _to = 0;

  /// Whether a new round began: the ring turns on while its lights go out.
  bool _turns = false;

  @override
  void initState() {
    super.initState();
    _to = ref.read(tasbihProvider).value?.beads ?? 0;
    _from = _to.toDouble();
    ref.listenManual(tasbihProvider, (before, after) {
      final next = after.value;
      if (next == null) return;
      final beads = next.beads;
      if (beads == _to) return;
      final old = before?.value;
      _turns =
          old != null &&
          next.goal == null &&
          old.dhikr == next.dhikr &&
          next.count == old.count + 1 &&
          beads < _to;
      _from = _turns ? 0 : _from + (_to - _from) * _curve.value;
      _to = beads;
      // Nothing slides when the count is only just loaded.
      if (old == null || MediaQuery.disableAnimationsOf(context)) {
        _from = beads.toDouble();
        _turns = false;
        _slide.value = 1;
      } else {
        _slide.forward(from: 0);
      }
      setState(() {});
    });
  }

  bool _pressed = false;

  @override
  void dispose() {
    _curve.dispose();
    _slide.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final colors = context.colors;
    final theme = Theme.of(context).textTheme;
    final tasbih = ref.watch(tasbihProvider).value ?? const TasbihState();
    final goal = tasbih.goal;
    // In rounds the number is the place in the round, as the beads show it.
    final shown = tasbih.shownMode == TasbihMode.rounds
        ? tasbih.beads
        : tasbih.count;
    final number = settings.number(shown);
    final still = MediaQuery.disableAnimationsOf(context);
    final size = widget.size;
    return Semantics(
      button: true,
      liveRegion: true,
      excludeSemantics: true,
      label: l10n.counterLabel,
      value: goal != null
          ? l10n.progressOf(number, settings.number(goal))
          : number,
      onTap: widget.onCount,
      child: Listener(
        onPointerDown: (_) => setState(() => _pressed = true),
        onPointerUp: (_) => setState(() => _pressed = false),
        onPointerCancel: (_) => setState(() => _pressed = false),
        child: SizedBox.square(
          dimension: size,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned.fill(
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: _BeadsPainter(
                      slide: _curve,
                      from: _from,
                      to: _to,
                      turns: _turns,
                      colors: colors,
                    ),
                  ),
                ),
              ),
              AnimatedScale(
                scale: _pressed && !still ? 0.96 : 1,
                duration: AppMotion.fast,
                curve: AppMotion.curve,
                child: Container(
                  width: size * 0.66,
                  height: size * 0.66,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: colors.heroGradient,
                    border: Border.all(color: colors.border),
                    boxShadow: colors.softShadow,
                  ),
                  child: SizedBox(
                    width: size * 0.5,
                    height: size * 0.36,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        number,
                        textScaler: TextScaler.noScaling,
                        style: theme.displayLarge?.copyWith(
                          fontSize: size * 0.28,
                          height: 1.3,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 33 beads on a string with a short free length of it. A bead that is counted
/// crosses the free length, so the gap travels round the ring as in the hand.
class _BeadsPainter extends CustomPainter {
  _BeadsPainter({
    required this.slide,
    required this.from,
    required this.to,
    required this.turns,
    required this.colors,
  }) : super(repaint: slide);

  static const _gap = 3;
  static const _slots = tasbihRound + _gap;

  final Animation<double> slide;
  final double from;
  final int to;
  final bool turns;
  final AppColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final t = slide.value;
    final passed = from + (to - from) * t;
    final center = size.center(Offset.zero);
    const step = 2 * pi / _slots;
    // The beads all but touch: their radius from the space of one.
    final half = size.shortestSide / 2;
    final radius = half / (1 + sin(step / 2) * 0.96) - 1;
    final bead = radius * sin(step / 2) * 0.96;
    final dark = colors.background.computeLuminance() < 0.2;
    final light = dark ? colors.text : colors.elevated;

    canvas
      ..drawCircle(
        center,
        radius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = colors.gold.withValues(alpha: 0.45),
      )
      ..save()
      ..translate(center.dx, center.dy);

    Paint ball(Color base) => Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.35, -0.45),
        radius: 0.95,
        colors: [
          Color.lerp(base, light, 0.65)!,
          base,
          Color.lerp(base, colors.shadow.withValues(alpha: 1), 0.28)!,
        ],
        stops: const [0, 0.55, 1],
      ).createShader(Rect.fromCircle(center: Offset.zero, radius: bead));
    final rest = ball(
      Color.lerp(colors.border, colors.textMuted, dark ? 0.25 : 0.35)!,
    );
    final lit = ball(dark ? colors.gold : colors.goldBright);
    final shade = Paint()
      ..color = colors.shadow.withValues(alpha: dark ? 0.45 : 0.18);
    // A new round: the lights of the last one go out as the ring turns on.
    final turn = turns ? (1 - t) * -_gap : 0.0;
    final ghost = turns ? 1 - t : 0.0;

    for (var i = 0; i < tasbihRound; i++) {
      final done = (passed - i).clamp(0.0, 1.0);
      final slot = i + _gap * (1 - done) + turn;
      // The free length is at the top before the first bead.
      final angle = -pi / 2 + (slot - 1) * step;
      final at = Offset(cos(angle), sin(angle)) * radius;
      canvas
        ..save()
        ..translate(at.dx, at.dy)
        ..drawCircle(Offset(0, bead * 0.22), bead, shade)
        ..drawCircle(Offset.zero, bead, rest);
      final glow = max(done, ghost);
      if (glow > 0) {
        lit.color = light.withValues(alpha: glow);
        canvas.drawCircle(Offset.zero, bead, lit);
      }
      canvas.restore();
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_BeadsPainter old) =>
      old.from != from ||
      old.to != to ||
      old.turns != turns ||
      old.colors != colors;
}

/// The round, the goal or that it is reached, under the beads.
class _Status extends ConsumerWidget {
  const _Status();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final colors = context.colors;
    final theme = Theme.of(context).textTheme;
    final tasbih = ref.watch(tasbihProvider).value ?? const TasbihState();
    final count = tasbih.count;
    final goal = tasbih.goal;
    final String words;
    if (tasbih.reached) {
      words = l10n.targetReached;
    } else if (count == 0) {
      words = l10n.tasbihStart;
    } else if (goal != null) {
      words = l10n.progressOf(settings.number(count), settings.number(goal));
    } else if (tasbih.shownMode == TasbihMode.rounds) {
      final round = settings.number((count - 1) ~/ tasbihRound + 1);
      final total = settings.number(count);
      words = count % tasbihRound == 0
          ? l10n.tasbihRoundDone(round, total)
          : l10n.tasbihRoundNow(round, total);
    } else {
      words = '';
    }
    final marked =
        tasbih.reached ||
        (count > 0 &&
            tasbih.shownMode == TasbihMode.rounds &&
            count % tasbihRound == 0);
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 40),
      child: Semantics(
        liveRegion: marked,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (marked) ...[
              Icon(AppIcons.checkCircle, color: colors.gold),
              const SizedBox(width: AppSpacing.unit),
            ],
            Flexible(
              child: Text(
                words,
                textAlign: TextAlign.center,
                style: theme.titleSmall?.copyWith(
                  color: marked ? colors.gold : colors.textSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Actions extends ConsumerWidget {
  const _Actions();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final controller = ref.read(tasbihProvider.notifier);
    final (counting, restorable) = ref.watch(
      tasbihProvider.select(
        (t) =>
            ((t.value?.count ?? 0) > 0, controller.canRestore(t.value?.dhikr)),
      ),
    );
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: AppSpacing.unit * 3,
      children: [
        TextButton.icon(
          onPressed: counting || restorable ? controller.undo : null,
          icon: const Icon(AppIcons.undo),
          label: Text(l10n.undo),
        ),
        TextButton.icon(
          onPressed: counting ? controller.finish : null,
          icon: const Icon(AppIcons.reset),
          label: Text(l10n.tasbihReset),
        ),
      ],
    );
  }
}

/// The everyday dhikrs, two to a line, each with its count of today.
class _DhikrButtons extends ConsumerWidget {
  const _DhikrButtons();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final content = ref.watch(contentProvider);
    final buttons = [for (final id in tasbihButtonIds) ?content.byId(id)];
    final one = MediaQuery.textScalerOf(context).scale(16) > 21;
    return LayoutBuilder(
      builder: (context, constraints) {
        final full = constraints.maxWidth;
        final half = ((full - AppSpacing.unit) / 2).floorToDouble();
        return Wrap(
          spacing: AppSpacing.unit,
          runSpacing: AppSpacing.unit,
          children: [
            for (final (i, dhikr) in buttons.indexed)
              SizedBox(
                // A last one alone takes the whole line.
                width: one || (i.isEven && i == buttons.length - 1)
                    ? full
                    : half,
                child: _DhikrButton(dhikr),
              ),
          ],
        );
      },
    );
  }
}

class _DhikrButton extends ConsumerWidget {
  const _DhikrButton(this.dhikr);

  final Dhikr dhikr;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final colors = context.colors;
    final (selected, today) = ref.watch(
      tasbihProvider.select(
        (t) => (t.value?.dhikr == dhikr.id, t.value?.today(dhikr.id) ?? 0),
      ),
    );
    void choose() => ref.read(tasbihProvider.notifier).choose(dhikr.id);
    final text = dhikr.text.replaceAll('\n', ' ');
    final radius = BorderRadius.circular(AppRadius.medium);
    return Semantics(
      key: ValueKey('tasbih-${dhikr.id}'),
      container: true,
      button: true,
      selected: selected,
      label: today == 0
          ? text
          : '$text، ${l10n.todayTotal(settings.number(today))}',
      onTap: choose,
      excludeSemantics: true,
      child: Material(
        color: selected
            ? Color.alphaBlend(
                colors.gold.withValues(alpha: 0.14),
                colors.surface,
              )
            : colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(
            color: selected ? colors.gold : colors.border,
            width: selected ? 2 : 1,
          ),
        ),
        child: InkWell(
          onTap: choose,
          borderRadius: radius,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 72),
            child: Padding(
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: 8,
                vertical: 6,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    text,
                    textAlign: TextAlign.center,
                    textDirection: TextDirection.rtl,
                    textScaler: dhikrScaler(context, 20),
                    style: dhikrStyle(context, dhikr, 20).copyWith(height: 1.6),
                  ),
                  if (today > 0)
                    Text(
                      l10n.todayTotal(settings.number(today)),
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.labelSmall
                          ?.copyWith(color: colors.gold),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The three ways of counting.
class _ModeSheet extends ConsumerWidget {
  const _ModeSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final tasbih = ref.watch(tasbihProvider).value ?? const TasbihState();
    final controller = ref.read(tasbihProvider.notifier);
    final mode = tasbih.shownMode;

    Widget row(TasbihMode of, String title, String note, VoidCallback onTap) =>
        Semantics(
          selected: mode == of,
          child: NavRow(
            title: title,
            subtitle: note,
            trailing: mode == of
                ? Icon(AppIcons.check, color: context.colors.gold)
                : const SizedBox(width: AppIconSize.normal),
            onTap: onTap,
          ),
        );
    void pick(TasbihMode of) {
      controller.setMode(of);
      Navigator.of(context).pop();
    }

    return ListView(
      shrinkWrap: true,
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.screenMargin,
        0,
        AppSpacing.screenMargin,
        AppSpacing.screenMargin,
      ),
      children: [
        ListGroup(
          children: [
            row(
              TasbihMode.rounds,
              l10n.tasbihModeRounds(settings.number(tasbihRound)),
              l10n.tasbihModeRoundsNote,
              () => pick(TasbihMode.rounds),
            ),
            row(
              TasbihMode.target,
              l10n.tasbihModeTarget,
              tasbih.goal == null
                  ? l10n.tasbihModeTargetNote
                  : l10n.tasbihTarget(settings.number(tasbih.goal!)),
              () {
                // The dialog is opened from under the sheet that closes.
                final navigator = Navigator.of(context);
                navigator.pop();
                showDialog<void>(
                  context: navigator.context,
                  builder: (_) => _TargetDialog(tasbih.target),
                );
              },
            ),
            row(
              TasbihMode.open,
              l10n.tasbihModeOpen,
              l10n.tasbihModeOpenNote,
              () => pick(TasbihMode.open),
            ),
          ],
        ),
      ],
    );
  }
}

/// The text of a preset, with a bar that shows when there is more of it.
class _PresetText extends StatefulWidget {
  const _PresetText(this.dhikr, {required this.fontSize, super.key});

  final Dhikr dhikr;
  final double fontSize;

  @override
  State<_PresetText> createState() => _PresetTextState();
}

class _PresetTextState extends State<_PresetText> {
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scrollbar(
    controller: _scroll,
    thumbVisibility: true,
    child: SingleChildScrollView(
      controller: _scroll,
      padding: const EdgeInsetsDirectional.symmetric(horizontal: 8),
      child: DhikrText(widget.dhikr, fontSize: widget.fontSize),
    ),
  );
}

class _PresetsSheet extends ConsumerWidget {
  const _PresetsSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final colors = context.colors;
    final theme = Theme.of(context).textTheme;
    final presets = tasbihPresets(ref.watch(contentProvider));
    final current = ref.watch(tasbihProvider).value?.dhikr;
    final content = ref.watch(contentProvider);
    if (presets.isEmpty) return EmptyNote(l10n.presetsEmpty);
    return ListView(
      shrinkWrap: true,
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.screenMargin,
        0,
        AppSpacing.screenMargin,
        AppSpacing.screenMargin,
      ),
      children: [
        SectionHeader(l10n.presets),
        const SizedBox(height: AppSpacing.unit),
        for (final dhikr in presets)
          Padding(
            padding: const EdgeInsetsDirectional.only(bottom: 12),
            child: Semantics(
              selected: tasbihCountId(content, dhikr) == current,
              child: AppCard(
                onTap: () {
                  ref
                      .read(tasbihProvider.notifier)
                      .choose(
                        tasbihCountId(ref.read(contentProvider), dhikr),
                        repeat: dhikr.repeat,
                      );
                  Navigator.of(context).pop();
                },
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      dhikr.text.replaceAll('\n', ' '),
                      textDirection: TextDirection.rtl,
                      textScaler: dhikrScaler(context, 20),
                      style: dhikrStyle(context, dhikr, 20),
                    ),
                    const SizedBox(height: AppSpacing.unit),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            l10n.timesOf(dhikr.repeat, settings),
                            style: theme.labelMedium?.copyWith(
                              color: colors.gold,
                            ),
                          ),
                        ),
                        if (tasbihCountId(content, dhikr) == current)
                          Icon(AppIcons.check, color: colors.gold),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _TargetDialog extends ConsumerStatefulWidget {
  const _TargetDialog(this.current);

  final int? current;

  @override
  ConsumerState<_TargetDialog> createState() => _TargetDialogState();
}

class _TargetDialogState extends ConsumerState<_TargetDialog> {
  late final _field = TextEditingController(
    text: widget.current == null
        ? ''
        : ref.read(settingsProvider).number(widget.current!),
  );
  bool _invalid = false;

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  void _save() {
    final text = _field.text.trim();
    final target = parseNumber(text);
    if (text.isNotEmpty &&
        (target == null || target < 1 || target > TasbihController.maxTarget)) {
      setState(() => _invalid = true);
      return;
    }
    ref.read(tasbihProvider.notifier).setTarget(target);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      scrollable: true,
      title: Text(l10n.setTarget),
      content: TextField(
        controller: _field,
        autofocus: true,
        keyboardType: TextInputType.number,
        onSubmitted: (_) => _save(),
        decoration: InputDecoration(
          helperText: l10n.targetField,
          helperMaxLines: 3,
          errorMaxLines: 3,
          errorText: _invalid ? l10n.targetInvalid : null,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        TextButton(onPressed: _save, child: Text(l10n.save)),
      ],
    );
  }
}

class _LogSheet extends ConsumerWidget {
  const _LogSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final theme = Theme.of(context).textTheme;
    final colors = context.colors;
    final log = ref.watch(tasbihLogProvider).value ?? const <TasbihEntry>[];
    final today = ref.watch(todayProvider);
    // Newest first, so the days come out in order.
    final days = <String, List<TasbihEntry>>{};
    for (final entry in log) {
      (days[settings.dayKeyAt(entry.finishedAt)] ??= []).add(entry);
    }
    int total(List<TasbihEntry>? entries) =>
        entries?.fold<int>(0, (sum, e) => sum + e.count) ?? 0;
    return ListView(
      shrinkWrap: true,
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.screenMargin,
        0,
        AppSpacing.screenMargin,
        AppSpacing.screenMargin,
      ),
      children: [
        Text(
          l10n.todayTotal(settings.number(total(days[today]))),
          textAlign: TextAlign.center,
          style: theme.headlineSmall,
        ),
        const SizedBox(height: AppSpacing.unit),
        const GoldDivider(),
        if (log.isEmpty) EmptyNote(l10n.tasbihLogEmpty),
        for (final MapEntry(key: day, value: entries) in days.entries) ...[
          const SizedBox(height: 16),
          SectionHeader(
            l10n.date(parseDayKey(day), settings, format: 'EEEE d MMMM'),
            trailing: Text(
              l10n.tasbihDayTotal(settings.number(total(entries))),
              style: theme.labelMedium?.copyWith(color: colors.gold),
            ),
          ),
          const SizedBox(height: AppSpacing.unit),
          ListGroup(
            children: [
              for (final entry in entries)
                NavRow(
                  title: l10n.tasbihEntry(
                    settings.number(entry.count),
                    l10n.timeOf(entry.finishedAt, settings),
                  ),
                  subtitle: entry.target == null
                      ? null
                      : l10n.tasbihTarget(settings.number(entry.target!)),
                ),
            ],
          ),
        ],
        if (log.isNotEmpty) ...[
          const SizedBox(height: 16),
          TextButton(
            onPressed: () => _clear(context, ref),
            child: Text(l10n.clearLog),
          ),
        ],
      ],
    );
  }

  Future<void> _clear(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: Text(l10n.clearLogConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.clearLog),
          ),
        ],
      ),
    );
    if (confirmed ?? false) await ref.read(databaseProvider).clearTasbihLog();
  }
}
