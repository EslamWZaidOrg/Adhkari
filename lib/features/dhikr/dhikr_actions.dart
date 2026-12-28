import 'dart:async';

import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/platform.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/dhikr/quiet_action.dart';
import 'package:adhkari/features/dhikr/share_text.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The shared text of [dhikr], with its source in the language of the app.
String shareTextFor(Dhikr dhikr, AppLocalizations l10n, AppSettings settings) =>
    composeShareText(
      dhikr,
      appName: l10n.appTitle,
      warning: dhikr.reviewed ? null : l10n.unreviewed,
      source: settings.language == AppLanguage.english
          ? dhikr.english?.source ?? dhikr.source
          : dhikr.source,
      references: [
        for (final r in dhikr.quranRefs) verseLabel(l10n, settings, r),
      ],
    );

String verseLabel(AppLocalizations l10n, AppSettings settings, QuranRef ref) {
  final number = settings.number;
  return ref.from == ref.to
      ? l10n.verseRef(ref.surahName, number(ref.from))
      : l10n.verseRangeRef(ref.surahName, number(ref.from), number(ref.to));
}

/// Copy and share, after any [leading] actions of the screen.
class DhikrActions extends ConsumerStatefulWidget {
  const DhikrActions(this.dhikr, {this.leading = const [], super.key});

  final Dhikr dhikr;
  final List<Widget> leading;

  @override
  ConsumerState<DhikrActions> createState() => _DhikrActionsState();
}

class _DhikrActionsState extends ConsumerState<DhikrActions> {
  static const _confirmation = Duration(seconds: 2);

  Timer? _timer;
  bool _copied = false;
  bool _failed = false;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  String get _text => shareTextFor(
    widget.dhikr,
    AppLocalizations.of(context),
    ref.read(settingsProvider),
  );

  /// The label changes in place, because a snack bar would be hidden behind
  /// the documentation sheet.
  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: _text));
    if (!mounted) return;
    setState(() {
      _copied = true;
      _failed = false;
    });
    _timer?.cancel();
    _timer = Timer(_confirmation, () => setState(() => _copied = false));
  }

  Future<void> _share() async {
    var opened = false;
    try {
      opened = await ref.read(platformProvider).shareText(_text);
    } on PlatformException {
      // Told to the user below.
    } on MissingPluginException {
      // Told to the user below.
    }
    if (mounted) setState(() => _failed = !opened);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final action in widget.leading) Expanded(child: action),
            Expanded(
              child: Semantics(
                liveRegion: _copied,
                child: QuietAction(
                  icon: _copied ? Icons.check : Icons.copy_outlined,
                  label: _copied ? l10n.copied : l10n.copyText,
                  onPressed: _copy,
                ),
              ),
            ),
            Expanded(
              child: QuietAction(
                icon: Icons.share_outlined,
                label: l10n.share,
                onPressed: _share,
              ),
            ),
          ],
        ),
        if (_failed)
          Semantics(
            liveRegion: true,
            child: Padding(
              padding: const EdgeInsetsDirectional.only(top: AppSpacing.unit),
              child: Text(
                l10n.shareFailed,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          ),
      ],
    );
  }
}
