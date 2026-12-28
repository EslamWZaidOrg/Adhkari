import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/memorize/review_schedule.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// How far a dhikr is along the review intervals: a filled dot for each easy
/// review in a row, and a hollow one for each that is left.
class ReviewSteps extends ConsumerWidget {
  const ReviewSteps(this.step, {super.key});

  final int step;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final number = ref.watch(settingsProvider).number;
    final colors = context.colors;
    final total = reviewIntervals.length;
    final done = step.clamp(0, total);
    return Semantics(
      label: AppLocalizations.of(context)
          .reviewProgress(number(done), number(total)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < total; i++)
            Container(
              width: 8,
              height: 8,
              margin: const EdgeInsetsDirectional.only(start: 6),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: i < done ? colors.gold : null,
                border: Border.all(
                  color: i < done ? colors.gold : colors.textMuted,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
