import 'dart:async';

import 'package:adhkari/app/horizon_arc.dart';
import 'package:adhkari/app/labels.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/platform.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/dhikr/dhikr_text.dart';
import 'package:adhkari/features/dhikr/documentation_sheet.dart';
import 'package:adhkari/features/session/session_controller.dart';
import 'package:adhkari/features/session/session_state.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class SessionScreen extends ConsumerStatefulWidget {
  const SessionScreen(this.kind, {super.key});

  final WirdKind kind;

  @override
  ConsumerState<SessionScreen> createState() => _SessionScreenState();
}

class _SessionScreenState extends ConsumerState<SessionScreen> {
  /// After a dhikr is completed, taps are ignored for a moment so that a fast
  /// reader does not count the next one by accident.
  static const _settleTime = Duration(milliseconds: 400);

  late final PlatformBridge _platform;
  Timer? _settling;

  SessionController get _controller =>
      ref.read(sessionProvider(widget.kind).notifier);

  @override
  void initState() {
    super.initState();
    _platform = ref.read(platformProvider);
    _platform.keepScreenOn(true).ignore();
    if (ref.read(settingsProvider).volumeCount) {
      _platform
        ..onVolumeKey = _count
        ..captureVolumeKeys(true).ignore();
    }
  }

  @override
  void dispose() {
    _settling?.cancel();
    _platform
      ..onVolumeKey = null
      ..keepScreenOn(false).ignore()
      ..captureVolumeKeys(false).ignore();
    super.dispose();
  }

  Future<void> _count() async {
    final session = ref.read(sessionProvider(widget.kind)).value;
    if (session == null || (_settling?.isActive ?? false)) return;
    if (session.finished || session.current.isComplete) return;
    // A volume key must not count behind a sheet.
    if (!(ModalRoute.of(context)?.isCurrent ?? true)) return;

    final completes = session.current.count + 1 >= session.current.dhikr.repeat;
    if (completes) {
      _settling = Timer(_settleTime, () {});
      SemanticsService.sendAnnouncement(
        View.of(context),
        AppLocalizations.of(context).dhikrCompleted,
        TextDirection.rtl,
      ).ignore();
    }
    if (ref.read(settingsProvider).haptics) {
      (completes ? HapticFeedback.heavyImpact() : HapticFeedback.lightImpact())
          .ignore();
    }
    await _controller.count();
  }

  void _next() {
    if (_settling?.isActive ?? false) return;
    _controller.next();
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider(widget.kind));
    return Scaffold(
      body: SafeArea(
        child: switch (session) {
          AsyncData(value: final s) when s.finished => _Finished(
            session: s,
            controller: _controller,
          ),
          AsyncData(value: final s) => _Reading(
            session: s,
            controller: _controller,
            onCount: _count,
            onNext: _next,
          ),
          AsyncError() => _LoadError(
            onRetry: () => ref.invalidate(sessionProvider(widget.kind)),
          ),
          _ => const SizedBox.shrink(),
        },
      ),
    );
  }
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsetsDirectional.all(AppSpacing.screenMargin),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(l10n.loadError, textAlign: TextAlign.center),
            const SizedBox(height: AppSpacing.unit * 2),
            FilledButton(onPressed: onRetry, child: Text(l10n.retry)),
          ],
        ),
      ),
    );
  }
}

class _Reading extends ConsumerWidget {
  const _Reading({
    required this.session,
    required this.controller,
    required this.onCount,
    required this.onNext,
  });

  final SessionState session;
  final SessionController controller;
  final VoidCallback onCount;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final dhikr = session.current.dhikr;
    final wird = l10n.wirdName(session.kind);
    final position = l10n.progressOf(
      settings.number(session.index + 1),
      settings.number(session.items.length),
    );
    return Column(
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: AppSpacing.unit / 2,
          ),
          child: Row(
            children: [
              IconButton(
                onPressed: () => context.pop(),
                tooltip: l10n.close,
                icon: const Icon(Icons.close),
              ),
              Expanded(
                child: Text(
                  '$wird\n$position',
                  textAlign: TextAlign.center,
                  semanticsLabel: l10n.positionLabel(wird, position),
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              IconButton(
                onPressed: () => showDocumentation(context, dhikr),
                tooltip: l10n.documentation,
                icon: const Icon(Icons.info_outline),
              ),
            ],
          ),
        ),
        ExcludeSemantics(
          child: LinearProgressIndicator(
            value: session.completeCount / session.items.length,
            minHeight: 3,
          ),
        ),
        Expanded(
          child: AnimatedSwitcher(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : AppMotion.standard,
            child: _ScrollingText(
              key: ValueKey(dhikr.id),
              child: Column(
                children: [
                  if (!dhikr.reviewed)
                    const Padding(
                      padding: EdgeInsetsDirectional.only(
                        bottom: AppSpacing.unit * 2,
                      ),
                      child: UnreviewedBadge(),
                    ),
                  DhikrText(dhikr, fontSize: settings.readingFontSize),
                  DhikrTranslation(dhikr),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.unit),
        _Counter(session: session, onCount: onCount, onNext: onNext),
        _Controls(session: session, controller: controller),
      ],
    );
  }
}

/// Centers short texts and scrolls long ones, with a visible scrollbar.
class _ScrollingText extends StatefulWidget {
  const _ScrollingText({required this.child, super.key});

  final Widget child;

  @override
  State<_ScrollingText> createState() => _ScrollingTextState();
}

class _ScrollingTextState extends State<_ScrollingText> {
  static const _vertical = AppSpacing.unit * 2;

  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) => Scrollbar(
        controller: _scroll,
        thumbVisibility: true,
        child: SingleChildScrollView(
          controller: _scroll,
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: AppSpacing.screenMargin,
            vertical: _vertical,
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: (box.maxHeight - _vertical * 2).clamp(
                0,
                double.infinity,
              ),
            ),
            child: Center(child: widget.child),
          ),
        ),
      ),
    );
  }
}

/// The counting area. The whole width is one large button within thumb reach.
class _Counter extends ConsumerWidget {
  const _Counter({
    required this.session,
    required this.onCount,
    required this.onNext,
  });

  final SessionState session;
  final VoidCallback onCount;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final onAccent = theme.colorScheme.onPrimary;
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final item = session.current;
    final done = settings.number(item.count);
    final total = settings.number(item.dhikr.repeat);
    final waiting = item.isComplete;
    final onTap = waiting ? onNext : onCount;

    return Padding(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: AppSpacing.screenMargin,
      ),
      child: Semantics(
        button: true,
        excludeSemantics: true,
        liveRegion: true,
        label: waiting ? l10n.next : l10n.counterLabel,
        value: l10n.progressOf(done, total),
        onTap: onTap,
        child: Material(
          color: theme.colorScheme.primary,
          borderRadius: BorderRadius.circular(AppSpacing.unit * 3),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            key: const ValueKey('counter'),
            enableFeedback: false,
            onTap: onTap,
            child: SizedBox(
              height: settings.seniorMode ? 152 : 128,
              width: double.infinity,
              child: Padding(
                padding: const EdgeInsetsDirectional.all(AppSpacing.unit),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: waiting
                      ? Text(
                          l10n.next,
                          style: theme.textTheme.headlineMedium?.copyWith(
                            color: onAccent,
                          ),
                        )
                      : Column(
                          children: [
                            Text(
                              done,
                              style: theme.textTheme.displayMedium?.copyWith(
                                color: onAccent,
                                fontWeight: FontWeight.w600,
                                height: 1.2,
                              ),
                            ),
                            Text(
                              l10n.outOf(total),
                              style: theme.textTheme.titleMedium?.copyWith(
                                color: onAccent,
                              ),
                            ),
                          ],
                        ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Controls extends StatelessWidget {
  const _Controls({required this.session, required this.controller});

  final SessionState session;
  final SessionController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsetsDirectional.all(AppSpacing.unit),
      child: Row(
        children: [
          _Control(
            icon: Icons.arrow_back,
            label: l10n.previous,
            onPressed: session.canGoBack ? controller.previous : null,
          ),
          _Control(
            icon: Icons.undo,
            label: l10n.undo,
            onPressed: session.canUndo ? controller.undo : null,
          ),
          _Control(
            icon: Icons.arrow_forward,
            label: l10n.skip,
            onPressed: controller.skip,
          ),
        ],
      ),
    );
  }
}

class _Control extends StatelessWidget {
  const _Control({required this.icon, required this.label, this.onPressed});

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: TextButton(
        onPressed: onPressed,
        style: TextButton.styleFrom(
          minimumSize: const Size.square(AppSpacing.minTouchTarget),
          padding: const EdgeInsetsDirectional.symmetric(
            vertical: AppSpacing.unit / 2,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon),
            FittedBox(fit: BoxFit.scaleDown, child: Text(label, maxLines: 1)),
          ],
        ),
      ),
    );
  }
}

/// The calm ending: the arc closes and one short sentence.
class _Finished extends ConsumerWidget {
  const _Finished({required this.session, required this.controller});

  final SessionState session;
  final SessionController controller;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final number = ref.watch(settingsProvider).number;
    final skipped = session.skippedCount;
    final onlySkipped = session.completeCount == 0;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsetsDirectional.all(AppSpacing.screenMargin),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!onlySkipped)
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : AppMotion.slow,
                builder: (context, value, _) =>
                    HorizonArc(progress: value, filled: true),
              ),
            const SizedBox(height: AppSpacing.unit * 3),
            Semantics(
              header: true,
              liveRegion: true,
              child: Text(
                onlySkipped
                    ? l10n.allSkipped
                    : l10n.wirdDone(l10n.wirdName(session.kind)),
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineSmall,
              ),
            ),
            const SizedBox(height: AppSpacing.unit * 4),
            FilledButton(
              onPressed: () => context.pop(),
              child: Text(l10n.backHome),
            ),
            if (skipped > 0) ...[
              const SizedBox(height: AppSpacing.unit),
              OutlinedButton(
                onPressed: controller.reopenSkipped,
                child: Text(l10n.returnToSkipped(number(skipped))),
              ),
            ],
            if (session.minutes != null) ...[
              const SizedBox(height: AppSpacing.unit),
              OutlinedButton(
                onPressed: () => controller.limitTo(null),
                child: Text(l10n.continueFullWird),
              ),
            ],
            const SizedBox(height: AppSpacing.unit),
            Wrap(
              alignment: WrapAlignment.center,
              children: [
                if (session.canUndo)
                  TextButton(
                    onPressed: controller.undo,
                    child: Text(l10n.undo),
                  ),
                TextButton(
                  onPressed: controller.restart,
                  child: Text(l10n.readAgain),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
