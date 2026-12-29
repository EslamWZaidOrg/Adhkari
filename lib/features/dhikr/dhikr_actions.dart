import 'dart:async';

import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/labels.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/core/app_link.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/dhikr/quiet_action.dart';
import 'package:adhkari/features/dhikr/share_text.dart';
import 'package:adhkari/features/my_wird/my_wird_action.dart';
import 'package:adhkari/features/share/share_sheet.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The shared text of [dhikr], with its source in the language of the app.
String shareTextFor(
  Dhikr dhikr,
  AppLocalizations l10n,
  AppSettings settings, {
  String? link,
}) => composeShareText(
  dhikr,
  appName: l10n.shareAppName,
  link: link,
  source: settings.language == AppLanguage.english
      ? dhikr.english?.source ?? dhikr.source
      : dhikr.source,
  references: [for (final r in dhikr.quranRefs) verseLabel(l10n, settings, r)],
);

String verseLabel(AppLocalizations l10n, AppSettings settings, QuranRef ref) =>
    l10n.verseReference(ref, settings.number);

/// The share button of a top bar or of a card. It opens the share sheet.
class ShareButton extends StatelessWidget {
  const ShareButton(this.dhikr, {this.color, super.key});

  final Dhikr dhikr;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final label = AppLocalizations.of(context).share;
    return IconButton(
      onPressed: () => showShareSheet(context, dhikr),
      tooltip: label,
      color: color,
      icon: Icon(AppIcons.share, semanticLabel: label),
    );
  }
}

/// Add to the user's wird, copy and share, after any [leading] actions of the
/// screen. They stand in one row, or two by two when the words need the room.
class DhikrActions extends ConsumerStatefulWidget {
  const DhikrActions(
    this.dhikr, {
    this.leading = const [],
    this.share = true,
    this.confirm = true,
    super.key,
  });

  final Dhikr dhikr;
  final List<Widget> leading;

  /// False where the screen already has a share button.
  final bool share;

  /// Passed to the actions that say what they did in a snack bar.
  final bool confirm;

  @override
  ConsumerState<DhikrActions> createState() => _DhikrActionsState();
}

class _DhikrActionsState extends ConsumerState<DhikrActions> {
  static const _confirmation = Duration(seconds: 2);

  Timer? _timer;
  bool _copied = false;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  String get _text => shareTextFor(
    widget.dhikr,
    AppLocalizations.of(context),
    ref.read(settingsProvider),
    link: ref.read(appLinkProvider),
  );

  /// The label changes in place, because a snack bar would be hidden behind
  /// the documentation sheet.
  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: _text));
    if (!mounted) return;
    setState(() => _copied = true);
    _timer?.cancel();
    _timer = Timer(_confirmation, () => setState(() => _copied = false));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final actions = [
      ...widget.leading,
      // A hadith is not counted, so it has no place in a wird.
      if (widget.dhikr.isCounted)
        MyWirdAction(widget.dhikr, confirm: widget.confirm),
      Semantics(
        liveRegion: _copied,
        child: QuietAction(
          icon: _copied ? AppIcons.check : AppIcons.copy,
          label: _copied ? l10n.copied : l10n.copyText,
          onPressed: _copy,
        ),
      ),
      if (widget.share)
        QuietAction(
          icon: AppIcons.share,
          label: l10n.share,
          onPressed: () => showShareSheet(context, widget.dhikr),
        ),
    ];
    // The labels stop growing at 150%, see QuietAction.
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final needed = actions.length * 72 * scale.clamp(1.0, 1.5);
    final room = MediaQuery.sizeOf(context).width - 2 * AppSpacing.screenMargin;
    final perRow = actions.length > 2 && needed > room ? 2 : actions.length;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var from = 0; from < actions.length; from += perRow)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = from; i < from + perRow; i++)
                Expanded(
                  child: i < actions.length ? actions[i] : const SizedBox(),
                ),
            ],
          ),
      ],
    );
  }
}
