import 'dart:async';

import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/labels.dart';
import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/my_wird.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/library/library_screen.dart';
import 'package:adhkari/features/my_wird/add_adhkar_screen.dart';
import 'package:adhkari/features/my_wird/my_wird_action.dart';
import 'package:adhkari/features/my_wird/my_wird_controller.dart';
import 'package:adhkari/features/my_wird/send_wird_sheet.dart';
import 'package:adhkari/features/session/session_screen.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The wird of the user, read with the screen of every wird.
class MyWirdReadingScreen extends StatelessWidget {
  const MyWirdReadingScreen({this.at, super.key});

  final String? at;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ReadingScreen(
      myWirdSessionProvider,
      name: l10n.myWird,
      backLabel: l10n.backToMyWird,
      at: at,
    );
  }
}

/// The adhkar of the user's wird: listed as any wird, or being edited.
class MyWirdScreen extends ConsumerStatefulWidget {
  const MyWirdScreen({super.key});

  @override
  ConsumerState<MyWirdScreen> createState() => _MyWirdScreenState();
}

class _MyWirdScreenState extends ConsumerState<MyWirdScreen> {
  bool _editing = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final wird = ref.watch(myWirdProvider);
    final empty = wird?.isEmpty ?? false;
    // Removing the last dhikr ends the editing.
    final editing = _editing && !empty;
    return PopScope(
      // Back ends the editing before it leaves the screen.
      canPop: !editing,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _editing = false);
      },
      child: Scaffold(
        appBar: AppBar(
          title: editing ? Text(l10n.myWirdEdit) : null,
          actionsPadding: const EdgeInsetsDirectional.only(
            end: AppSpacing.unit,
          ),
          actions: [
            if (wird != null && !empty)
              if (editing)
                TextButton(
                  onPressed: () => setState(() => _editing = false),
                  child: Text(l10n.done),
                )
              else ...[
                IconButton(
                  onPressed: () => showWirdSendChoice(context, wird),
                  tooltip: l10n.myWirdShare,
                  icon: const Icon(AppIcons.share),
                ),
                IconButton(
                  onPressed: () => setState(() => _editing = true),
                  tooltip: l10n.myWirdEditAction,
                  icon: const Icon(AppIcons.edit),
                ),
              ],
          ],
        ),
        body: switch (wird) {
          null => const SizedBox.shrink(),
          // Adding from here leads to the list, not back into editing.
          [] => _Empty(onAdd: () => _editing = false),
          _ when editing => _EditList(wird),
          _ => _List(wird),
        },
      ),
    );
  }
}

/// The way in for a code that came in a message.
class _HaveCode extends StatelessWidget {
  const _HaveCode();

  @override
  Widget build(BuildContext context) => TextButton.icon(
    onPressed: () => showWirdCodeSheet(context),
    icon: const Icon(AppIcons.paste),
    label: Text(
      AppLocalizations.of(context).familyEnterCode,
      textAlign: TextAlign.center,
    ),
  );
}

class _Empty extends StatelessWidget {
  const _Empty({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    return SafeArea(
      top: false,
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsetsDirectional.all(AppSpacing.screenMargin),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ExcludeSemantics(
                child: StarMedallion(
                  size: 128,
                  child: Icon(
                    AppIcons.myWird,
                    size: AppIconSize.feature,
                    color: context.colors.gold,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.unit * 3),
              Semantics(
                header: true,
                child: Text(
                  l10n.myWird,
                  textAlign: TextAlign.center,
                  style: theme.headlineSmall,
                ),
              ),
              const SizedBox(height: AppSpacing.unit),
              Text(
                l10n.myWirdEmpty,
                textAlign: TextAlign.center,
                style: theme.bodyLarge?.copyWith(
                  color: context.colors.textSecondary,
                ),
              ),
              const SizedBox(height: AppSpacing.unit * 3),
              FilledButton.icon(
                onPressed: () {
                  onAdd();
                  context.push(AppRoutes.myWirdAdd);
                },
                icon: const Icon(AppIcons.add),
                label: Text(l10n.myWirdAdd),
              ),
              const SizedBox(height: AppSpacing.unit),
              const _HaveCode(),
            ],
          ),
        ),
      ),
    );
  }
}

class _List extends ConsumerWidget {
  const _List(this.wird);

  final List<MyWirdEntry> wird;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final number = ref.watch(settingsProvider).number;
    final counts = ref.watch(myWirdCountsProvider);
    final done = myWirdDone(wird, counts);
    final started = counts.values.any((c) => c > 0);
    return DhikrList(
      [for (final e in wird) e.dhikr],
      header: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(
            icon: AppIcons.myWird,
            name: l10n.myWird,
            count: l10n.myWirdSize(wird.length, number(wird.length)),
          ),
          // Once all of it is read, there is nothing to start.
          if (done < wird.length)
            FilledButton(
              onPressed: () => context.push(AppRoutes.myWirdReading()),
              child: Text(started ? l10n.resume : l10n.start),
            ),
        ],
      ),
      footer: const _HaveCode(),
      tile: (i) {
        final entry = wird[i];
        final id = entry.dhikr.id;
        return DhikrTile(
          entry.dhikr,
          key: ValueKey(id),
          tally: (times: entry.times, count: counts[id] ?? 0),
          position: (i + 1, wird.length),
          onTap: () => context.push(AppRoutes.myWirdReading(at: id)),
        );
      },
    );
  }
}

class _EditList extends ConsumerStatefulWidget {
  const _EditList(this.wird);

  final List<MyWirdEntry> wird;

  @override
  ConsumerState<_EditList> createState() => _EditListState();
}

class _EditListState extends ConsumerState<_EditList> {
  /// The order the user just made, until the stored one catches up.
  List<String>? _order;

  List<MyWirdEntry> get _shown {
    final order = _order;
    if (order == null) return widget.wird;
    final byId = {for (final e in widget.wird) e.dhikr.id: e};
    // An addition or a removal replaces what was just moved.
    if (order.length != byId.length || !order.every(byId.containsKey)) {
      return widget.wird;
    }
    return [for (final id in order) byId[id]!];
  }

  @override
  void didUpdateWidget(_EditList old) {
    super.didUpdateWidget(old);
    final stored = [for (final e in widget.wird) e.dhikr.id].join(' ');
    if (_order?.join(' ') == stored) _order = null;
  }

  void _move(int from, int to) {
    final ids = [for (final e in _shown) e.dhikr.id];
    if (to < 0 || to >= ids.length || from == to) return;
    ids.insert(to, ids.removeAt(from));
    setState(() => _order = ids);
    unawaited(ref.read(databaseProvider).orderMyWird(ids));
  }

  Future<void> _remove(MyWirdEntry entry) async {
    final db = ref.read(databaseProvider);
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    await db.removeFromMyWird(entry.dhikr.id);
    showUndoSnackBar(
      messenger,
      message: l10n.removedFromMyWird,
      undoLabel: l10n.undo,
      onUndo: () => db.restoreMyWirdItem(entry.item),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final wird = _shown;
    return SafeArea(
      top: false,
      bottom: false,
      child: ReorderableListView.builder(
        padding: EdgeInsetsDirectional.fromSTEB(
          AppSpacing.screenMargin,
          AppSpacing.unit,
          AppSpacing.screenMargin,
          AppSpacing.unit * 4 + MediaQuery.paddingOf(context).bottom,
        ).resolve(Directionality.of(context)),
        buildDefaultDragHandles: false,
        // The card lifts as it is, without a rectangle behind it.
        proxyDecorator: (child, _, _) =>
            Material(type: MaterialType.transparency, child: child),
        header: Padding(
          padding: const EdgeInsetsDirectional.only(bottom: 12),
          child: OutlinedButton.icon(
            onPressed: () => context.push(AppRoutes.myWirdAdd),
            icon: const Icon(AppIcons.add),
            label: Text(l10n.myWirdAdd),
          ),
        ),
        itemCount: wird.length,
        onReorderItem: _move,
        itemBuilder: (context, i) {
          final entry = wird[i];
          return Padding(
            key: ValueKey(entry.dhikr.id),
            padding: const EdgeInsetsDirectional.only(bottom: 12),
            child: ReorderableDelayedDragStartListener(
              index: i,
              child: _EditCard(
                entry,
                index: i,
                total: wird.length,
                onMove: (to) => _move(i, to),
                onRemove: () => _remove(entry),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// A dhikr being edited: the start of its text, over the handle, the stepper of
/// its times and the removal.
class _EditCard extends ConsumerWidget {
  const _EditCard(
    this.entry, {
    required this.index,
    required this.total,
    required this.onMove,
    required this.onRemove,
  });

  final MyWirdEntry entry;
  final int index;
  final int total;
  final ValueChanged<int> onMove;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final colors = context.colors;
    final theme = Theme.of(context);
    final dhikr = entry.dhikr;
    final occasion = l10n.occasionOf(dhikr);
    final senior = settings.seniorMode;
    final stacked = senior || MediaQuery.textScalerOf(context).scale(16) > 21;
    // The list itself offers moving to screen readers.
    final handle = ReorderableDragStartListener(
      index: index,
      child: Tooltip(
        message: l10n.dragToReorder,
        triggerMode: TooltipTriggerMode.manual,
        child: SizedBox.square(
          dimension: AppSpacing.minTouchTarget,
          child: Icon(AppIcons.drag, color: colors.textSecondary),
        ),
      ),
    );
    final stepper = _Stepper(
      key: ValueKey('times-${dhikr.id}'),
      times: entry.times,
      onChanged: (times) =>
          ref.read(databaseProvider).setMyWirdTimes(dhikr.id, times),
    );
    // Buttons too, where dragging is hard.
    final arrows = [
      if (senior) ...[
        IconButton(
          onPressed: index > 0 ? () => onMove(index - 1) : null,
          tooltip: l10n.moveUp,
          icon: const Icon(AppIcons.moveUp),
        ),
        IconButton(
          onPressed: index + 1 < total ? () => onMove(index + 1) : null,
          tooltip: l10n.moveDown,
          icon: const Icon(AppIcons.moveDown),
        ),
      ],
    ];
    final remove = IconButton(
      onPressed: onRemove,
      tooltip: l10n.removeFromMyWird,
      color: colors.textSecondary,
      icon: const Icon(AppIcons.trash),
    );
    return AppCard(
      padding: EdgeInsetsDirectional.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(18, 14, 18, 10),
            child: DhikrPreview(dhikr, occasion: occasion),
          ),
          if (entry.times != dhikr.repeat)
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(18, 0, 18, 8),
              child: Text(
                l10n.originalTimes(l10n.timesOf(dhikr.repeat, settings)),
                style: theme.textTheme.bodySmall,
              ),
            ),
          const Divider(height: 1),
          Ink(
            decoration: BoxDecoration(
              color: theme.brightness == Brightness.dark
                  ? colors.elevated
                  : colors.backgroundAlt,
              borderRadius: const BorderRadius.vertical(
                bottom: Radius.circular(AppRadius.large - 1),
              ),
            ),
            child: Padding(
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: 6,
                vertical: 2,
              ),
              // Two lines where one is too tight: large text, or the buttons
              // that senior mode adds.
              child: stacked
                  ? Column(
                      children: [
                        stepper,
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [handle, ...arrows, remove],
                        ),
                      ],
                    )
                  : Row(
                      children: [
                        handle,
                        Expanded(child: Center(child: stepper)),
                        remove,
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Fewer and more, around the number of times. Holding a button goes on.
class _Stepper extends ConsumerStatefulWidget {
  const _Stepper({required this.times, required this.onChanged, super.key});

  final int times;
  final ValueChanged<int> onChanged;

  @override
  ConsumerState<_Stepper> createState() => _StepperState();
}

class _StepperState extends ConsumerState<_Stepper> {
  static const _repeatEvery = Duration(milliseconds: 100);

  Timer? _holding;
  late int _times = widget.times;

  @override
  void didUpdateWidget(_Stepper old) {
    super.didUpdateWidget(old);
    if (old.times != widget.times && _holding == null) _times = widget.times;
  }

  @override
  void dispose() {
    _holding?.cancel();
    super.dispose();
  }

  void _step(int by) {
    final next = (_times + by).clamp(1, maxMyWirdTimes);
    if (next == _times) return;
    setState(() => _times = next);
    widget.onChanged(next);
  }

  void _stop() {
    _holding?.cancel();
    _holding = null;
  }

  Widget _button(
    int by,
    IconData icon,
    String label, {
    required bool enabled,
  }) => GestureDetector(
    onLongPressStart: (_) {
      _stop();
      _holding = Timer.periodic(_repeatEvery, (_) => _step(by));
    },
    onLongPressEnd: (_) => _stop(),
    onLongPressCancel: _stop,
    excludeFromSemantics: true,
    child: IconButton(
      onPressed: enabled ? () => _step(by) : null,
      color: context.colors.gold,
      icon: Icon(icon, semanticLabel: label),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _button(-1, AppIcons.remove, l10n.fewerTimes, enabled: _times > 1),
        Flexible(
          child: ConstrainedBox(
            // Steady, so that the buttons do not move under the finger.
            constraints: const BoxConstraints(minWidth: 72),
            // Limited like the labels of the reading screens.
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.5,
              child: Semantics(
                liveRegion: true,
                child: Text(
                  l10n.timesOf(_times, settings),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.labelLarge
                      ?.copyWith(color: context.colors.gold),
                ),
              ),
            ),
          ),
        ),
        _button(
          1,
          AppIcons.add,
          l10n.moreTimes,
          enabled: _times < maxMyWirdTimes,
        ),
      ],
    );
  }
}
