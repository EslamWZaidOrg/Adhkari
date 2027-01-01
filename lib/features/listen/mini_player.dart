/// The small player above the dock on the Quran screens.
library;

import 'dart:async';

import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/listen/listen_data.dart';
import 'package:adhkari/features/listen/listen_parts.dart';
import 'package:adhkari/features/listen/player_sheet.dart';
import 'package:adhkari/features/listen/recitation_controller.dart';
import 'package:adhkari/features/quran/quran_labels.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Puts the player under [child] while something is being recited. The child
/// keeps its place in the tree, so nothing of it is lost when the player comes.
class WithMiniPlayer extends ConsumerWidget {
  const WithMiniPlayer({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shown =
        ref.watch(recitationsEnabledProvider) &&
        ref.watch(recitationProvider.select((s) => s != null)) &&
        // The keyboard needs the room.
        MediaQuery.viewInsetsOf(context).bottom == 0;
    final media = MediaQuery.of(context);
    return ColoredBox(
      color: context.colors.background,
      child: Column(
        children: [
          Expanded(
            child: MediaQuery(
              data: shown
                  ? media.copyWith(
                      padding: media.padding.copyWith(bottom: 0),
                      viewPadding: media.viewPadding.copyWith(bottom: 0),
                    )
                  : media,
              child: child,
            ),
          ),
          if (shown)
            Padding(
              padding: EdgeInsetsDirectional.fromSTEB(
                12,
                4,
                12,
                4 + media.padding.bottom,
              ),
              child: const MiniPlayer(),
            ),
        ],
      ),
    );
  }
}

class MiniPlayer extends ConsumerWidget {
  const MiniPlayer({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(recitationProvider);
    if (now == null) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final settings = ref.watch(settingsProvider);
    final controller = ref.read(recitationProvider.notifier);
    final failed = now.phase == RecitationPhase.failed;
    final title = l10n.quranSurahName(
      surahTitle(settings, now.surah.name, now.surah.latinName),
    );
    final subtitle = failed
        ? listenProblemText(l10n, now.problem)
        : now.phase == RecitationPhase.loading
        ? l10n.listenLoading
        : [
            if (now.verse != null) l10n.quranVerse(settings.number(now.verse!)),
            now.reading.name(settings.language.code),
          ].join(' · ');
    // A bar, so its text stops growing before it takes the screen.
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: AppCard(
        padding: EdgeInsetsDirectional.zero,
        child: Material(
          type: MaterialType.transparency,
          child: _WithProgress(
            controller.progress,
            child: Row(
              children: [
                Expanded(
                  child: Semantics(
                    container: true,
                    button: true,
                    hint: l10n.listenOpenPlayer,
                    child: InkWell(
                      onTap: () => unawaited(
                        showListenSheet<void>(context, const PlayerPanel()),
                      ),
                      child: Padding(
                        padding: const EdgeInsetsDirectional.fromSTEB(
                          14,
                          8,
                          8,
                          8,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              style: theme.titleSmall,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              subtitle,
                              style: theme.bodySmall,
                              maxLines: failed ? 3 : 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                if (now.followed && now.verse != null)
                  IconButton(
                    tooltip: l10n.listenGoToVerse,
                    icon: const Icon(AppIcons.quran),
                    onPressed: () =>
                        openRecitedVerse(GoRouter.of(context), now),
                  ),
                IconButton(
                  tooltip: failed
                      ? l10n.listenRetry
                      : now.playing
                      ? l10n.listenPause
                      : l10n.listenPlay,
                  icon: Icon(now.playing ? AppIcons.pause : AppIcons.play),
                  onPressed: now.phase == RecitationPhase.loading
                      ? null
                      : () => unawaited(controller.toggle()),
                ),
                IconButton(
                  tooltip: l10n.listenClose,
                  icon: const Icon(AppIcons.close),
                  onPressed: controller.stop,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A thin line under the small player: how far the surah is.
class _WithProgress extends StatelessWidget {
  const _WithProgress(this.progress, {required this.child});

  final ValueListenable<RecitationProgress> progress;
  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      child,
      PositionedDirectional(
        start: 0,
        end: 0,
        bottom: 0,
        child: ValueListenableBuilder(
          valueListenable: progress,
          builder: (context, value, _) {
            final (:at, :length) = value;
            if (at == null || length == null) return const SizedBox.shrink();
            return ExcludeSemantics(
              child: LinearProgressIndicator(
                value: (at.inMilliseconds / length.inMilliseconds).clamp(0, 1),
                minHeight: 2,
                backgroundColor: context.colors.border,
              ),
            );
          },
        ),
      ),
    ],
  );
}
