/// What memorizing a dhikr and memorizing verses share.
library;

import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/features/memorize/review_schedule.dart';
import 'package:adhkari/features/memorize/review_steps.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// The choice of how much is hidden, with its hint.
class HidingLevelChips extends StatelessWidget {
  const HidingLevelChips(this.level, {required this.onSelected, super.key});

  final HidingLevel level;
  final ValueChanged<HidingLevel> onSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final levels = {
      HidingLevel.none: l10n.levelFull,
      HidingLevel.quarter: l10n.levelQuarter,
      HidingLevel.half: l10n.levelHalf,
      HidingLevel.allButFirst: l10n.levelFirst,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          label: l10n.levelLabel,
          child: Wrap(
            spacing: AppSpacing.unit,
            runSpacing: AppSpacing.unit,
            alignment: WrapAlignment.center,
            children: [
              for (final MapEntry(key: value, value: label) in levels.entries)
                ChoiceChip(
                  label: Text(label),
                  selected: value == level,
                  onSelected: (_) => onSelected(value),
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.unit),
        Text(
          level == HidingLevel.none ? '' : l10n.revealHint,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }
}

/// A word, or a line in its place until it is tapped.
class MemorizeWord extends StatelessWidget {
  const MemorizeWord(
    this.word, {
    required this.style,
    required this.scaler,
    required this.hidden,
    required this.onReveal,
    super.key,
  });

  final String word;
  final TextStyle style;
  final TextScaler scaler;
  final bool hidden;
  final VoidCallback onReveal;

  @override
  Widget build(BuildContext context) {
    final text = Text(word, style: style, textScaler: scaler);
    if (!hidden) return text;
    final color = context.colors.gold;
    return Semantics(
      button: true,
      label: AppLocalizations.of(context).hiddenWord,
      onTap: onReveal,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onReveal,
        // Keeps the word's own width, with a line in place of the letters.
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: color, width: 2)),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minWidth: AppSpacing.minTouchTarget,
              minHeight: AppSpacing.minTouchTarget,
            ),
            child: Visibility.maintain(visible: false, child: text),
          ),
        ),
      ),
    );
  }
}

/// "How was it?" with its two answers, and how far the passage has come.
class RecallRating extends StatelessWidget {
  const RecallRating({required this.onRate, this.step, super.key});

  final void Function({required bool easy}) onRate;

  /// Null before the first review.
  final int? step;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final easy = FilledButton(
      onPressed: () => onRate(easy: true),
      child: Text(l10n.easy, textAlign: TextAlign.center),
    );
    final hard = OutlinedButton(
      onPressed: () => onRate(easy: false),
      child: Text(l10n.needsReview, textAlign: TextAlign.center),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: AppSpacing.unit * 3),
        const GoldDivider(),
        const SizedBox(height: AppSpacing.unit * 3),
        Text(
          l10n.howWasIt,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 12),
        if (MediaQuery.textScalerOf(context).scale(16) > 21) ...[
          easy,
          const SizedBox(height: AppSpacing.unit),
          hard,
        ] else
          Row(
            children: [
              Expanded(child: hard),
              const SizedBox(width: 12),
              Expanded(child: easy),
            ],
          ),
        if (step != null) ...[
          const SizedBox(height: 16),
          Center(child: ReviewSteps(step!)),
        ],
      ],
    );
  }
}
