import 'dart:async';

import 'package:adhkari/app/horizon_arc.dart';
import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/labels.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/gold_divider.dart';
import 'package:adhkari/app/widgets/star_medallion.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/platform.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/dhikr/counter_button.dart';
import 'package:adhkari/features/dhikr/dhikr_actions.dart';
import 'package:adhkari/features/dhikr/dhikr_page.dart';
import 'package:adhkari/features/dhikr/dhikr_pager.dart';
import 'package:adhkari/features/dhikr/documentation_sheet.dart';
import 'package:adhkari/features/dhikr/favorite_button.dart';
import 'package:adhkari/features/dhikr/quiet_action.dart';
import 'package:adhkari/features/session/session_controller.dart';
import 'package:adhkari/features/session/session_state.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class SessionScreen extends ConsumerStatefulWidget {
  const SessionScreen(this.kind, {this.at, super.key});

  final WirdKind kind;

  /// The dhikr to open at, once. Without it, the reading goes on where it was.
  final String? at;

  @override
  ConsumerState<SessionScreen> createState() => _SessionScreenState();
}

class _SessionScreenState extends ConsumerState<SessionScreen> {
  /// After a dhikr is completed, taps are ignored for a moment so that a fast
  /// reader does not count the next one by accident.
  static const _settleTime = Duration(milliseconds: 400);

  late final PlatformBridge _platform;
  Timer? _settling;

  /// Whether the reading stands where [SessionScreen.at] asked for.
  late bool _placed = widget.at == null;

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
    if (!_placed) _openAt(widget.at!);
  }

  Future<void> _openAt(String id) async {
    try {
      await ref.read(sessionProvider(widget.kind).future);
      await _controller.openAt(id);
    } finally {
      // A reading that failed to load shows its own message.
      if (mounted) setState(() => _placed = true);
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
          // Not the stored dhikr for a moment and then the one asked for.
          AsyncData() when !_placed => const SizedBox.shrink(),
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

class _Reading extends StatelessWidget {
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
  Widget build(BuildContext context) {
    return Column(
      children: [
        _TopBar(session: session),
        _Progress(value: session.completeCount / session.items.length),
        Expanded(
          child: DhikrPager(
            count: session.items.length,
            index: session.index,
            onSwiped: controller.goTo,
            page: (context, i) {
              final dhikr = session.items[i].dhikr;
              return DhikrPage(dhikr, key: ValueKey(dhikr.id));
            },
          ),
        ),
        const SizedBox(height: AppSpacing.unit / 2),
        _Counter(session: session, onCount: onCount, onNext: onNext),
        _Controls(session: session, controller: controller),
      ],
    );
  }
}

class _TopBar extends ConsumerWidget {
  const _TopBar({required this.session});

  final SessionState session;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final number = ref.watch(settingsProvider).number;
    final wird = l10n.wirdName(session.kind);
    final position = l10n.progressOf(
      number(session.index + 1),
      number(session.items.length),
    );
    return Padding(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: AppSpacing.unit,
        vertical: AppSpacing.unit / 2,
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: () => context.pop(),
            tooltip: l10n.close,
            icon: const Icon(AppIcons.back),
          ),
          Expanded(
            // Limited like the title of an app bar, to leave room to read.
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.4,
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: '$wird\n'),
                    TextSpan(text: position, style: theme.textTheme.bodySmall),
                  ],
                ),
                // Beside the back button, as the three buttons at the end
                // leave no middle to stand in.
                textAlign: TextAlign.start,
                semanticsLabel: l10n.positionLabel(wird, position),
                style: theme.textTheme.titleSmall,
              ),
            ),
          ),
          ShareButton(session.current.dhikr),
          FavoriteButton(session.current.dhikr),
          IconButton(
            onPressed: () => showDocumentation(context, session.current.dhikr),
            tooltip: l10n.documentation,
            icon: const Icon(AppIcons.info),
          ),
        ],
      ),
    );
  }
}

/// The thin gold line under the top bar. The position in words is above it.
class _Progress extends StatelessWidget {
  const _Progress({required this.value});

  final double value;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Padding(
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: AppSpacing.screenMargin,
        ),
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: value),
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : AppMotion.standard,
          curve: AppMotion.curve,
          builder: (context, value, _) => LinearProgressIndicator(
            value: value,
            minHeight: 2,
            borderRadius: BorderRadius.circular(1),
          ),
        ),
      ),
    );
  }
}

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
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final item = session.current;
    return CounterButton(
      subject: item.dhikr.id,
      done: settings.number(item.count),
      total: settings.number(item.dhikr.repeat),
      progress: item.count / item.dhikr.repeat,
      single: item.dhikr.repeat == 1,
      doneLabel: item.isComplete ? l10n.next : null,
      onTap: item.isComplete ? onNext : onCount,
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
      // Ordered like the pages: the next one lies to the left.
      child: Row(
        textDirection: TextDirection.rtl,
        children: [
          Expanded(
            child: QuietAction(
              iconDirection: TextDirection.rtl,
              icon: AppIcons.previous,
              label: l10n.previous,
              onPressed: session.canGoBack ? controller.previous : null,
            ),
          ),
          Expanded(
            child: QuietAction(
              icon: AppIcons.undo,
              label: l10n.undo,
              onPressed: session.canUndo ? controller.undo : null,
            ),
          ),
          Expanded(
            child: QuietAction(
              iconDirection: TextDirection.rtl,
              icon: AppIcons.next,
              label: l10n.skip,
              onPressed: controller.skip,
            ),
          ),
        ],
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
            if (!onlySkipped) ...[
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : AppMotion.slow,
                builder: (context, value, _) =>
                    HorizonArc(progress: value, filled: true),
              ),
              const SizedBox(height: AppSpacing.unit * 4),
              Center(
                child: StarMedallion(
                  size: 144,
                  child: Icon(
                    AppIcons.check,
                    size: AppIconSize.feature,
                    color: context.colors.gold,
                  ),
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.unit * 4),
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
            const SizedBox(height: AppSpacing.unit * 2),
            const GoldDivider(),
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
