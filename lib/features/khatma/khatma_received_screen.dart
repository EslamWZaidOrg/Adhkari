/// What a link of a family khatma opens: the part that was sent, or the word
/// that a part was read.
library;

import 'dart:async';

import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/family_khatma.dart';
import 'package:adhkari/core/khatma_code.dart';
import 'package:adhkari/core/quran_providers.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/core/wird_code.dart';
import 'package:adhkari/features/khatma/khatma_labels.dart';
import 'package:adhkari/features/khatma/khatma_providers.dart';
import 'package:adhkari/features/my_wird/send_wird_sheet.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The link that arrived last. Never stored.
final receivedKhatmaProvider =
    NotifierProvider<ReceivedKhatma, KhatmaCodeResult?>(ReceivedKhatma.new);

class ReceivedKhatma extends Notifier<KhatmaCodeResult?> {
  @override
  KhatmaCodeResult? build() => null;

  void show(KhatmaCodeResult result) => state = result;
}

class KhatmaReceivedScreen extends ConsumerWidget {
  const KhatmaReceivedScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        top: false,
        child: switch (ref.watch(receivedKhatmaProvider)) {
          null => const SizedBox.shrink(),
          final KhatmaPartCode code when code.kind == KhatmaCodeKind.invite =>
            _Invite(code, key: ObjectKey(code)),
          final KhatmaPartCode code => _Done(code, key: ObjectKey(code)),
          KhatmaCodeFailure(:final problem) => _Page(
            icon: AppIcons.info,
            title: l10n.khatmaLinkFailed,
            lines: [
              problem == WirdCodeProblem.newerVersion
                  ? l10n.khatmaNewer
                  : wirdProblemText(l10n, problem),
            ],
          ),
        },
      ),
    );
  }
}

class _Page extends StatelessWidget {
  const _Page({
    required this.icon,
    required this.title,
    this.lines = const [],
    this.actions = const [],
  });

  final IconData icon;
  final String title;
  final List<String> lines;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsetsDirectional.all(AppSpacing.screenMargin),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: ExcludeSemantics(
                child: Medallion(
                  size: 112,
                  child: Icon(
                    icon,
                    size: AppIconSize.feature,
                    color: context.colors.gold,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 24),
            Semantics(
              header: true,
              child: Text(
                title,
                textAlign: TextAlign.center,
                style: theme.headlineSmall,
              ),
            ),
            for (final line in lines) ...[
              const SizedBox(height: 8),
              Text(line, textAlign: TextAlign.center, style: theme.bodyLarge),
            ],
            const SizedBox(height: 16),
            for (final action in actions) ...[
              const SizedBox(height: 8),
              action,
            ],
          ],
        ),
      ),
    );
  }
}

Widget _label(String words) => Text(words, textAlign: TextAlign.center);

/// Nothing is stored before the tap.
class _Invite extends ConsumerStatefulWidget {
  const _Invite(this.code, {super.key});

  final KhatmaPartCode code;

  @override
  ConsumerState<_Invite> createState() => _InviteState();
}

class _InviteState extends ConsumerState<_Invite> {
  bool _busy = false;

  Future<void> _accept() async {
    final quran = ref.read(quranProvider).value;
    if (_busy || quran == null) return;
    _busy = true;
    final code = widget.code;
    final db = ref.read(databaseProvider);
    final router = GoRouter.of(context);
    await db.addKhatma(
      familyPlan(
        quran,
        today: ref.read(khatmaDayProvider),
        id: code.id,
        title: code.title,
        part: code.part,
        parts: code.parts,
        fromJuz: code.fromJuz,
        toJuz: code.toJuz,
        endDay: code.endDay,
      ),
    );
    router.pushReplacement(AppRoutes.khatma).ignore();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final code = widget.code;
    final quran = ref.watch(quranProvider).value;
    final mine = ref.watch(khatmasProvider).value;
    final have =
        mine?.any((k) => k.shareId == code.id && k.part == code.part) ?? false;
    return _Page(
      icon: AppIcons.quran,
      title: code.name.isEmpty
          ? l10n.khatmaInvite
          : l10n.khatmaInviteFrom(code.name),
      lines: [
        if (code.title.isNotEmpty) code.title,
        l10n.juzRange(settings, code.fromJuz, code.toJuz),
        if (code.endDay case final end?)
          l10n.khatmaUntil(l10n.dayName(settings, end)),
        if (have) l10n.khatmaHave else l10n.qhFamilyReceiveHow,
      ],
      actions: [
        if (have)
          FilledButton(
            onPressed: () => context.pushReplacement(AppRoutes.khatma),
            child: _label(l10n.khatmaOpen),
          )
        else if (mine != null)
          FilledButton.icon(
            onPressed: quran == null ? null : _accept,
            icon: const Icon(AppIcons.add),
            label: _label(l10n.khatmaAccept),
          ),
      ],
    );
  }
}

/// Opening the link marks the part, with a way back.
class _Done extends ConsumerStatefulWidget {
  const _Done(this.code, {super.key});

  final KhatmaPartCode code;

  @override
  ConsumerState<_Done> createState() => _DoneState();
}

class _DoneState extends ConsumerState<_Done> {
  /// Null until the stored list was read.
  bool? _known;

  /// Whether this link changed something that can be taken back.
  bool _marked = false;

  @override
  void initState() {
    super.initState();
    unawaited(_mark());
  }

  Future<void> _set(bool done) => changeFamilyKhatmas(
    ref.read(databaseProvider),
    (all) => [
      for (final k in all)
        k.has(widget.code) ? k.withDone(widget.code.part - 1, done) : k,
    ],
  );

  Future<void> _mark() async {
    final db = ref.read(databaseProvider);
    final khatma = (await readFamilyKhatmas(db))
        .where((k) => k.has(widget.code))
        .firstOrNull;
    final fresh = khatma != null && !khatma.members[widget.code.part - 1].done;
    if (fresh) await _set(true);
    if (!mounted) return;
    setState(() {
      _known = khatma != null;
      _marked = fresh;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final code = widget.code;
    final known = _known;
    if (known == null) return const SizedBox.shrink();
    final juz = l10n.juzRange(settings, code.fromJuz, code.toJuz);
    return _Page(
      icon: known ? AppIcons.checkCircle : AppIcons.info,
      title: code.name.isEmpty
          ? l10n.khatmaDoneMessage(juz)
          : l10n.khatmaDoneFrom(code.name, juz),
      lines: [if (known) l10n.khatmaMarkedPart else l10n.khatmaUnknown],
      actions: [
        if (known)
          FilledButton(
            onPressed: () =>
                context.pushReplacement(AppRoutes.khatmaFamilyOf(code.id)),
            child: _label(l10n.khatmaOpen),
          ),
        if (_marked)
          TextButton.icon(
            onPressed: () async {
              await _set(false);
              if (mounted) setState(() => _marked = false);
            },
            icon: const Icon(AppIcons.undo),
            label: _label(l10n.undo),
          ),
      ],
    );
  }
}
