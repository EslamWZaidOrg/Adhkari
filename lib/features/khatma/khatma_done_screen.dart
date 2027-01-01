import 'dart:async';

import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/app_link.dart';
import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/family_khatma.dart';
import 'package:adhkari/core/khatma.dart';
import 'package:adhkari/core/khatma_code.dart';
import 'package:adhkari/core/platform.dart';
import 'package:adhkari/core/quran_providers.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/khatma/khatma_labels.dart';
import 'package:adhkari/features/khatma/khatma_providers.dart';
import 'package:adhkari/features/my_wird/sender.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The calm end of a plan: begin again, or tell someone. A part of a family
/// khatma is told to its organizer.
class KhatmaDoneScreen extends ConsumerStatefulWidget {
  const KhatmaDoneScreen(this.id, {super.key});

  final int id;

  @override
  ConsumerState<KhatmaDoneScreen> createState() => _KhatmaDoneScreenState();
}

class _KhatmaDoneScreenState extends ConsumerState<KhatmaDoneScreen> {
  bool _failed = false;

  /// The own part of a khatma that is organized on this phone is marked here,
  /// with nothing to send.
  bool _marked = false;

  Future<void> _markOwn(Khatma khatma) async {
    final index = (khatma.part ?? 1) - 1;
    await changeFamilyKhatmas(
      ref.read(databaseProvider),
      (all) => [
        for (final family in all)
          family.id == khatma.shareId && index < family.members.length
              ? family.withDone(index, true)
              : family,
      ],
    );
  }

  Future<void> _send(String text) async {
    final sent = await sendToChat(ref.read(platformProvider), text);
    if (mounted) setState(() => _failed = !sent);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final settings = ref.watch(settingsProvider);
    final khatma = ref
        .watch(khatmasProvider)
        .value
        ?.where((k) => k.id == widget.id)
        .firstOrNull;
    final families = ref.watch(familyKhatmasProvider).value;
    final quran = ref.watch(quranProvider).value;
    if (khatma == null || families == null) return Scaffold(appBar: AppBar());

    final own = families.where((f) => f.id == khatma.shareId).firstOrNull;
    if (own != null && khatma.finished && !_marked) {
      _marked = true;
      unawaited(_markOwn(khatma));
    }

    String? done;
    if (khatma.shared && own == null && quran != null) {
      final (from, to) = juzOfKhatma(quran, khatma);
      final code = KhatmaPartCode(
        kind: KhatmaCodeKind.done,
        id: khatma.shareId ?? '',
        part: khatma.part ?? 0,
        parts: khatma.parts ?? 0,
        fromJuz: from,
        toJuz: to,
        title: khatma.name,
        name: settings.share.senderName,
        endDay: khatma.endDay,
      );
      if (encodeKhatmaCode(code) != null) {
        done = composeKhatmaMessage(
          l10n,
          settings,
          code,
          page: ref.watch(wirdPageProvider),
        );
      }
    }

    const gap = SizedBox(height: 12);
    Widget label(String words) => Text(words, textAlign: TextAlign.center);
    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        top: false,
        child: Center(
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
                        AppIcons.quran,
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
                    khatma.shared
                        ? l10n.khatmaPartFinishedTitle
                        : l10n.khatmaFinishedTitle,
                    textAlign: TextAlign.center,
                    style: theme.headlineSmall,
                  ),
                ),
                gap,
                Text(
                  l10n.khatmaFinishedBody,
                  textAlign: TextAlign.center,
                  style: theme.bodyLarge,
                ),
                const SizedBox(height: 24),
                if (done case final message?) ...[
                  FilledButton.icon(
                    onPressed: () => _send(message),
                    icon: const Icon(AppIcons.send),
                    label: label(l10n.khatmaSendDone),
                  ),
                  gap,
                  OutlinedButton(
                    onPressed: () =>
                        context.pushReplacement(AppRoutes.khatmaNew),
                    child: label(l10n.khatmaAgain),
                  ),
                ] else ...[
                  FilledButton(
                    onPressed: () =>
                        context.pushReplacement(AppRoutes.khatmaNew),
                    child: label(l10n.khatmaAgain),
                  ),
                  if (!khatma.shared) ...[
                    gap,
                    OutlinedButton.icon(
                      onPressed: () => _send(
                        [
                          l10n.khatmaTellText,
                          ?ref.read(appLinkProvider),
                        ].join('\n'),
                      ),
                      icon: const Icon(AppIcons.share),
                      label: label(l10n.khatmaTell),
                    ),
                  ],
                ],
                if (_failed)
                  Semantics(liveRegion: true, child: label(l10n.shareFailed)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
