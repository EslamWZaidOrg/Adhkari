/// Small pieces shared by the screens and sheets of listening.
library;

import 'dart:async';

import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/quran.dart';
import 'package:adhkari/core/recitation.dart';
import 'package:adhkari/core/recitation_net.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/listen/downloads.dart';
import 'package:adhkari/features/listen/recitation_controller.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// One calm sentence for what went wrong.
String listenProblemText(AppLocalizations l10n, RecitationProblem? problem) =>
    switch (problem) {
      RecitationProblem.offline => l10n.listenOffline,
      RecitationProblem.missing => l10n.listenMissing,
      _ => l10n.listenFailed,
    };

/// A time of a recording, as "3:07", in the digits of the user.
String clockText(AppSettings settings, Duration time) {
  String two(int n) =>
      '${n < 10 ? settings.number(0) : ''}${settings.number(n)}';
  final hours = time.inHours;
  final minutes = time.inMinutes % 60;
  return [
    if (hours > 0) settings.number(hours),
    hours > 0 ? two(minutes) : settings.number(minutes),
    two(time.inSeconds % 60),
  ].join(':');
}

/// A size in the digits of the user.
String sizeText(AppSettings settings, int bytes) {
  final text = megabytes(bytes);
  if (!settings.usesEasternDigits) return text;
  return text.split('.').map((n) => settings.number(int.parse(n))).join('٫');
}

/// Opens the reader at the verse being recited. It is only looked at there, so
/// the place to continue from stays; a reader that is open moves to it.
void openRecitedVerse(GoRouter router, Recitation now) {
  final route = AppRoutes.quranRead(
    VerseRef(now.surah.number, now.verse!),
    visit: true,
  );
  if (router.state.uri.path.startsWith('${AppRoutes.quran}/read/')) {
    unawaited(router.pushReplacement<void>(route));
  } else {
    unawaited(router.push<void>(route));
  }
}

Future<T?> showListenSheet<T>(BuildContext context, Widget child) =>
    showAppSheet<T>(
      context: context,
      useRootNavigator: true,
      builder: (_) => SingleChildScrollView(
        padding: const EdgeInsetsDirectional.fromSTEB(
          AppSpacing.screenMargin,
          0,
          AppSpacing.screenMargin,
          AppSpacing.unit * 3,
        ),
        child: child,
      ),
    );

/// Says the size first, and downloads only after a yes.
Future<void> askDownload(
  BuildContext context,
  Reading reading,
  List<int> surahs,
  String title,
) => showDialog<void>(
  context: context,
  builder: (_) => _DownloadDialog(reading, surahs, title),
);

class _DownloadDialog extends ConsumerStatefulWidget {
  const _DownloadDialog(this.reading, this.surahs, this.title);

  final Reading reading;
  final List<int> surahs;
  final String title;

  @override
  ConsumerState<_DownloadDialog> createState() => _DownloadDialogState();
}

class _DownloadDialogState extends ConsumerState<_DownloadDialog> {
  late final Future<int> _size = ref
      .read(downloadsProvider.notifier)
      .sizeOf(widget.reading, widget.surahs);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    return FutureBuilder<int>(
      future: _size,
      builder: (context, size) => AlertDialog(
        scrollable: true,
        title: Text(widget.title),
        content: Semantics(
          liveRegion: true,
          child: Text(
            size.hasData
                ? l10n.listenAsk(sizeText(settings, size.data!))
                : size.hasError
                ? l10n.listenOffline
                : l10n.listenMeasuring,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l10n.listenCancel),
          ),
          if (size.hasData)
            FilledButton(
              onPressed: () {
                unawaited(
                  ref
                      .read(downloadsProvider.notifier)
                      .add(widget.reading, widget.surahs),
                );
                Navigator.pop(context);
              },
              child: Text(l10n.listenDownload),
            ),
        ],
      ),
    );
  }
}

/// A sentence with an icon, for a problem that the screen goes on under.
class ListenNote extends StatelessWidget {
  const ListenNote(this.text, {this.actions = const [], super.key});

  final String text;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => AppCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              AppIcons.offline,
              size: AppIconSize.inline,
              color: context.colors.gold,
            ),
            const SizedBox(width: AppSpacing.unit),
            Expanded(child: Semantics(liveRegion: true, child: Text(text))),
          ],
        ),
        if (actions.isNotEmpty)
          Wrap(spacing: AppSpacing.unit, children: actions),
      ],
    ),
  );
}
