import 'dart:async';

import 'package:adhkari/core/host.dart';
import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/labels.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/app_icon_badge.dart';
import 'package:adhkari/app/widgets/gold_divider.dart';
import 'package:adhkari/app/widgets/medallion.dart';
import 'package:adhkari/core/clock.dart';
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
import 'package:adhkari/features/my_wird/my_wird_controller.dart';
import 'package:adhkari/features/my_wird/sender.dart';
import 'package:adhkari/features/session/reading_controller.dart';
import 'package:adhkari/features/session/session_controller.dart';
import 'package:adhkari/features/session/session_state.dart';
import 'package:adhkari/features/share/send_offer.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The reading of one wird of the content.
class SessionScreen extends StatelessWidget {
  const SessionScreen(this.kind, {this.at, super.key});

  final WirdKind kind;

  /// The dhikr to open at, once. Without it, the reading goes on where it was.
  final String? at;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ReadingScreen(
      sessionProvider(kind),
      name: l10n.wirdName(kind),
      backLabel: l10n.backHome,
      at: at,
    );
  }
}

/// A wird read one dhikr at a time with a counter, to its closing view.
class ReadingScreen extends ConsumerStatefulWidget {
  const ReadingScreen(
    this.provider, {
    required this.name,
    required this.backLabel,
    this.at,
    super.key,
  });

  final AsyncNotifierProvider<ReadingController, SessionState> provider;

  /// The name of the wird.
  final String name;

  /// The button of the closing view that leaves the reading.
  final String backLabel;
  final String? at;

  @override
  ConsumerState<ReadingScreen> createState() => _ReadingScreenState();
}

class _ReadingScreenState extends ConsumerState<ReadingScreen> {
  /// After a dhikr is completed, taps are ignored for a moment so that a fast
  /// reader does not count the next one by accident.
  static const _settleTime = Duration(milliseconds: 400);

  /// The reading opened last. A tapped notification can open a new one before
  /// the old one is gone, which must not take the screen and keys from it.
  static _ReadingScreenState? _latest;

  /// Long enough for a new day to begin a new reading. A shorter look at
  /// something else around midnight does not break into one.
  static const _newDayAfter = Duration(minutes: 30);

  late final PlatformBridge _platform;
  late final AppLifecycleListener _lifecycle;
  DateTime? _hiddenAt;
  bool _keys = false;
  Timer? _settling;

  /// Whether the reading stands where [ReadingScreen.at] asked for.
  late bool _placed = widget.at == null;

  ReadingController get _controller => ref.read(widget.provider.notifier);

  @override
  void initState() {
    super.initState();
    _platform = ref.read(platformProvider);
    _latest = this;
    _platform.keepScreenOn(true).ignore();
    _lifecycle = AppLifecycleListener(
      onHide: () => _hiddenAt ??= ref.read(clockProvider)(),
      onResume: _startNewDay,
    );
    if (!_placed) _openAt(widget.at!);
  }

  Future<void> _openAt(String id) async {
    try {
      await ref.read(widget.provider.future);
      await _controller.openAt(id);
    } finally {
      // A reading that failed to load shows its own message.
      if (mounted) setState(() => _placed = true);
    }
  }

  @override
  void dispose() {
    _settling?.cancel();
    _lifecycle.dispose();
    if (_latest == this) {
      _takeKeys(false);
      _latest = null;
      _platform.keepScreenOn(false).ignore();
    }
    super.dispose();
  }

  /// The volume keys count only while there is something to count in front of
  /// the user. Everywhere else they change the volume.
  void _takeKeys(bool take) {
    if (take == _keys || _latest != this) return;
    _keys = take;
    // Another screen may have taken them since: they are its own then.
    if (!take && _platform.onVolumeKey != _count) return;
    _platform
      ..onVolumeKey = take ? _count : null
      ..captureVolumeKeys(take).ignore();
  }

  /// Left open since another day: today's reading, not that one.
  void _startNewDay() {
    final hiddenAt = _hiddenAt;
    _hiddenAt = null;
    final session = ref.read(widget.provider).value;
    if (hiddenAt == null || session == null) return;
    final now = ref.read(clockProvider)();
    if (now.difference(hiddenAt) < _newDayAfter) return;
    if (ref.read(settingsProvider).dayKeyAt(now) == session.day) return;
    ref.invalidate(widget.provider);
  }

  Future<void> _count() async {
    final session = ref.read(widget.provider).value;
    if (session == null || (_settling?.isActive ?? false)) return;
    if (session.finished || session.current.isComplete) return;
    // A volume key must not count behind a sheet.
    if (!(ModalRoute.of(context)?.isCurrent ?? true)) return;

    final completes = session.current.count + 1 >= session.current.times;
    if (completes) {
      _settling = Timer(_settleTime, () {});
      SemanticsService.sendAnnouncement(
        View.of(context),
        AppLocalizations.of(context).dhikrCompleted,
        TextDirection.rtl,
      ).ignore();
    }
    if (ref.read(settingsProvider).haptics) {
      _platform.vibrate(strong: completes).ignore();
    }
    await _controller.count();
  }

  void _next() {
    if (_settling?.isActive ?? false) return;
    _controller.next();
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(widget.provider);
    final reading = session.value;
    _takeKeys(
      !isIOS &&
          ref.watch(settingsProvider.select((s) => s.volumeCount)) &&
          (ModalRoute.isCurrentOf(context) ?? true) &&
          reading != null &&
          reading.items.isNotEmpty &&
          !reading.finished,
    );
    return Scaffold(
      body: SafeArea(
        child: switch (session) {
          // Not the stored dhikr for a moment and then the one asked for.
          AsyncData() when !_placed => const SizedBox.shrink(),
          // Only a wird of the user can have nothing left to read.
          AsyncData(value: final s) when s.items.isEmpty => _Nothing(
            backLabel: widget.backLabel,
          ),
          AsyncData(value: final s) when s.finished => _Finished(
            session: s,
            controller: _controller,
            name: widget.name,
            backLabel: widget.backLabel,
          ),
          AsyncData(value: final s) => _Reading(
            session: s,
            name: widget.name,
            controller: _controller,
            onCount: _count,
            onNext: _next,
          ),
          AsyncError() => _LoadError(
            onRetry: () => ref.invalidate(widget.provider),
          ),
          _ => const SizedBox.shrink(),
        },
      ),
    );
  }
}

class _Nothing extends StatelessWidget {
  const _Nothing({required this.backLabel});

  final String backLabel;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsetsDirectional.all(AppSpacing.screenMargin),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(l10n.myWirdNothing, textAlign: TextAlign.center),
            const SizedBox(height: AppSpacing.unit * 2),
            FilledButton(
              onPressed: () => context.pop(),
              child: Text(backLabel),
            ),
          ],
        ),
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
    required this.name,
    required this.controller,
    required this.onCount,
    required this.onNext,
  });

  final SessionState session;
  final String name;
  final ReadingController controller;
  final VoidCallback onCount;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _TopBar(session: session, name: name),
        _Progress(value: session.completeCount / session.items.length),
        Expanded(
          child: DhikrPager(
            count: session.items.length,
            index: session.index,
            onSwiped: controller.goTo,
            page: (context, i) {
              final item = session.items[i];
              return DhikrPage(
                item.dhikr,
                times: item.times,
                key: ValueKey(item.dhikr.id),
              );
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
  const _TopBar({required this.session, required this.name});

  final SessionState session;
  final String name;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final number = ref.watch(settingsProvider).number;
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
                    TextSpan(text: '$name\n'),
                    TextSpan(text: position, style: theme.textTheme.bodySmall),
                  ],
                ),
                // Beside the back button, as the three buttons at the end
                // leave no middle to stand in.
                textAlign: TextAlign.start,
                semanticsLabel: l10n.positionLabel(name, position),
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
      total: settings.number(item.times),
      progress: item.count / item.times,
      single: item.times == 1,
      doneLabel: item.isComplete ? l10n.next : null,
      onTap: item.isComplete ? onNext : onCount,
    );
  }
}

class _Controls extends StatelessWidget {
  const _Controls({required this.session, required this.controller});

  final SessionState session;
  final ReadingController controller;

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

/// The calm ending: the book of the app with a check, and one short sentence.
class _Finished extends ConsumerWidget {
  const _Finished({
    required this.session,
    required this.controller,
    required this.name,
    required this.backLabel,
  });

  final SessionState session;
  final ReadingController controller;
  final String name;
  final String backLabel;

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
            if (!onlySkipped) const Center(child: _FinishedSign()),
            const SizedBox(height: AppSpacing.unit * 4),
            Semantics(
              header: true,
              liveRegion: true,
              child: Text(
                onlySkipped ? l10n.allSkipped : l10n.wirdDone(name),
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineSmall,
              ),
            ),
            const SizedBox(height: AppSpacing.unit * 2),
            const GoldDivider(),
            const SizedBox(height: AppSpacing.unit * 4),
            FilledButton(
              onPressed: () => context.pop(),
              child: Text(backLabel),
            ),
            if (skipped > 0) ...[
              const SizedBox(height: AppSpacing.unit),
              OutlinedButton(
                onPressed: controller.reopenSkipped,
                child: Text(l10n.returnToSkipped(number(skipped))),
              ),
            ],
            if (controller case final SessionController wird
                when session.minutes != null) ...[
              const SizedBox(height: AppSpacing.unit),
              OutlinedButton(
                onPressed: () => wird.limitTo(null),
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
            // Under everything that ends the reading, so it delays nothing.
            if (!onlySkipped)
              if (controller is MyWirdController)
                // Answering the sender comes before sending on.
                ReplyOffer(
                  key: const ValueKey('reply'),
                  read: {
                    for (final item in session.items)
                      if (item.isComplete) item.dhikr.id,
                  },
                  otherwise: SendOfferCard(session.items),
                )
              else
                SendOfferCard(session.items),
          ],
        ),
      ),
    );
  }
}

/// The book of the app in a soft disc, with a check under it. It grows into
/// place once, and stands still with reduced motion.
class _FinishedSign extends StatelessWidget {
  const _FinishedSign();

  static const _check = 48.0;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    // Smaller on a short screen, so that the words stay near.
    final side = MediaQuery.sizeOf(context).height < 700 ? 136.0 : 184.0;
    return ExcludeSemantics(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : AppMotion.slow,
        curve: AppMotion.curve,
        builder: (context, value, child) => Opacity(
          opacity: value,
          child: Transform.scale(scale: 0.94 + 0.06 * value, child: child),
        ),
        child: SizedBox(
          width: side,
          height: side + _check / 4,
          child: Stack(
            alignment: Alignment.topCenter,
            children: [
              Medallion(
                size: side,
                child: AppMark(size: side * 0.6),
              ),
              Positioned(
                bottom: 0,
                child: Container(
                  width: _check,
                  height: _check,
                  decoration: BoxDecoration(
                    color: colors.gold,
                    shape: BoxShape.circle,
                    border: Border.all(color: colors.background, width: 3),
                  ),
                  child: Icon(
                    AppIcons.check,
                    size: AppIconSize.normal,
                    color: colors.onGold,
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
