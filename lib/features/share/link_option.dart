import 'dart:async';

import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/app_link.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/platform.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/my_wird/sender.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Beside the pictures in the share sheet: a link that opens this very dhikr in
/// the app of whoever gets it.
class LinkOption extends StatelessWidget {
  const LinkOption(
    this.dhikr, {
    required this.enabled,
    required this.onSent,
    super.key,
  });

  final Dhikr dhikr;
  final bool enabled;
  final VoidCallback onSent;

  Future<void> _open(BuildContext context) async {
    final sent = await showModalBottomSheet<bool>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => LinkSendSheet(dhikr),
    );
    if (sent ?? false) onSent();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // With large text the icon gives its room to the words.
    final large = MediaQuery.textScalerOf(context).scale(16) > 21;
    return ListGroup(
      children: [
        NavRow(
          icon: large ? null : AppIcons.link,
          title: l10n.passLinkTitle,
          subtitle: l10n.passLinkHint,
          onTap: enabled ? () => unawaited(_open(context)) : null,
        ),
      ],
    );
  }
}

/// The name of the sender, if they want one, and one button that sends.
class LinkSendSheet extends ConsumerStatefulWidget {
  const LinkSendSheet(this.dhikr, {super.key});

  final Dhikr dhikr;

  @override
  ConsumerState<LinkSendSheet> createState() => _LinkSendSheetState();
}

class _LinkSendSheetState extends ConsumerState<LinkSendSheet> {
  late final _name = TextEditingController(
    text: ref.read(settingsProvider).share.senderName,
  );
  bool _failed = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final page = ref.read(wirdPageProvider);
    if (page == null) return;
    final name = _name.text;
    final text = composeDhikrLinkMessage(
      AppLocalizations.of(context),
      widget.dhikr,
      page: page,
      name: name,
    );
    unawaited(ref.read(settingsProvider.notifier).rememberSender(name));
    var opened = false;
    try {
      opened = text != null && await ref.read(platformProvider).shareText(text);
    } on PlatformException {
      // Said below the button.
    }
    if (!mounted) return;
    if (opened) {
      Navigator.pop(context, true);
    } else {
      setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SingleChildScrollView(
      padding: EdgeInsetsDirectional.fromSTEB(
        AppSpacing.screenMargin,
        0,
        AppSpacing.screenMargin,
        AppSpacing.screenMargin + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              l10n.passLinkTitle,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
          const SizedBox(height: AppSpacing.unit * 2),
          TextField(
            controller: _name,
            inputFormatters: [senderNameFormatter],
            textInputAction: TextInputAction.done,
            decoration: InputDecoration(
              labelText: l10n.familyNameLabel,
              hintText: l10n.familyNameHint,
            ),
          ),
          const SizedBox(height: AppSpacing.unit * 2),
          FilledButton.icon(
            onPressed: _send,
            icon: const Icon(AppIcons.send),
            label: Text(l10n.familySend),
          ),
          if (_failed) ...[
            const SizedBox(height: AppSpacing.unit),
            Semantics(
              liveRegion: true,
              child: Text(l10n.shareFailed, textAlign: TextAlign.center),
            ),
          ],
        ],
      ),
    );
  }
}
