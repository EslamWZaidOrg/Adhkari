import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/labels.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/arabic_text.dart';
import 'package:adhkari/core/clock.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/dhikr/dhikr_text.dart';
import 'package:adhkari/features/dhikr/documentation_sheet.dart';
import 'package:adhkari/features/memorize/memorize_screen.dart';
import 'package:adhkari/features/memorize/review_schedule.dart';
import 'package:adhkari/features/memorize/review_steps.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Hides words step by step. Tapping a hidden word reveals it, and the user
/// rates the recall.
class MemorizeDhikrScreen extends ConsumerStatefulWidget {
  const MemorizeDhikrScreen(this.dhikr, {super.key});

  final Dhikr dhikr;

  @override
  ConsumerState<MemorizeDhikrScreen> createState() =>
      _MemorizeDhikrScreenState();
}

class _MemorizeDhikrScreenState extends ConsumerState<MemorizeDhikrScreen> {
  HidingLevel _level = HidingLevel.none;
  final _revealed = <int>{};

  /// A second tap would pop the screen behind this one too.
  bool _rated = false;

  Future<void> _rate({required bool easy}) async {
    if (_rated) return;
    _rated = true;
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final cards = await ref.read(memoCardsProvider.future);
    final card = cards.where((c) => c.dhikrId == widget.dhikr.id).firstOrNull;
    final review = nextReview(
      step: card?.step ?? 0,
      easy: easy,
      today: ref.read(todayProvider),
    );
    await ref
        .read(databaseProvider)
        .saveMemoCard(widget.dhikr.id, review.step, review.dueDay);
    final date = l10n.date(
      parseDayKey(review.dueDay),
      ref.read(settingsProvider),
    );
    messenger.showSnackBar(SnackBar(content: Text(l10n.reviewSaved(date))));
    navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final fontSize = ref.watch(settingsProvider).readingFontSize;
    final dhikr = widget.dhikr;
    final words = dhikr.words;
    final levels = {
      HidingLevel.none: l10n.levelFull,
      HidingLevel.quarter: l10n.levelQuarter,
      HidingLevel.half: l10n.levelHalf,
      HidingLevel.allButFirst: l10n.levelFirst,
    };
    final theme = Theme.of(context).textTheme;
    final colors = context.colors;
    final occasion = l10n.occasionOf(dhikr);
    final step = ref
        .watch(memoCardsProvider)
        .value
        ?.where((c) => c.dhikrId == dhikr.id)
        .firstOrNull
        ?.step;
    final easy = FilledButton(
      onPressed: () => _rate(easy: true),
      child: Text(l10n.easy, textAlign: TextAlign.center),
    );
    final hard = OutlinedButton(
      onPressed: () => _rate(easy: false),
      child: Text(l10n.needsReview, textAlign: TextAlign.center),
    );
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.tabMemorize),
        actionsPadding: const EdgeInsetsDirectional.only(end: AppSpacing.unit),
        actions: [
          IconButton(
            onPressed: () => showDocumentation(context, dhikr),
            tooltip: l10n.documentation,
            icon: const Icon(AppIcons.info),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsetsDirectional.all(AppSpacing.screenMargin),
          children: [
            Semantics(
              label: l10n.levelLabel,
              child: Wrap(
                spacing: AppSpacing.unit,
                runSpacing: AppSpacing.unit,
                alignment: WrapAlignment.center,
                children: [
                  for (final MapEntry(key: level, value: label)
                      in levels.entries)
                    ChoiceChip(
                      label: Text(label),
                      selected: level == _level,
                      onSelected: (_) => setState(() {
                        _level = level;
                        _revealed.clear();
                      }),
                    ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.unit),
            Text(
              _level == HidingLevel.none ? '' : l10n.revealHint,
              textAlign: TextAlign.center,
              style: theme.bodySmall,
            ),
            const SizedBox(height: 16),
            if (occasion != null) ...[
              Text(
                occasion,
                textAlign: TextAlign.center,
                textDirection: isArabic(occasion)
                    ? TextDirection.rtl
                    : TextDirection.ltr,
                style: theme.labelLarge?.copyWith(color: colors.gold),
              ),
              const SizedBox(height: AppSpacing.unit),
            ],
            Wrap(
              textDirection: TextDirection.rtl,
              alignment: WrapAlignment.center,
              spacing: fontSize * 0.25,
              children: [
                for (final (i, word) in words.indexed)
                  _Word(
                    word,
                    style: dhikrStyle(context, dhikr, fontSize),
                    scaler: dhikrScaler(context, fontSize),
                    hidden:
                        isWordHidden(_level, i, words.length) &&
                        !_revealed.contains(i),
                    onReveal: () => setState(() => _revealed.add(i)),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.unit * 3),
            const GoldDivider(),
            const SizedBox(height: AppSpacing.unit * 3),
            Text(
              l10n.howWasIt,
              textAlign: TextAlign.center,
              style: theme.titleMedium,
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
              Center(child: ReviewSteps(step)),
            ],
          ],
        ),
      ),
    );
  }
}

class _Word extends StatelessWidget {
  const _Word(
    this.word, {
    required this.style,
    required this.scaler,
    required this.hidden,
    required this.onReveal,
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
            ),
            child: Visibility.maintain(visible: false, child: text),
          ),
        ),
      ),
    );
  }
}
