import 'dart:async';
import 'dart:typed_data';

import 'package:adhkari/app/back_fallback.dart';
import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/platform.dart';
import 'package:adhkari/features/online_library/submissions.dart';
import 'package:adhkari/features/settings/choice_bar.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The words for why something could not be sent.
String submitProblemText(AppLocalizations l10n, SubmitProblem problem) =>
    switch (problem) {
      SubmitProblem.offline => l10n.olibAddOffline,
      SubmitProblem.tooMany => l10n.olibAddTooMany,
      SubmitProblem.full => l10n.olibAddFull,
      SubmitProblem.off => l10n.olibAddOff,
      SubmitProblem.picture => l10n.olibAddBadPicture,
      SubmitProblem.server => l10n.olibAddFailed,
    };

/// Send words or a picture for the library. Nothing is published before the
/// owner has checked it.
class SubmitScreen extends ConsumerStatefulWidget {
  const SubmitScreen({super.key});

  @override
  ConsumerState<SubmitScreen> createState() => _SubmitScreenState();
}

class _SubmitScreenState extends ConsumerState<SubmitScreen> {
  final _title = TextEditingController();
  final _text = TextEditingController();
  final _source = TextEditingController();
  final _name = TextEditingController();

  bool _picture = false;
  SubmitKind _kind = SubmitKind.hadith;
  Uint8List? _bytes;
  bool _agreed = false;
  bool _busy = false;
  bool _done = false;

  /// What is wrong, shown above the button.
  String? _problem;

  @override
  void initState() {
    super.initState();
    unawaited(
      Future.microtask(
        () => ref.read(sentSubmissionsProvider.notifier).refresh(),
      ),
    );
  }

  @override
  void dispose() {
    for (final c in [_title, _text, _source, _name]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pick() async {
    final l10n = AppLocalizations.of(context);
    try {
      final picked = await ref.read(platformProvider).pickPicture();
      if (picked == null || !mounted) return;
      final clean = stripJpegMetadata(picked);
      setState(() {
        if (clean.length > submitMaxPicture) {
          _problem = l10n.olibAddBadPicture;
        } else {
          _bytes = clean;
          _problem = null;
        }
      });
    } on Exception {
      if (mounted) setState(() => _problem = l10n.olibAddBadPicture);
    }
  }

  /// The first field with more than the server takes. The fields count what is
  /// seen as one letter; the server counts also each vowel mark.
  String? _tooLong(AppLocalizations l10n) {
    for (final (controller, label, max) in [
      (_title, l10n.olibAddName, submitMaxTitle),
      (
        _text,
        _picture ? l10n.olibAddCaption : l10n.olibAddText,
        _picture ? submitMaxCaption : submitMaxText,
      ),
      (_source, l10n.olibAddSource, submitMaxSource),
      (_name, l10n.olibAddYourName, submitMaxName),
    ]) {
      if (tidySubmitted(controller.text).length > max) {
        return l10n.olibAddTooLong(label);
      }
    }
    return null;
  }

  /// What is still missing, in words, or null.
  String? _missing(AppLocalizations l10n) {
    if (_picture && _bytes == null) return l10n.olibAddNeedPicture;
    if (_title.text.trim().isEmpty) return l10n.olibAddNeedTitle;
    if (!_picture && _text.text.trim().isEmpty) return l10n.olibAddNeedText;
    if (_source.text.trim().isEmpty) return l10n.olibAddNeedSource;
    if (!_agreed) return l10n.olibAddNeedAgree;
    return null;
  }

  Future<void> _send() async {
    final l10n = AppLocalizations.of(context);
    final sender = ref.read(submissionSenderProvider);
    final missing = _missing(l10n) ?? _tooLong(l10n);
    if (missing != null || sender == null) {
      setState(() => _problem = missing ?? l10n.olibAddFailed);
      return;
    }
    setState(() {
      _busy = true;
      _problem = null;
    });
    final title = tidySubmitted(_title.text);
    // Held while the sending runs, even if the screen is left.
    final sent = ref.read(sentSubmissionsProvider.notifier);
    try {
      final id = await sender.send({
        'schema': 1,
        'kind': _picture ? 'image' : 'text',
        if (!_picture) 'type': _kind.name,
        'title': title,
        'text': tidySubmitted(_text.text),
        'source': tidySubmitted(_source.text),
        'name': tidySubmitted(_name.text),
        'agree': true,
      }, picture: _picture ? _bytes : null);
      await sent.add(id, title);
      if (mounted) setState(() => _done = true);
    } on SubmitException catch (e) {
      if (mounted) {
        setState(() => _problem = submitProblemText(l10n, e.problem));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _again() {
    for (final c in [_title, _text, _source]) {
      c.clear();
    }
    setState(() {
      _bytes = null;
      _agreed = false;
      _done = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    const gap = SizedBox(height: 16);

    Widget field(
      TextEditingController controller,
      String label,
      int max, {
      String? hint,
      int lines = 1,
    }) => Padding(
      padding: const EdgeInsets.only(top: 16),
      child: TextField(
        controller: controller,
        maxLength: max,
        minLines: lines,
        maxLines: lines == 1 ? 1 : lines + 6,
        enabled: !_busy,
        decoration: InputDecoration(
          labelText: label,
          helperText: hint,
          helperMaxLines: 3,
          alignLabelWithHint: true,
          // Shown only when it matters.
          counterText: '',
        ),
      ),
    );

    return BackFallback(
      location: AppRoutes.onlineLibrary,
      title: l10n.olibAddTitle,
      body: ListView(
        padding: EdgeInsetsDirectional.fromSTEB(
          AppSpacing.screenMargin,
          AppSpacing.unit,
          AppSpacing.screenMargin,
          32 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          if (_done) ...[
            const Center(child: IconTile(AppIcons.check, size: 64)),
            gap,
            Semantics(
              liveRegion: true,
              child: Text(
                l10n.olibAddDone,
                textAlign: TextAlign.center,
                style: theme.titleLarge,
              ),
            ),
            gap,
            FilledButton(
              onPressed: () => context.canPop()
                  ? context.pop()
                  : context.go(AppRoutes.onlineLibrary),
              child: Text(l10n.olibAddBack),
            ),
            TextButton(onPressed: _again, child: Text(l10n.olibAddAgain)),
          ] else ...[
            Text(l10n.olibAddNote, style: theme.bodyMedium),
            gap,
            ChoiceBar<bool>(
              choices: [
                (value: false, label: l10n.olibAddWords, icon: null),
                (value: true, label: l10n.olibAddPicture, icon: null),
              ],
              selected: _picture,
              onSelected: (value) => setState(() {
                _picture = value;
                _problem = null;
              }),
            ),
            if (_picture) ...[
              gap,
              if (_bytes case final bytes?)
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 320),
                  child: Image.memory(
                    bytes,
                    fit: BoxFit.contain,
                    semanticLabel: l10n.olibAddPicture,
                    errorBuilder: (_, _, _) => const Icon(AppIcons.image),
                  ),
                ),
              OutlinedButton.icon(
                onPressed: _busy ? null : _pick,
                icon: const Icon(AppIcons.image),
                label: Text(
                  _bytes == null ? l10n.olibAddChoose : l10n.olibAddChange,
                ),
              ),
            ] else ...[
              gap,
              Wrap(
                spacing: AppSpacing.unit,
                children: [
                  for (final (kind, label) in [
                    (SubmitKind.hadith, l10n.olibAddHadith),
                    (SubmitKind.dua, l10n.olibAddDua),
                    (SubmitKind.saying, l10n.olibAddSaying),
                  ])
                    ChoiceChip(
                      label: Text(label),
                      selected: _kind == kind,
                      materialTapTargetSize: MaterialTapTargetSize.padded,
                      onSelected: (_) => setState(() => _kind = kind),
                    ),
                ],
              ),
            ],
            field(_title, l10n.olibAddName, submitMaxTitle),
            field(
              _text,
              _picture ? l10n.olibAddCaption : l10n.olibAddText,
              _picture ? submitMaxCaption : submitMaxText,
              lines: _picture ? 2 : 5,
            ),
            field(
              _source,
              l10n.olibAddSource,
              submitMaxSource,
              hint: l10n.olibAddSourceHint,
              lines: 2,
            ),
            field(_name, l10n.olibAddYourName, submitMaxName),
            const SizedBox(height: 8),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: _agreed,
              onChanged: _busy
                  ? null
                  : (value) => setState(() => _agreed = value ?? false),
              title: Text(l10n.olibAddAgree, style: theme.bodyMedium),
            ),
            if (_problem case final problem?)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    problem,
                    style: theme.bodyMedium?.copyWith(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              ),
            gap,
            FilledButton.icon(
              onPressed: _busy ? null : _send,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(56),
              ),
              icon: Icon(_busy ? AppIcons.busy : AppIcons.send),
              label: Text(_busy ? l10n.olibAddSending : l10n.olibAddSend),
            ),
          ],
          const _Mine(),
        ],
      ),
    );
  }
}

/// What this phone sent, and what became of each.
class _Mine extends ConsumerWidget {
  const _Mine();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final list = ref.watch(sentSubmissionsProvider).value ?? const [];
    if (list.isEmpty) return const SizedBox.shrink();
    String why(String reason) => switch (reason) {
      'source' => l10n.olibWhySource,
      'duplicate' => l10n.olibWhyDuplicate,
      'offensive' => l10n.olibWhyOffensive,
      'picture' => l10n.olibWhyPicture,
      'rights' => l10n.olibWhyRights,
      _ => l10n.olibWhyNotFit,
    };
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(l10n.olibMine),
          const SizedBox(height: 8),
          ListGroup(
            children: [
              for (final sent in list)
                ListTile(
                  title: Text(sent.title, style: theme.bodyLarge),
                  subtitle: Text(switch (sent.state) {
                    SubmissionState.pending => l10n.olibStateWaiting,
                    SubmissionState.approved => l10n.olibStatePublished,
                    SubmissionState.rejected => l10n.olibStateRejected(
                      why(sent.reason),
                    ),
                  }, style: theme.bodySmall),
                  onTap: switch (sent.itemId) {
                    final id? => () => context.push(AppRoutes.onlineItem(id)),
                    null => null,
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }
}
