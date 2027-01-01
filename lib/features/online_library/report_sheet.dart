import 'dart:async';

import 'package:adhkari/app/widgets/app_sheet.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/features/online_library/submissions.dart';
import 'package:adhkari/features/online_library/submit_screen.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Tells the owner that something is wrong with the item [id].
Future<void> showReportSheet(BuildContext context, String id) async {
  final messenger = ScaffoldMessenger.of(context);
  final l10n = AppLocalizations.of(context);
  final sent = await showAppSheet<bool>(
    context: context,
    useRootNavigator: true,
    builder: (_) => _ReportSheet(id),
  );
  if (sent ?? false) {
    messenger.showSnackBar(SnackBar(content: Text(l10n.olibReportDone)));
  }
}

class _ReportSheet extends ConsumerStatefulWidget {
  const _ReportSheet(this.id);

  final String id;

  @override
  ConsumerState<_ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends ConsumerState<_ReportSheet> {
  final _note = TextEditingController();
  ReportReason? _reason;
  bool _busy = false;
  SubmitProblem? _problem;
  bool _tooLong = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final sender = ref.read(submissionSenderProvider);
    final reason = _reason;
    if (sender == null || reason == null) return;
    final note = tidySubmitted(_note.text);
    if (note.length > submitMaxNote) return setState(() => _tooLong = true);
    setState(() {
      _tooLong = false;
      _busy = true;
      _problem = null;
    });
    try {
      await sender.send({
        'schema': 1,
        'kind': 'report',
        'itemId': widget.id,
        'reason': reason.wire,
        'note': note,
      });
      if (mounted) Navigator.pop(context, true);
    } on SubmitException catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _problem = e.problem;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    String label(ReportReason reason) => switch (reason) {
      ReportReason.wrongText => l10n.olibReportText,
      ReportReason.wrongSource => l10n.olibReportSource,
      ReportReason.offensive => l10n.olibReportOffensive,
      ReportReason.rights => l10n.olibReportRights,
      ReportReason.other => l10n.olibReportOther,
    };
    return SingleChildScrollView(
      padding: EdgeInsetsDirectional.fromSTEB(
        AppSpacing.screenMargin,
        0,
        AppSpacing.screenMargin,
        16 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(l10n.olibReport, style: theme.titleLarge),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: AppSpacing.unit,
            children: [
              for (final reason in ReportReason.values)
                ChoiceChip(
                  label: Text(label(reason)),
                  selected: _reason == reason,
                  materialTapTargetSize: MaterialTapTargetSize.padded,
                  onSelected: (_) => setState(() => _reason = reason),
                ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _note,
            maxLength: submitMaxNote,
            minLines: 2,
            maxLines: 5,
            decoration: InputDecoration(
              labelText: l10n.olibReportNote,
              alignLabelWithHint: true,
              counterText: '',
            ),
          ),
          if (_problem case final problem?)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  submitProblemText(l10n, problem),
                  style: theme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.error,
                  ),
                ),
              ),
            ),
          if (_tooLong)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  l10n.olibAddTooLong(l10n.olibReportNote),
                  style: theme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.error,
                  ),
                ),
              ),
            ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _busy || _reason == null ? null : _send,
            child: Text(_busy ? l10n.olibAddSending : l10n.olibReportSend),
          ),
        ],
      ),
    );
  }
}
