import 'package:adhkari/app/labels.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/core/arabic_text.dart';
import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/settings.dart';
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
    final theme = Theme.of(context);
    final settings = ref.watch(settingsProvider);
    final tasbih = ref.watch(tasbihProvider).value ?? const TasbihState();
    final controller = ref.read(tasbihProvider.notifier);
    final target = tasbih.target;
    final count = settings.number(tasbih.count);

    void onCount() {
      if (settings.haptics) {
        (tasbih.count + 1 == target
                ? HapticFeedback.heavyImpact()
                : HapticFeedback.lightImpact())
            .ignore();
      }
      controller.count();
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.tabTasbih),
        actionsPadding: const EdgeInsetsDirectional.only(end: AppSpacing.unit),
        actions: [
          IconButton(
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              useSafeArea: true,
              showDragHandle: true,
              builder: (_) => const _LogSheet(),
            ),
            tooltip: l10n.tasbihLog,
            icon: const Icon(Icons.history),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: AppSpacing.screenMargin,
          vertical: AppSpacing.unit,
        ),
        child: Column(
          children: [
            TextButton(
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) => _TargetDialog(target),
              ),
              child: Text(
                target == null
                    ? l10n.setTarget
                    : l10n.tasbihTarget(settings.number(target)),
              ),
            ),
            const SizedBox(height: AppSpacing.unit),
            Expanded(
              child: Semantics(
                button: true,
                liveRegion: true,
                excludeSemantics: true,
                label: l10n.counterLabel,
                value: target == null
                    ? count
                    : l10n.progressOf(count, settings.number(target)),
                onTap: onCount,
                child: Material(
                  color: theme.colorScheme.primary,
                  borderRadius: BorderRadius.circular(AppSpacing.unit * 3),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    key: const ValueKey('tasbih-counter'),
                    enableFeedback: false,
                    onTap: onCount,
                    child: SizedBox.expand(
                      child: Padding(
                        padding: const EdgeInsetsDirectional.all(
                          AppSpacing.unit * 3,
                        ),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Column(
                            children: [
                              Text(
                                count,
                                style: theme.textTheme.displayLarge?.copyWith(
                                  color: theme.colorScheme.onPrimary,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 88,
                                  height: 1.2,
                                ),
                              ),
                              if (tasbih.reached)
                                Text(
                                  l10n.targetReached,
                                  style: theme.textTheme.titleLarge?.copyWith(
                                    color: theme.colorScheme.onPrimary,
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
            ),
            const SizedBox(height: AppSpacing.unit),
            Wrap(
              alignment: WrapAlignment.center,
              children: [
                TextButton.icon(
                  onPressed: tasbih.count > 0 ? controller.undo : null,
                  icon: const Icon(Icons.undo),
                  label: Text(l10n.undo),
                ),
                TextButton.icon(
                  onPressed: tasbih.count > 0 ? controller.finish : null,
                  icon: const Icon(Icons.restart_alt),
                  label: Text(l10n.tasbihReset),
                ),
              ],
            ),
          ],
        ),
      ),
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
    final log = ref.watch(tasbihLogProvider).value ?? const [];
    if (log.isEmpty) return EmptyNote(l10n.tasbihLogEmpty);
    return ListView(
      shrinkWrap: true,
      children: [
        for (final entry in log)
          ListTile(
            title: Text(
              l10n.tasbihEntry(
                settings.number(entry.count),
                l10n.date(entry.finishedAt, settings),
              ),
            ),
            subtitle: entry.target == null
                ? null
                : Text(l10n.tasbihTarget(settings.number(entry.target!))),
          ),
        Padding(
          padding: const EdgeInsetsDirectional.all(AppSpacing.screenMargin),
          child: TextButton(
            onPressed: () => _clear(context, ref),
            child: Text(l10n.clearLog),
          ),
        ),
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
