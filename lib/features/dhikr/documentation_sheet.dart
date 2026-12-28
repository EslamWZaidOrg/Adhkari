import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/core/app_info.dart';
import 'package:adhkari/core/arabic_text.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/platform.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

Future<void> showDocumentation(BuildContext context, Dhikr dhikr) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => DocumentationSheet(dhikr),
    );

/// Source, grade, virtue and word meanings. Missing fields are named as
/// missing instead of being hidden.
class DocumentationSheet extends ConsumerWidget {
  const DocumentationSheet(this.dhikr, {super.key});

  final Dhikr dhikr;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final number = settings.number;
    final english = settings.language == AppLanguage.english
        ? dhikr.english
        : null;
    final canReport =
        supportEmail.isNotEmpty || ref.watch(showsUnreviewedProvider);
    final grade = [?dhikr.grade, ?dhikr.gradeBy].join('، ');
    return SingleChildScrollView(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.screenMargin,
        0,
        AppSpacing.screenMargin,
        AppSpacing.screenMargin,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              l10n.documentation,
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
          if (!dhikr.reviewed) ...[
            const SizedBox(height: AppSpacing.unit),
            const Align(
              alignment: AlignmentDirectional.centerStart,
              child: UnreviewedBadge(),
            ),
          ],
          if (dhikr.isQuran)
            _Field(
              l10n.docVerses,
              dhikr.quranRefs
                  .map(
                    (r) => r.from == r.to
                        ? l10n.verseRef(r.surahName, number(r.from))
                        : l10n.verseRangeRef(
                            r.surahName,
                            number(r.from),
                            number(r.to),
                          ),
                  )
                  .join('\n'),
            ),
          _Field(
            l10n.docSource,
            english?.source ?? dhikr.source ?? l10n.docMissing,
          ),
          if (!dhikr.isQuran || grade.isNotEmpty)
            _Field(l10n.docGrade, grade.isEmpty ? l10n.docMissing : grade),
          if (english?.hadith ?? dhikr.hadith case final hadith?)
            _Field(l10n.docHadith, hadith),
          if (english?.virtue ?? dhikr.virtue case final virtue?)
            _Field(l10n.docVirtue, virtue),
          if (english?.vocabulary ?? dhikr.vocabulary case final words?)
            _Field(l10n.docVocabulary, words),
          const SizedBox(height: AppSpacing.unit * 3),
          if (canReport)
            OutlinedButton.icon(
              onPressed: () => _report(context, ref),
              icon: const Icon(Icons.flag_outlined),
              label: Text(l10n.reportMistake),
            ),
        ],
      ),
    );
  }

  Future<void> _report(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final opened = await ref
        .read(platformProvider)
        .composeEmail(
          to: supportEmail,
          subject: l10n.reportSubject(dhikr.id),
          body: l10n.reportBody(
            dhikr.id,
            ref.read(contentProvider).version,
            appVersion,
          ),
        );
    if (opened) return;
    navigator.pop();
    messenger.showSnackBar(SnackBar(content: Text(l10n.noEmailApp)));
  }
}

class _Field extends StatelessWidget {
  const _Field(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsetsDirectional.only(top: AppSpacing.unit * 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            label,
            style: theme.textTheme.labelLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.unit / 2),
          Text(
            value,
            textDirection: isArabic(value)
                ? TextDirection.rtl
                : TextDirection.ltr,
            style: theme.textTheme.bodyLarge,
          ),
        ],
      ),
    );
  }
}

/// Shown on content that no human has reviewed yet (development builds only).
class UnreviewedBadge extends StatelessWidget {
  const UnreviewedBadge({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border.all(color: theme.colorScheme.onSurfaceVariant),
        borderRadius: BorderRadius.circular(AppSpacing.unit),
      ),
      child: Padding(
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: AppSpacing.unit,
          vertical: 2,
        ),
        child: Text(
          AppLocalizations.of(context).unreviewed,
          style: theme.textTheme.labelMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}
