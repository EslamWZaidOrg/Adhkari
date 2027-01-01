/// Listening from the sheet of a verse.
library;

import 'dart:async';

import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/features/listen/listen_data.dart';
import 'package:adhkari/features/listen/listen_parts.dart';
import 'package:adhkari/features/listen/player_sheet.dart';
import 'package:adhkari/features/listen/recitation_controller.dart';
import 'package:adhkari/features/quran/verse_actions.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class ListenVerseAction extends ConsumerWidget {
  const ListenVerseAction(this.verse, {super.key});

  final QuranVerse verse;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(recitationsEnabledProvider)) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        NavRow(
          icon: AppIcons.listen,
          title: l10n.listenFromHere,
          trailing: const SizedBox.shrink(),
          onTap: () {
            final controller = ref.read(recitationProvider.notifier);
            Navigator.pop(context);
            unawaited(
              controller.start(surah: verse.ref.surah, verse: verse.ref.ayah),
            );
          },
        ),
        NavRow(
          icon: AppIcons.repeat,
          title: l10n.listenRepeatFromHere,
          trailing: const SizedBox.shrink(),
          onTap: () {
            // The sheet of the verse goes, and its context with it.
            final under = Navigator.of(context, rootNavigator: true).context;
            Navigator.pop(context);
            unawaited(
              showListenSheet<void>(
                under,
                RepeatPanel(verse.surah, from: verse.ref.ayah),
              ),
            );
          },
        ),
      ],
    );
  }
}
