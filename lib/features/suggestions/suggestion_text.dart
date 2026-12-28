import 'package:adhkari/app/labels.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/core/arabic_text.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/dhikr/dhikr_text.dart';
import 'package:adhkari/features/dhikr/documentation_sheet.dart';
import 'package:adhkari/features/suggestions/suggestion_labels.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// A suggested text with what is known about it: its verses, its virtue and
/// who recorded it. Missing parts are left out.
class SuggestionText extends ConsumerWidget {
  const SuggestionText(this.dhikr, {this.virtueLines, super.key});

  final Dhikr dhikr;

  /// Cuts a long virtue short, where the whole card leads to the dhikr.
  final int? virtueLines;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final colors = context.colors;
    final settings = ref.watch(settingsProvider);
    final occasion = l10n.occasionOf(dhikr);
    final virtue = virtueOf(dhikr, settings);
    final by = attributionFor(dhikr, settings);
    const gap = SizedBox(height: AppSpacing.unit * 1.5);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (occasion != null) ...[DhikrNote(occasion), gap],
        DhikrText(dhikr, fontSize: settings.readingFontSize),
        if (namesVerses(dhikr)) ...[
          gap,
          DhikrNote(
            [
              for (final r in dhikr.quranRefs)
                l10n.verseReference(r, settings.number),
            ].join('\n'),
          ),
        ],
        DhikrTranslation(dhikr),
        if (virtue != null) ...[
          const SizedBox(height: AppSpacing.unit * 2),
          Text(
            l10n.virtueLabel,
            textAlign: TextAlign.center,
            style: theme.labelMedium?.copyWith(color: colors.gold),
          ),
          Text(
            virtue,
            maxLines: virtueLines,
            overflow: virtueLines == null ? null : TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            textDirection: isArabic(virtue)
                ? TextDirection.rtl
                : TextDirection.ltr,
            style: theme.bodyMedium?.copyWith(color: colors.textSecondary),
          ),
        ],
        if (by.isNotEmpty) ...[gap, DhikrNote(by)],
        if (!dhikr.reviewed) ...const [gap, Center(child: UnreviewedBadge())],
      ],
    );
  }
}
