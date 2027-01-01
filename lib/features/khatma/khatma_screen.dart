import 'dart:async';

import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/khatma.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/khatma/khatma_card.dart';
import 'package:adhkari/features/khatma/khatma_providers.dart';
import 'package:adhkari/features/khatma/khatma_reminder.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The plans of the user, what can be done with each, and the ways to begin.
class KhatmaScreen extends ConsumerWidget {
  const KhatmaScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final loaded = ref.watch(khatmasProvider);
    final all = loaded.value ?? const <Khatma>[];
    const gap = SizedBox(height: 16);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.khatmaTitle)),
      body: loaded.isLoading
          ? const SizedBox.shrink()
          : ListView(
              padding: EdgeInsetsDirectional.fromSTEB(
                AppSpacing.screenMargin,
                8,
                AppSpacing.screenMargin,
                16 + MediaQuery.paddingOf(context).bottom,
              ),
              children: [
                for (final khatma in all) ...[
                  KhatmaCard(khatma, key: ValueKey(khatma.id)),
                  const SizedBox(height: 8),
                  _Actions(khatma, key: ValueKey(('actions', khatma.id))),
                  gap,
                ],
                if (all.any((k) => !k.finished)) ...[
                  const KhatmaReminderGroup(),
                  gap,
                ],
                ListGroup(
                  children: [
                    NavRow(
                      icon: AppIcons.add,
                      title: l10n.khatmaNewTitle,
                      subtitle: l10n.khatmaStartCardNote,
                      onTap: () => context.push(AppRoutes.khatmaNew),
                    ),
                    NavRow(
                      icon: AppIcons.send,
                      title: l10n.khatmaFamily,
                      subtitle: l10n.khatmaFamilyNote,
                      onTap: () => context.push(AppRoutes.khatmaFamily),
                    ),
                  ],
                ),
              ],
            ),
    );
  }
}

/// What the card does not do: marking by hand for a paper mushaf, pausing,
/// changing and deleting.
class _Actions extends ConsumerWidget {
  const _Actions(this.khatma, {super.key});

  final Khatma khatma;

  Future<void> _mark(BuildContext context, WidgetRef ref, int index) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    final db = ref.read(databaseProvider);
    final marked = markedUpTo(khatma, index, ref.read(khatmaDayProvider));
    await db.updateKhatma(marked);
    if (marked.finished) {
      unawaited(router.push<void>(AppRoutes.khatmaDone(marked.id)));
      return;
    }
    messenger.showSnackBar(
      SnackBar(
        content: Text(l10n.khatmaMarked),
        persist: false,
        action: SnackBarAction(
          label: l10n.undo,
          onPressed: () => unawaited(db.updateKhatma(khatma)),
        ),
      ),
    );
  }

  Future<void> _upTo(BuildContext context, WidgetRef ref) async {
    final text = ref.read(khatmaTextProvider);
    if (text == null) return;
    final page = await showDialog<int>(
      context: context,
      builder: (_) => _PageDialog(
        first: text.pageOf(khatma.fromIndex),
        last: text.pageOf(khatma.toIndex),
      ),
    );
    if (page != null && context.mounted) {
      await _mark(context, ref, text.lastOfPage(page));
    }
  }

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final db = ref.read(databaseProvider);
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: Text(l10n.khatmaDeleteTitle),
        content: Text(l10n.khatmaDeleteBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.khatmaDelete),
          ),
        ],
      ),
    );
    if (sure == true) await db.removeKhatma(khatma.id);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final day = ref.watch(khatmaDayProvider);
    final part = watchTodayPart(ref, khatma);
    final db = ref.read(databaseProvider);
    final open = !khatma.finished;
    final passed = khatma.endDay != null && day.compareTo(khatma.endDay!) > 0;

    Widget button(IconData icon, String label, VoidCallback onPressed) =>
        TextButton.icon(
          onPressed: onPressed,
          icon: Icon(icon, size: AppIconSize.inline),
          label: Text(label),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (open && passed && !khatma.paused)
          Text(
            l10n.khatmaPastEnd,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        if (open && part != null && !part.done && !part.upcoming)
          OutlinedButton.icon(
            onPressed: () => _mark(context, ref, part.to),
            icon: const Icon(AppIcons.check, size: AppIconSize.inline),
            label: Text(l10n.khatmaMarkDone, textAlign: TextAlign.center),
          ),
        Wrap(
          alignment: WrapAlignment.center,
          children: [
            if (open) ...[
              button(
                AppIcons.edit,
                l10n.khatmaReadUpTo,
                () => _upTo(context, ref),
              ),
              if (!khatma.paused)
                button(
                  AppIcons.stop,
                  l10n.khatmaPause,
                  () => unawaited(db.updateKhatma(pausedKhatma(khatma, day))),
                ),
              button(
                AppIcons.tune,
                l10n.khatmaEdit,
                () => context.push(AppRoutes.khatmaEdit(khatma.id)),
              ),
            ],
            button(
              AppIcons.trash,
              l10n.khatmaDelete,
              () => _delete(context, ref),
            ),
          ],
        ),
      ],
    );
  }
}

class _PageDialog extends StatefulWidget {
  const _PageDialog({required this.first, required this.last});

  final int first;
  final int last;

  @override
  State<_PageDialog> createState() => _PageDialogState();
}

class _PageDialogState extends State<_PageDialog> {
  int? _page;

  void _done() {
    if (_page != null) Navigator.pop(context, _page);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Consumer(
      builder: (context, ref, _) {
        final number = ref.watch(settingsProvider).number;
        return AlertDialog(
          scrollable: true,
          title: Text(l10n.khatmaUpToTitle),
          content: TextField(
            autofocus: true,
            keyboardType: TextInputType.number,
            textDirection: TextDirection.ltr,
            inputFormatters: [LengthLimitingTextInputFormatter(3)],
            decoration: InputDecoration(
              helperText: l10n.khatmaUpToHint(
                number(widget.first),
                number(widget.last),
              ),
              helperMaxLines: 3,
            ),
            onChanged: (value) => setState(() {
              final page = _parsePage(value);
              _page =
                  page != null && page >= widget.first && page <= widget.last
                  ? page
                  : null;
            }),
            onSubmitted: (_) => _done(),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(l10n.cancel),
            ),
            TextButton(
              onPressed: _page == null ? null : _done,
              child: Text(l10n.khatmaSave),
            ),
          ],
        );
      },
    );
  }
}

/// A number typed with either kind of digits.
int? _parsePage(String value) => int.tryParse(
  value.trim().replaceAllMapped(
    RegExp('[\u0660-\u0669\u06F0-\u06F9]'),
    (m) => '${m[0]!.codeUnitAt(0) % 16}',
  ),
);
