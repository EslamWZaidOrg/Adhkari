import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/labels.dart';
import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/app_icon_badge.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/arabic_text.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/core/wird_code.dart';
import 'package:adhkari/features/dhikr/dhikr_screen.dart';
import 'package:adhkari/features/dhikr/dhikr_text.dart';
import 'package:adhkari/features/my_wird/incoming_wird.dart';
import 'package:adhkari/features/my_wird/my_wird_controller.dart';
import 'package:adhkari/features/my_wird/send_wird_sheet.dart';
import 'package:adhkari/features/my_wird/sender.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The preview of a wird that was sent. Nothing is stored before a tap.
class ReceivedWirdScreen extends ConsumerWidget {
  const ReceivedWirdScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final result = ref.watch(receivedWirdProvider);
    // One dhikr is opened itself, not as a list.
    if (result case SharedWird(entries: [final only])) {
      if (ref.watch(contentProvider).byId(only.id) case final dhikr?) {
        return DhikrScreen(
          dhikr,
          key: ObjectKey(result),
          received: (
            line: senderGreeting(
              AppLocalizations.of(context),
              name: result.name,
              count: 1,
              hadith: !dhikr.isCounted,
            ),
            times: only.times,
          ),
        );
      }
    }
    return Scaffold(
      appBar: AppBar(),
      body: switch (result) {
        null => const SizedBox.shrink(),
        // A new arrival starts the screen over.
        SharedWird() => _Preview(result, key: ObjectKey(result)),
        WirdCodeFailure(:final problem) => _Failed(problem),
      },
    );
  }
}

class _Failed extends StatelessWidget {
  const _Failed(this.problem);

  final WirdCodeProblem problem;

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
              const ExcludeSemantics(child: _Medallion(AppIcons.info)),
              const SizedBox(height: AppSpacing.unit * 3),
              Semantics(
                header: true,
                child: Text(
                  l10n.familyReceivedFailed,
                  textAlign: TextAlign.center,
                  style: theme.headlineSmall,
                ),
              ),
              const SizedBox(height: AppSpacing.unit),
              Text(
                wirdProblemText(l10n, problem),
                textAlign: TextAlign.center,
                style: theme.bodyLarge?.copyWith(
                  color: context.colors.textSecondary,
                ),
              ),
              const SizedBox(height: AppSpacing.unit * 3),
              FilledButton.icon(
                onPressed: () => showWirdCodeSheet(context),
                icon: const Icon(AppIcons.paste),
                label: Text(l10n.familyEnterCode, textAlign: TextAlign.center),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Medallion extends StatelessWidget {
  /// The book of the app, or [icon] when something went wrong.
  const _Medallion([this.icon]);

  final IconData? icon;

  @override
  Widget build(BuildContext context) => Medallion(
    size: 112,
    child: icon == null
        ? const AppMark(size: 68)
        : Icon(icon, size: AppIconSize.feature, color: context.colors.gold),
  );
}

typedef _Entry = ({Dhikr dhikr, int times});

class _Preview extends ConsumerStatefulWidget {
  const _Preview(this.wird, {super.key});

  final SharedWird wird;

  @override
  ConsumerState<_Preview> createState() => _PreviewState();
}

class _PreviewState extends ConsumerState<_Preview> {
  /// The wird as it was before the save, for the undo. Null until saved.
  List<MyWirdItem>? _before;
  bool _busy = false;

  /// The buttons, when they are part of the list.
  final _inlineButtons = GlobalKey();

  /// What takes the place of the tapped button must not be left off screen.
  void _keepInView() => WidgetsBinding.instance.addPostFrameCallback((_) {
    final context = _inlineButtons.currentContext;
    if (context == null || !context.mounted) return;
    Scrollable.ensureVisible(context, alignment: 0.5);
  });

  Future<void> _save(Future<void> Function(AppDatabase db) write) async {
    if (_busy) return;
    _busy = true;
    final db = ref.read(databaseProvider);
    final before = await db.myWird();
    await write(db);
    _busy = false;
    if (!mounted) return;
    setState(() => _before = before);
    _keepInView();
  }

  Future<void> _replace(List<(String, int)> adhkar) async {
    final l10n = AppLocalizations.of(context);
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: Text(l10n.familyReplaceTitle),
        content: Text(l10n.familyReplaceBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.familyReplaceConfirm),
          ),
        ],
      ),
    );
    if (sure != true || !mounted) return;
    await _save((db) => db.replaceMyWird(adhkar));
  }

  Future<void> _undo() async {
    final before = _before;
    if (before == null) return;
    await ref.read(databaseProvider).restoreMyWird(before);
    if (!mounted) return;
    setState(() => _before = null);
    _keepInView();
  }

  void _start() {
    // Back from the reading leads to the wird that was saved.
    final router = GoRouter.of(context);
    router.pushReplacement(AppRoutes.myWird).ignore();
    router.push(AppRoutes.myWirdReading()).ignore();
  }

  /// The buttons under the wird: saving it, or what follows the saving.
  List<Widget> _actions(List<_Entry> known) {
    final l10n = AppLocalizations.of(context);
    final number = ref.watch(settingsProvider).number;
    final items = ref.watch(myWirdItemsProvider).value;
    final mine = ref.watch(myWirdProvider);
    if (known.isEmpty || items == null || mine == null) return const [];
    const gap = SizedBox(height: AppSpacing.unit);
    Widget label(String text) => Text(text, textAlign: TextAlign.center);
    if (_before != null) {
      return [
        Semantics(
          liveRegion: true,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(AppIcons.checkCircle, color: context.colors.gold),
              const SizedBox(width: AppSpacing.unit),
              Flexible(child: label(l10n.familySaved)),
            ],
          ),
        ),
        gap,
        FilledButton(onPressed: _start, child: label(l10n.start)),
        gap,
        TextButton.icon(
          onPressed: _undo,
          icon: const Icon(AppIcons.undo),
          label: label(l10n.undo),
        ),
      ];
    }
    final adhkar = [for (final e in known) (e.dhikr.id, e.times)];
    if (mine.isEmpty) {
      return [
        FilledButton(
          // Adding keeps what a newer content may bring back.
          onPressed: () => _save((db) => db.addToMyWird(adhkar)),
          child: label(l10n.familySave),
        ),
      ];
    }
    final ids = {for (final i in items) i.dhikrId};
    final fresh = known.where((e) => !ids.contains(e.dhikr.id)).length;
    return [
      Text(
        l10n.familyHaveWird(l10n.myWirdSize(mine.length, number(mine.length))),
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.bodySmall,
      ),
      gap,
      FilledButton(
        onPressed: fresh == 0
            ? null
            : () => _save((db) => db.addToMyWird(adhkar)),
        child: label(
          fresh == 0 ? l10n.familyAllMine : l10n.familyAdd(number(fresh)),
        ),
      ),
      gap,
      OutlinedButton(
        onPressed: () => _replace(adhkar),
        child: label(l10n.familyReplace),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final settings = ref.watch(settingsProvider);
    final number = settings.number;
    final content = ref.watch(contentProvider);
    final name = widget.wird.name;
    final known = <_Entry>[
      for (final e in widget.wird.entries)
        if (content.byId(e.id) case final dhikr? when dhikr.isCounted)
          (dhikr: dhikr, times: e.times),
    ];
    final missing = widget.wird.entries.length - known.length;
    final actions = _actions(known);
    // A bar of buttons would leave no room to read on a small or large-text
    // screen: there they sit above the adhkar.
    final inline =
        MediaQuery.textScalerOf(context).scale(16) > 21 ||
        MediaQuery.sizeOf(context).height < 640;
    final buttons = Column(
      key: inline ? _inlineButtons : null,
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: actions,
    );
    final header = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // The room goes to the words and the buttons on a tight screen.
        if (!inline) ...const [
          Center(child: ExcludeSemantics(child: _Medallion())),
          SizedBox(height: AppSpacing.unit * 2),
        ],
        Semantics(
          header: true,
          child: Text(
            senderGreeting(l10n, name: name, count: widget.wird.entries.length),
            textAlign: TextAlign.center,
            style: theme.headlineSmall,
          ),
        ),
        const SizedBox(height: AppSpacing.unit),
        if (known.isNotEmpty)
          Text(
            l10n.myWirdSize(known.length, number(known.length)),
            textAlign: TextAlign.center,
            style: theme.bodySmall,
          ),
        if (missing > 0 && known.isNotEmpty)
          Text(
            l10n.familyMissing(missing, number(missing)),
            textAlign: TextAlign.center,
            style: theme.bodySmall,
          ),
        if (known.isEmpty)
          Text(
            l10n.familyNoneKnown,
            textAlign: TextAlign.center,
            style: theme.bodyLarge,
          ),
        if (inline && actions.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.unit * 2),
          buttons,
        ],
      ],
    );
    return SafeArea(
      top: false,
      child: Column(
        children: [
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsetsDirectional.fromSTEB(
                AppSpacing.screenMargin,
                0,
                AppSpacing.screenMargin,
                AppSpacing.screenMargin,
              ),
              itemCount: known.length + 1,
              itemBuilder: (context, i) => Padding(
                padding: const EdgeInsetsDirectional.only(bottom: 12),
                child: i == 0 ? header : _Card(known[i - 1]),
              ),
            ),
          ),
          if (!inline && actions.isNotEmpty)
            DecoratedBox(
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: context.colors.border)),
              ),
              child: Padding(
                padding: const EdgeInsetsDirectional.symmetric(
                  horizontal: AppSpacing.screenMargin,
                  vertical: AppSpacing.unit,
                ),
                child: buttons,
              ),
            ),
        ],
      ),
    );
  }
}

/// A dhikr as the app shows it, over the sender's number of times.
class _Card extends ConsumerWidget {
  const _Card(this.entry);

  final _Entry entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final colors = context.colors;
    final theme = Theme.of(context).textTheme;
    final dhikr = entry.dhikr;
    final occasion = l10n.occasionOf(dhikr);
    return AppCard(
      padding: const EdgeInsetsDirectional.fromSTEB(18, 14, 18, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (occasion != null) ...[
            Text(
              occasion,
              textDirection: isArabic(occasion)
                  ? TextDirection.rtl
                  : TextDirection.ltr,
              style: theme.labelMedium?.copyWith(color: colors.gold),
            ),
            const SizedBox(height: 4),
          ],
          DhikrText(
            dhikr,
            fontSize: settings.readingFontSize * 0.85,
            align: TextAlign.start,
          ),
          if (namesVerses(dhikr)) ...[
            const SizedBox(height: AppSpacing.unit),
            DhikrNote(
              [
                for (final r in dhikr.quranRefs)
                  l10n.verseReference(r, settings.number),
              ].join('\n'),
              align: TextAlign.start,
            ),
          ],
          const SizedBox(height: AppSpacing.unit),
          const Divider(height: 1),
          const SizedBox(height: AppSpacing.unit),
          Text(
            l10n.timesOf(entry.times, settings),
            style: theme.labelLarge?.copyWith(color: colors.gold),
          ),
        ],
      ),
    );
  }
}
