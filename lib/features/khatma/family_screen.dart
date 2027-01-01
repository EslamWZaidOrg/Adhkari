/// The family khatmas of the organizer: dividing the juz, sending each part and
/// seeing who has finished. All of it stays on the phone.
library;

import 'dart:async';
import 'dart:math';

import 'package:adhkari/features/remote/remote_state.dart';
import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/app_link.dart';
import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/family_khatma.dart';
import 'package:adhkari/core/khatma.dart';
import 'package:adhkari/core/khatma_code.dart';
import 'package:adhkari/core/platform.dart';
import 'package:adhkari/core/quran_providers.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/khatma/khatma_labels.dart';
import 'package:adhkari/features/khatma/khatma_providers.dart';
import 'package:adhkari/features/my_wird/sender.dart';
import 'package:adhkari/features/settings/choice_bar.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

enum _Until { week, month, ramadan }

EdgeInsetsDirectional _margins(BuildContext context) =>
    EdgeInsetsDirectional.fromSTEB(
      AppSpacing.screenMargin,
      8,
      AppSpacing.screenMargin,
      16 + MediaQuery.paddingOf(context).bottom,
    );

/// The name of the sender, kept for every message of the app.
class _SenderName extends ConsumerStatefulWidget {
  const _SenderName();

  @override
  ConsumerState<_SenderName> createState() => _SenderNameState();
}

class _SenderNameState extends ConsumerState<_SenderName> {
  late final _name = TextEditingController(
    text: ref.read(settingsProvider).share.senderName,
  );

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return TextField(
      controller: _name,
      inputFormatters: [senderNameFormatter],
      onChanged: (name) =>
          unawaited(ref.read(settingsProvider.notifier).rememberSender(name)),
      textInputAction: TextInputAction.done,
      decoration: InputDecoration(
        labelText: l10n.familyNameLabel,
        hintText: l10n.familyNameHint,
      ),
    );
  }
}

class FamilyKhatmaScreen extends ConsumerStatefulWidget {
  const FamilyKhatmaScreen({super.key});

  @override
  ConsumerState<FamilyKhatmaScreen> createState() => _FamilyKhatmaScreenState();
}

class _FamilyKhatmaScreenState extends ConsumerState<FamilyKhatmaScreen> {
  final _title = TextEditingController();
  final _names = TextEditingController();
  int _people = 5;
  _Until _until = _Until.month;
  bool _busy = false;

  @override
  void dispose() {
    _title.dispose();
    _names.dispose();
    super.dispose();
  }

  List<String> get _typed => [
    for (final line in _names.text.split('\n'))
      if (line.trim().isNotEmpty) line.trim(),
  ].take(juzCount).toList();

  Future<void> _divide() async {
    if (_busy) return;
    _busy = true;
    final db = ref.read(databaseProvider);
    final router = GoRouter.of(context);
    final today = ref.read(khatmaDayProvider);
    final ramadan = ramadanPlan(today, shift: ref.read(hijriShiftProvider));
    final typed = _typed;
    final khatma = FamilyKhatma(
      id: newKhatmaId(),
      title: _title.text.trim(),
      endDay: switch (_until) {
        _Until.week => addDays(today, 6),
        _Until.ramadan when ramadan != null => ramadan.end,
        _ => addDays(today, 29),
      },
      members: divideJuz(typed.isEmpty ? List.filled(_people, '') : typed),
    );
    await changeFamilyKhatmas(db, (all) => [khatma, ...all]);
    _busy = false;
    if (!mounted) return;
    _title.clear();
    _names.clear();
    setState(() {});
    await router.push<void>(AppRoutes.khatmaFamilyOf(khatma.id));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final settings = ref.watch(settingsProvider);
    final number = settings.number;
    final all = ref.watch(familyKhatmasProvider).value ?? const [];
    final ramadan = ramadanPlan(
      ref.watch(khatmaDayProvider),
      shift: ref.watch(hijriShiftProvider),
    );
    final typed = _typed.length;
    const gap = SizedBox(height: 16);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.khatmaFamily)),
      body: ListView(
        padding: _margins(context),
        children: [
          Text(l10n.khatmaFamilyNote, style: theme.bodyMedium),
          gap,
          if (all.isNotEmpty) ...[
            ListGroup(
              children: [
                for (final khatma in all)
                  NavRow(
                    title: khatma.title.isEmpty
                        ? l10n.khatmaFamily
                        : khatma.title,
                    subtitle: l10n.khatmaDoneCount(
                      number(khatma.doneCount),
                      number(khatma.members.length),
                    ),
                    onTap: () =>
                        context.push(AppRoutes.khatmaFamilyOf(khatma.id)),
                  ),
              ],
            ),
            gap,
          ],
          TextField(
            controller: _title,
            inputFormatters: [senderNameFormatter],
            decoration: InputDecoration(labelText: l10n.khatmaFamilyName),
          ),
          gap,
          Semantics(
            header: true,
            child: Text(l10n.khatmaFamilyPeople, style: theme.titleSmall),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton.outlined(
                tooltip: l10n.khatmaFewer,
                onPressed: typed == 0 && _people > 2
                    ? () => setState(() => _people--)
                    : null,
                icon: const Icon(AppIcons.remove),
              ),
              Padding(
                padding: const EdgeInsetsDirectional.symmetric(horizontal: 24),
                child: Text(
                  number(typed == 0 ? _people : typed),
                  style: theme.headlineSmall,
                ),
              ),
              IconButton.outlined(
                tooltip: l10n.khatmaMore,
                onPressed: typed == 0 && _people < juzCount
                    ? () => setState(() => _people++)
                    : null,
                icon: const Icon(AppIcons.add),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _names,
            minLines: 2,
            maxLines: 6,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: l10n.khatmaFamilyNames,
              alignLabelWithHint: true,
            ),
          ),
          gap,
          Semantics(
            header: true,
            child: Text(l10n.khatmaFamilyEnd, style: theme.titleSmall),
          ),
          const SizedBox(height: 8),
          ChoiceBar<_Until>(
            choices: [
              (value: _Until.week, label: l10n.khatmaFamilyWeek, icon: null),
              (value: _Until.month, label: l10n.khatmaFamilyMonth, icon: null),
              if (ramadan != null)
                (
                  value: _Until.ramadan,
                  label: l10n.khatmaInRamadan,
                  icon: null,
                ),
            ],
            selected: _until,
            onSelected: (until) => setState(() => _until = until),
          ),
          gap,
          const _SenderName(),
          gap,
          FilledButton(
            onPressed: _divide,
            child: Text(l10n.khatmaFamilyDivide, textAlign: TextAlign.center),
          ),
        ],
      ),
    );
  }
}

/// One family khatma: each part with its reader, and the 30 juz at a glance.
class FamilyDetailScreen extends ConsumerStatefulWidget {
  const FamilyDetailScreen(this.id, {super.key});

  final String id;

  @override
  ConsumerState<FamilyDetailScreen> createState() => _FamilyDetailState();
}

class _FamilyDetailState extends ConsumerState<FamilyDetailScreen> {
  String? _message;

  Future<void> _change(FamilyKhatma Function(FamilyKhatma) edit) =>
      changeFamilyKhatmas(
        ref.read(databaseProvider),
        (all) => [for (final k in all) k.id == widget.id ? edit(k) : k],
      );

  Future<void> _send(FamilyKhatma khatma, int index) async {
    final l10n = AppLocalizations.of(context);
    final settings = ref.read(settingsProvider);
    final text = composeKhatmaMessage(
      l10n,
      settings,
      khatma.invite(index, from: settings.share.senderName),
      page: ref.read(wirdPageProvider),
    );
    final sent = await sendToChat(ref.read(platformProvider), text);
    if (mounted) setState(() => _message = sent ? null : l10n.shareFailed);
  }

  /// The organizer reads a part like anyone who was sent one.
  Future<void> _take(FamilyKhatma khatma, int index) async {
    final quran = ref.read(quranProvider).value;
    if (quran == null) return;
    final db = ref.read(databaseProvider);
    final router = GoRouter.of(context);
    final member = khatma.members[index];
    final have = (await db.allKhatmas()).any(
      (k) => k.shareId == khatma.id && k.part == index + 1,
    );
    if (!have) {
      await db.addKhatma(
        familyPlan(
          quran,
          today: ref.read(khatmaDayProvider),
          id: khatma.id,
          title: khatma.title,
          part: index + 1,
          parts: khatma.members.length,
          fromJuz: member.fromJuz,
          toJuz: member.toJuz,
          endDay: khatma.endDay,
        ),
      );
    }
    await router.push<void>(AppRoutes.khatma);
  }

  Future<void> _delete() async {
    final l10n = AppLocalizations.of(context);
    final db = ref.read(databaseProvider);
    final router = GoRouter.of(context);
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: Text(l10n.khatmaFamilyDelete),
        content: Text(l10n.khatmaFamilyDeleteBody),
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
    if (sure != true) return;
    await changeFamilyKhatmas(
      db,
      (all) => [
        for (final k in all)
          if (k.id != widget.id) k,
      ],
    );
    router.pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final settings = ref.watch(settingsProvider);
    final number = settings.number;
    ref.watch(quranProvider);
    final khatma = ref
        .watch(familyKhatmasProvider)
        .value
        ?.where((k) => k.id == widget.id)
        .firstOrNull;
    if (khatma == null) return Scaffold(appBar: AppBar());
    String nameOf(int index) => khatma.members[index].name.isEmpty
        ? l10n.khatmaPerson(number(index + 1))
        : khatma.members[index].name;
    const gap = SizedBox(height: 16);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.khatmaFamily)),
      body: ListView(
        padding: _margins(context),
        children: [
          if (khatma.title.isNotEmpty)
            Text(
              khatma.title,
              textAlign: TextAlign.center,
              style: theme.headlineSmall,
            ),
          Text(
            [
              l10n.khatmaDoneCount(
                number(khatma.doneCount),
                number(khatma.members.length),
              ),
              if (khatma.endDay case final end?)
                l10n.khatmaUntil(l10n.dayName(settings, end)),
            ].join(' · '),
            textAlign: TextAlign.center,
            style: theme.bodyMedium,
          ),
          gap,
          const _SenderName(),
          if (_message case final message?)
            Semantics(
              liveRegion: true,
              child: Text(message, textAlign: TextAlign.center),
            ),
          gap,
          for (final (i, member) in khatma.members.indexed) ...[
            ListGroup(
              children: [
                CheckboxListTile(
                  value: member.done,
                  onChanged: (done) =>
                      _change((k) => k.withDone(i, done ?? false)),
                  title: Text(nameOf(i)),
                  subtitle: Text(
                    [
                      l10n.juzRange(settings, member.fromJuz, member.toJuz),
                      if (member.done) l10n.khatmaPartDone,
                    ].join(' · '),
                  ),
                ),
                Padding(
                  padding: const EdgeInsetsDirectional.symmetric(horizontal: 8),
                  child: Wrap(
                    alignment: WrapAlignment.end,
                    children: [
                      TextButton(
                        onPressed: () => _take(khatma, i),
                        child: Text(l10n.khatmaTakePart),
                      ),
                      TextButton.icon(
                        onPressed: () => _send(khatma, i),
                        icon: const Icon(
                          AppIcons.send,
                          size: AppIconSize.inline,
                        ),
                        label: Text(l10n.khatmaSendPart),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
          ],
          gap,
          Semantics(
            header: true,
            child: Text(l10n.khatmaGrid, style: theme.titleSmall),
          ),
          const SizedBox(height: 8),
          _Grid(khatma: khatma, nameOf: nameOf),
          gap,
          TextButton.icon(
            onPressed: _delete,
            icon: const Icon(AppIcons.trash),
            label: Text(l10n.khatmaFamilyDelete, textAlign: TextAlign.center),
          ),
        ],
      ),
    );
  }
}

/// The 30 juz, each with its reader. A finished one has a check, so that no
/// meaning hangs on the color alone.
class _Grid extends ConsumerWidget {
  const _Grid({required this.khatma, required this.nameOf});

  final FamilyKhatma khatma;
  final String Function(int index) nameOf;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final number = ref.watch(settingsProvider).number;
    final colors = context.colors;
    final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
    return LayoutBuilder(
      builder: (context, constraints) {
        final across = max(2, constraints.maxWidth ~/ (64 * scale));
        final width = (constraints.maxWidth - (across - 1) * 6) / across;
        return Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (var juz = 1; juz <= juzCount; juz++)
              if (khatma.memberOf(juz) case final index when index >= 0)
                Semantics(
                  label: khatma.members[index].done
                      ? l10n.khatmaCellDone(number(juz), nameOf(index))
                      : l10n.khatmaCell(number(juz), nameOf(index)),
                  excludeSemantics: true,
                  child: Container(
                    width: width,
                    padding: const EdgeInsetsDirectional.all(4),
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: khatma.members[index].done
                            ? colors.gold
                            : colors.border,
                        width: khatma.members[index].done ? 2 : 1,
                      ),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(number(juz), style: theme.titleSmall),
                            if (khatma.members[index].done)
                              Icon(
                                AppIcons.check,
                                size: 14,
                                color: colors.gold,
                              ),
                          ],
                        ),
                        Text(
                          nameOf(index),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ),
          ],
        );
      },
    );
  }
}
