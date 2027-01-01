/// The family khatmas of the organizer: dividing the juz, sending each part and
/// seeing who has finished. All of it stays on the phone.
library;

import 'dart:async';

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
  final _field = TextEditingController();
  final _names = <String>[];
  _Until _until = _Until.month;
  bool _busy = false;

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  /// The names in the list, and the one still being typed.
  List<String> get _readers => [
    ..._names,
    if (_field.text.trim().isNotEmpty) _field.text.trim(),
  ].take(juzCount).toList();

  void _add() {
    if (_field.text.trim().isEmpty || _names.length >= juzCount) return;
    setState(() {
      _names.add(_field.text.trim());
      _field.clear();
    });
  }

  void _remove(int index) => setState(
    () => index < _names.length ? _names.removeAt(index) : _field.clear(),
  );

  Future<void> _start() async {
    if (_busy) return;
    _busy = true;
    final db = ref.read(databaseProvider);
    final router = GoRouter.of(context);
    final today = ref.read(khatmaDayProvider);
    final ramadan = ramadanPlan(today, shift: ref.read(hijriShiftProvider));
    final khatma = FamilyKhatma(
      id: newKhatmaId(),
      endDay: switch (_until) {
        _Until.week => addDays(today, 6),
        _Until.ramadan when ramadan != null => ramadan.end,
        _ => addDays(today, 29),
      },
      members: divideJuz(_readers),
    );
    await changeFamilyKhatmas(db, (all) => [khatma, ...all]);
    _busy = false;
    if (!mounted) return;
    setState(() {
      _names.clear();
      _field.clear();
    });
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
    final readers = _readers;
    final division = readers.isEmpty
        ? const <FamilyMember>[]
        : divideJuz(readers);
    const gap = SizedBox(height: 16);

    Widget heading(String words) =>
        Semantics(header: true, child: Text(words, style: theme.titleSmall));

    return Scaffold(
      appBar: AppBar(title: Text(l10n.khatmaFamily)),
      body: ListView(
        padding: _margins(context),
        children: [
          Text(l10n.khatmaFamilyNote, style: theme.bodyLarge),
          gap,
          for (final (i, (icon, words)) in [
            (AppIcons.edit, l10n.qhFamilyStep1),
            (AppIcons.send, l10n.qhFamilyStep2),
            (AppIcons.checkCircle, l10n.qhFamilyStep3),
          ].indexed)
            Padding(
              padding: const EdgeInsetsDirectional.only(bottom: 8),
              child: Row(
                children: [
                  IconTile(icon, size: 40),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      '${number(i + 1)}. $words',
                      style: theme.bodyMedium,
                    ),
                  ),
                ],
              ),
            ),
          if (all.isNotEmpty) ...[
            gap,
            heading(l10n.qhFamilyMine),
            const SizedBox(height: 8),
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
          ],
          gap,
          heading(l10n.qhFamilyWho),
          const SizedBox(height: 8),
          TextField(
            controller: _field,
            inputFormatters: [senderNameFormatter],
            textInputAction: TextInputAction.next,
            onChanged: (_) => setState(() {}),
            onEditingComplete: _add,
            decoration: InputDecoration(
              hintText: l10n.qhFamilyName,
              suffixIcon: IconButton(
                tooltip: l10n.qhFamilyAdd,
                icon: const Icon(AppIcons.add),
                onPressed: _add,
              ),
            ),
          ),
          const SizedBox(height: 8),
          // The division, as it will be sent.
          if (division.isNotEmpty)
            ListGroup(
              children: [
                for (final (i, member) in division.indexed)
                  NavRow(
                    title: member.name,
                    subtitle: l10n.juzRange(
                      settings,
                      member.fromJuz,
                      member.toJuz,
                    ),
                    trailing: IconButton(
                      tooltip: l10n.qhFamilyRemove(member.name),
                      icon: const Icon(AppIcons.close),
                      onPressed: () => _remove(i),
                    ),
                  ),
              ],
            ),
          if (readers.length < 2)
            Padding(
              padding: const EdgeInsetsDirectional.only(top: 4),
              child: Text(l10n.qhFamilyTwo, style: theme.bodySmall),
            ),
          gap,
          heading(l10n.khatmaFamilyEnd),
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
            onPressed: readers.length < 2 ? null : _start,
            child: Text(l10n.qhFamilyStart, textAlign: TextAlign.center),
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
          if (khatma.doneCount == 0) ...[
            gap,
            Text(
              l10n.qhFamilySendEach,
              textAlign: TextAlign.center,
              style: theme.titleSmall,
            ),
          ],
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
