import 'dart:async';

import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/labels.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/app_link.dart';
import 'package:adhkari/core/khatma_code.dart';
import 'package:adhkari/core/my_wird.dart';
import 'package:adhkari/core/platform.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/core/wird_code.dart';
import 'package:adhkari/features/my_wird/incoming_wird.dart';
import 'package:adhkari/features/my_wird/sender.dart';
import 'package:adhkari/features/my_wird/wird_qr.dart';
import 'package:adhkari/features/share/share_sheet.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The message that carries a wird: what it is, how to open it, and the code on
/// its own marked line, so that it is found in the whole pasted message.
String composeWirdMessage(
  AppLocalizations l10n, {
  required String code,
  required int count,
  String name = '',
  String? page,
}) {
  final clean = cleanWirdName(name);
  return [
    senderGreeting(l10n, name: clean, count: count),
    if (page != null) ...['', l10n.familyMessageLink, wirdLink(page, code)],
    '',
    l10n.familyMessageHow,
    '',
    '$wirdCodeMarker$code',
  ].join('\n');
}

Future<T?> _sheet<T>(BuildContext context, Widget sheet) =>
    showModalBottomSheet<T>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => sheet,
    );

/// The two ways to send the wird: to open in their app, or to be read.
Future<void> showWirdSendChoice(
  BuildContext context,
  List<MyWirdEntry> wird,
) async {
  final ready = await _sheet<bool>(context, const _Choice());
  if (ready == null || !context.mounted) return;
  if (ready) {
    await _sheet<void>(context, WirdSendSheet(wird));
  } else {
    await showWirdShareSheet(context, wird);
  }
}

/// For a code that came in a message.
Future<void> showWirdCodeSheet(BuildContext context) =>
    _sheet<void>(context, const WirdCodeSheet());

/// The inside of a sheet: it scrolls, and stays above the keyboard.
class _SheetBody extends StatelessWidget {
  const _SheetBody({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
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
            title,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleLarge,
          ),
        ),
        const SizedBox(height: AppSpacing.unit * 2),
        ...children,
      ],
    ),
  );
}

class _Choice extends StatelessWidget {
  const _Choice();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // With large text the icons give their room to the words.
    final large = MediaQuery.textScalerOf(context).scale(16) > 21;
    return _SheetBody(
      title: l10n.familySendChoiceTitle,
      children: [
        ListGroup(
          children: [
            NavRow(
              icon: large ? null : AppIcons.send,
              title: l10n.familySendReady,
              subtitle: l10n.familySendReadyHint,
              onTap: () => Navigator.pop(context, true),
            ),
            NavRow(
              icon: large ? null : AppIcons.image,
              title: l10n.familySendPictures,
              subtitle: l10n.familySendPicturesHint,
              onTap: () => Navigator.pop(context, false),
            ),
          ],
        ),
      ],
    );
  }
}

/// Names the wird, shows what goes, and sends it: as a message, or as a QR code
/// for those in the same room. The name is kept for the next time.
class WirdSendSheet extends ConsumerStatefulWidget {
  const WirdSendSheet(this.wird, {super.key});

  final List<MyWirdEntry> wird;

  @override
  ConsumerState<WirdSendSheet> createState() => _WirdSendSheetState();
}

class _WirdSendSheetState extends ConsumerState<WirdSendSheet> {
  late final _name = TextEditingController(
    text: ref.read(settingsProvider).share.senderName,
  );
  bool _qr = false;
  String? _message;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  String? get _code => encodeWirdCode([
    for (final e in widget.wird) (id: e.dhikr.id, times: e.times),
  ], name: _name.text);

  Future<void> _send(String code) async {
    final l10n = AppLocalizations.of(context);
    final text = composeWirdMessage(
      l10n,
      code: code,
      count: widget.wird.length,
      name: _name.text,
      page: ref.read(wirdPageProvider),
    );
    _remember();
    var opened = false;
    try {
      opened = await ref.read(platformProvider).shareText(text);
    } on PlatformException {
      // The message under the buttons says what to do instead.
    }
    if (mounted) {
      setState(() => _message = opened ? null : l10n.familySendFailed);
    }
  }

  void _remember() =>
      unawaited(ref.read(settingsProvider.notifier).rememberSender(_name.text));

  Future<void> _copy(String code) async {
    _remember();
    final l10n = AppLocalizations.of(context);
    await Clipboard.setData(ClipboardData(text: code));
    if (mounted) setState(() => _message = l10n.familyCodeCopied);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final settings = ref.watch(settingsProvider);
    final page = ref.watch(wirdPageProvider);
    final code = _code;
    final image = !_qr || code == null
        ? null
        : wirdQrImage(
            page == null ? '$wirdCodeScheme$code' : wirdLink(page, code),
          );
    if (code == null) {
      return _SheetBody(
        title: l10n.familySendReady,
        children: [Text(l10n.familyTooBig, textAlign: TextAlign.center)],
      );
    }
    return _SheetBody(
      title: l10n.familySendReady,
      children: [
        TextField(
          controller: _name,
          inputFormatters: [senderNameFormatter],
          onChanged: (_) => setState(() => _message = null),
          textInputAction: TextInputAction.done,
          decoration: InputDecoration(
            labelText: l10n.familyNameLabel,
            hintText: l10n.familyNameHint,
          ),
        ),
        const SizedBox(height: AppSpacing.unit * 2),
        FilledButton.icon(
          onPressed: () => _send(code),
          icon: const Icon(AppIcons.send),
          label: Text(l10n.familySend),
        ),
        const SizedBox(height: AppSpacing.unit),
        OutlinedButton.icon(
          onPressed: () => _copy(code),
          icon: const Icon(AppIcons.copy),
          label: Text(l10n.familyCopyCode, textAlign: TextAlign.center),
        ),
        if (_message case final message?) ...[
          const SizedBox(height: AppSpacing.unit),
          Semantics(
            liveRegion: true,
            child: Text(message, textAlign: TextAlign.center),
          ),
        ],
        const SizedBox(height: AppSpacing.unit),
        if (!_qr)
          TextButton.icon(
            onPressed: () => setState(() => _qr = true),
            icon: const Icon(AppIcons.qrCode),
            label: Text(l10n.familyShowQr, textAlign: TextAlign.center),
          )
        else if (image == null)
          Text(l10n.familyQrTooBig, textAlign: TextAlign.center)
        else ...[
          const SizedBox(height: AppSpacing.unit),
          WirdQr(image, label: l10n.familyQrLabel),
          const SizedBox(height: AppSpacing.unit),
          Text(
            page == null ? l10n.familyQrNoteApp : l10n.familyQrNoteLink,
            textAlign: TextAlign.center,
            style: theme.bodySmall,
          ),
        ],
        const SizedBox(height: AppSpacing.unit * 2),
        SectionHeader(l10n.familyWillSend),
        const SizedBox(height: AppSpacing.unit),
        Text(l10n.familyWillSendNote, style: theme.bodySmall),
        const SizedBox(height: AppSpacing.unit),
        ListGroup(
          children: [
            for (final e in widget.wird)
              Padding(
                padding: const EdgeInsetsDirectional.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      e.dhikr.text.replaceAll('\n', ' '),
                      textDirection: TextDirection.rtl,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: e.dhikr.isQuran
                            ? AppFonts.quran
                            : AppFonts.dhikr,
                        fontSize: settings.seniorMode ? 20 : 18,
                        height: 2,
                        color: context.colors.text,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.unit / 2),
                    Text(
                      l10n.timesOf(e.times, settings),
                      style: theme.bodySmall,
                    ),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// What is wrong with a code, in words.
String wirdProblemText(AppLocalizations l10n, WirdCodeProblem problem) =>
    switch (problem) {
      WirdCodeProblem.notFound => l10n.familyErrorNotFound,
      WirdCodeProblem.damaged => l10n.familyErrorDamaged,
      WirdCodeProblem.tooLong => l10n.familyErrorTooLong,
      WirdCodeProblem.newerVersion => l10n.familyErrorNewer,
      WirdCodeProblem.outOfRange => l10n.familyErrorOutOfRange,
      WirdCodeProblem.duplicate => l10n.familyErrorDuplicate,
    };

/// A field for a code or a whole message. The clipboard is read only when the
/// user taps paste.
class WirdCodeSheet extends ConsumerStatefulWidget {
  const WirdCodeSheet({super.key});

  @override
  ConsumerState<WirdCodeSheet> createState() => _WirdCodeSheetState();
}

class _WirdCodeSheetState extends ConsumerState<WirdCodeSheet> {
  final _text = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _paste() async {
    final l10n = AppLocalizations.of(context);
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (!mounted) return;
    final text = data?.text ?? '';
    if (text.trim().isEmpty) {
      setState(() => _error = l10n.familyPasteEmpty);
      return;
    }
    // One more than is read, so that too long is still told.
    _text.text = text.length > maxWirdMessageLength
        ? text.substring(0, maxWirdMessageLength + 1)
        : text;
    _open();
  }

  void _open() {
    // A message of a family khatma may be pasted here too.
    if (findKhatmaCode(_text.text) case final KhatmaPartCode khatma) {
      final inbox = ref.read(wirdInboxProvider);
      Navigator.pop(context);
      inbox.openKhatma(khatma);
      return;
    }
    switch (findWirdCode(_text.text)) {
      case final SharedWird wird:
        final inbox = ref.read(wirdInboxProvider);
        Navigator.pop(context);
        inbox.open(wird);
      case WirdCodeFailure(:final problem):
        setState(
          () => _error = wirdProblemText(AppLocalizations.of(context), problem),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return _SheetBody(
      title: l10n.familyEnterCode,
      children: [
        OutlinedButton.icon(
          onPressed: _paste,
          icon: const Icon(AppIcons.paste),
          label: Text(l10n.familyPaste),
        ),
        const SizedBox(height: AppSpacing.unit * 2),
        TextField(
          controller: _text,
          minLines: 2,
          maxLines: 4,
          autocorrect: false,
          enableSuggestions: false,
          inputFormatters: [
            LengthLimitingTextInputFormatter(maxWirdMessageLength + 1),
          ],
          onChanged: (_) => setState(() => _error = null),
          decoration: InputDecoration(
            labelText: l10n.familyCodeField,
            alignLabelWithHint: true,
          ),
        ),
        if (_error case final error?) ...[
          const SizedBox(height: AppSpacing.unit),
          Semantics(
            liveRegion: true,
            child: Text(
              error,
              textAlign: TextAlign.center,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.unit * 2),
        FilledButton(
          onPressed: _text.text.trim().isEmpty ? null : _open,
          child: Text(l10n.familyOpen),
        ),
      ],
    );
  }
}
