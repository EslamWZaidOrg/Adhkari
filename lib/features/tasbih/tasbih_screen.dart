import 'dart:math';

import 'package:adhkari/app/labels.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/arabic_text.dart';
import 'package:adhkari/core/clock.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/dhikr/dhikr_text.dart';
import 'package:adhkari/features/dhikr/documentation_sheet.dart';
import 'package:adhkari/features/library/library_screen.dart';
import 'package:adhkari/features/tasbih/tasbih_controller.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// A free counter with an optional target.
class TasbihScreen extends ConsumerWidget {
  const TasbihScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final tasbih = ref.watch(tasbihProvider).value ?? const TasbihState();
    final controller = ref.read(tasbihProvider.notifier);
    final target = tasbih.target;
    final dhikr = tasbih.dhikr == null
        ? null
        : ref.watch(contentProvider).byId(tasbih.dhikr!);

    void onCount() {
      if (settings.haptics) {
        (tasbih.count + 1 == target
                ? HapticFeedback.heavyImpact()
                : HapticFeedback.lightImpact())
            .ignore();
      }
      controller.count();
    }

    void openSheet(Widget sheet) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => sheet,
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.tabTasbih),
        actionsPadding: const EdgeInsetsDirectional.only(end: AppSpacing.unit),
        actions: [
          IconButton(
            onPressed: () => openSheet(const _PresetsSheet()),
            tooltip: l10n.presets,
            icon: const Icon(Icons.format_list_bulleted),
          ),
          IconButton(
            onPressed: () => openSheet(const _LogSheet()),
            tooltip: l10n.tasbihLog,
            icon: const Icon(Icons.history),
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          // With a text above it the ring is smaller and the text takes a
          // limited height, so that the number stays in sight.
          final large = MediaQuery.textScalerOf(context).scale(16) > 21;
          final size = min(
            constraints.maxWidth - AppSpacing.screenMargin * 2,
            dhikr == null
                ? (constraints.maxHeight * 0.58).clamp(200.0, 340.0)
                : (constraints.maxHeight * 0.44).clamp(
                    large ? 144.0 : 168.0,
                    320.0,
                  ),
          );
          // At least one whole line of the text.
          final textHeight = dhikr == null
              ? 0.0
              : max(
                  dhikrScaler(
                        context,
                        settings.readingFontSize,
                      ).scale(settings.readingFontSize) *
                      dhikrStyle(context, dhikr, 1).height!,
                  constraints.maxHeight * 0.32,
                );
          return CustomScrollView(
            slivers: [
              SliverFillRemaining(
                hasScrollBody: false,
                child: Padding(
                  padding: const EdgeInsetsDirectional.symmetric(
                    horizontal: AppSpacing.screenMargin,
                    vertical: AppSpacing.unit,
                  ),
                  child: Column(
                    children: [
                      Wrap(
                        alignment: WrapAlignment.center,
                        spacing: AppSpacing.unit,
                        children: [
                          OutlinedButton.icon(
                            onPressed: () => showDialog<void>(
                              context: context,
                              builder: (_) => _TargetDialog(target),
                            ),
                            icon: const Icon(
                              Icons.flag_outlined,
                              size: AppIconSize.inline,
                            ),
                            label: Text(
                              target == null
                                  ? l10n.setTarget
                                  : l10n.tasbihTarget(settings.number(target)),
                              textAlign: TextAlign.center,
                            ),
                          ),
                          // Only the icon where a second row would push the
                          // number out of sight.
                          if (dhikr != null && large)
                            IconButton(
                              onPressed: controller.removePreset,
                              tooltip: l10n.removePreset,
                              icon: const Icon(Icons.close),
                            )
                          else if (dhikr != null)
                            TextButton.icon(
                              onPressed: controller.removePreset,
                              icon: const Icon(
                                Icons.close,
                                size: AppIconSize.inline,
                              ),
                              label: Text(l10n.removePreset),
                            ),
                        ],
                      ),
                      Expanded(
                        child: _Counter(
                          tasbih: tasbih,
                          dhikr: dhikr,
                          size: size,
                          textHeight: textHeight,
                          onCount: onCount,
                        ),
                      ),
                      Wrap(
                        alignment: WrapAlignment.center,
                        spacing: AppSpacing.unit * 3,
                        children: [
                          TextButton.icon(
                            onPressed: tasbih.count > 0
                                ? controller.undo
                                : null,
                            icon: const Icon(Icons.undo),
                            label: Text(l10n.undo),
                          ),
                          TextButton.icon(
                            onPressed: tasbih.count > 0
                                ? controller.finish
                                : null,
                            icon: const Icon(Icons.restart_alt),
                            label: Text(l10n.tasbihReset),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// The counting area: the text of the preset, if any, above the ring. All of it
/// counts when tapped.
class _Counter extends ConsumerStatefulWidget {
  const _Counter({
    required this.tasbih,
    required this.dhikr,
    required this.size,
    required this.textHeight,
    required this.onCount,
  });

  final TasbihState tasbih;
  final Dhikr? dhikr;
  final double size;

  /// A longer text of a preset scrolls inside this height.
  final double textHeight;
  final VoidCallback onCount;

  @override
  ConsumerState<_Counter> createState() => _CounterState();
}

class _CounterState extends ConsumerState<_Counter> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final colors = context.colors;
    final theme = Theme.of(context).textTheme;
    final tasbih = widget.tasbih;
    final dhikr = widget.dhikr;
    final target = tasbih.target;
    final count = settings.number(tasbih.count);
    final size = widget.size;
    final still = MediaQuery.disableAnimationsOf(context);
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        key: const ValueKey('tasbih-counter'),
        // The ring below carries the semantics.
        excludeFromSemantics: true,
        enableFeedback: false,
        borderRadius: BorderRadius.circular(AppRadius.large),
        onTap: widget.onCount,
        onHighlightChanged: (value) => setState(() => _pressed = value),
        child: Padding(
          padding: const EdgeInsetsDirectional.symmetric(vertical: 16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (dhikr != null) ...[
                ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: widget.textHeight),
                  child: _PresetText(
                    dhikr,
                    fontSize: settings.readingFontSize,
                    key: ValueKey(dhikr.id),
                  ),
                ),
                if (!dhikr.reviewed) ...const [
                  SizedBox(height: AppSpacing.unit),
                  UnreviewedBadge(),
                ],
                const SizedBox(height: AppSpacing.unit * 3),
              ],
              Semantics(
                button: true,
                liveRegion: true,
                excludeSemantics: true,
                label: l10n.counterLabel,
                value: target == null
                    ? count
                    : l10n.progressOf(count, settings.number(target)),
                onTap: widget.onCount,
                child: AnimatedScale(
                  scale: _pressed && !still ? 0.97 : 1,
                  duration: AppMotion.fast,
                  curve: AppMotion.curve,
                  child: SizedBox.square(
                    dimension: size,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Positioned.fill(
                          child: RepaintBoundary(
                            child: CustomPaint(
                              painter: _RosettePainter(
                                gold: colors.gold,
                                goldBright: colors.goldBright,
                              ),
                            ),
                          ),
                        ),
                        Container(
                          width: size * 0.64,
                          height: size * 0.64,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: colors.heroGradient,
                            boxShadow: colors.softShadow,
                          ),
                        ),
                        ProgressRing(
                          value: target == null ? 0 : tasbih.count / target,
                          size: size * 0.68,
                          stroke: 5,
                        ),
                        SizedBox(
                          width: size * 0.48,
                          height: size * 0.3,
                          child: AnimatedSwitcher(
                            duration: still ? Duration.zero : AppMotion.fast,
                            switchInCurve: AppMotion.curve,
                            transitionBuilder: (child, animation) =>
                                FadeTransition(
                                  opacity: animation,
                                  child: ScaleTransition(
                                    scale: Tween(
                                      begin: 0.92,
                                      end: 1.0,
                                    ).animate(animation),
                                    child: child,
                                  ),
                                ),
                            child: FittedBox(
                              key: ValueKey(count),
                              fit: BoxFit.scaleDown,
                              child: Text(
                                count,
                                textScaler: TextScaler.noScaling,
                                style: theme.displayLarge?.copyWith(
                                  fontSize: size * 0.24,
                                  height: 1.3,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.unit),
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 32),
                child: tasbih.reached
                    ? Semantics(
                        liveRegion: true,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.check_circle, color: colors.gold),
                            const SizedBox(width: AppSpacing.unit),
                            Flexible(
                              child: Text(
                                l10n.targetReached,
                                textAlign: TextAlign.center,
                                style: theme.titleMedium?.copyWith(
                                  color: colors.gold,
                                ),
                              ),
                            ),
                          ],
                        ),
                      )
                    : null,
              ),
            ],
          ),
        ),
      ),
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

/// Two turned squares and two hairline circles around the ring.
class _RosettePainter extends CustomPainter {
  const _RosettePainter({required this.gold, required this.goldBright});

  final Color gold;
  final Color goldBright;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2 - 1;
    Paint line(double width, double alpha) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..color = gold.withValues(alpha: alpha);

    canvas
      ..drawCircle(center, radius, line(1, 0.22))
      ..drawPath(eightPointStar(center, radius), line(1, 0.55))
      ..drawPath(eightPointStar(center, radius * 0.95), line(0.6, 0.25));
    for (var square = 0; square < 2; square++) {
      final path = Path();
      for (var i = 0; i < 4; i++) {
        final angle = square * pi / 4 + i * pi / 2;
        final point = center + Offset(cos(angle), sin(angle)) * radius;
        i == 0
            ? path.moveTo(point.dx, point.dy)
            : path.lineTo(point.dx, point.dy);
      }
      canvas.drawPath(path..close(), line(0.6, 0.18));
    }
    final bead = Paint()..color = goldBright;
    for (var i = 0; i < 8; i++) {
      final angle = pi / 8 + i * pi / 4;
      canvas.drawCircle(
        center + Offset(cos(angle), sin(angle)) * radius * 0.89,
        max(1.2, radius * 0.014),
        bead,
      );
    }
  }

  @override
  bool shouldRepaint(_RosettePainter old) =>
      old.gold != gold || old.goldBright != goldBright;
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
              selected: dhikr.id == current,
              child: AppCard(
                onTap: () {
                  ref.read(tasbihProvider.notifier).choose(dhikr);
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
                            l10n.repeatTimes(settings.number(dhikr.repeat)),
                            style: theme.labelMedium?.copyWith(
                              color: colors.gold,
                            ),
                          ),
                        ),
                        if (dhikr.id == current)
                          Icon(Icons.check, color: colors.gold),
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
