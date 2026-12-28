import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The counting area. The whole width is one large button within thumb reach.
class CounterButton extends ConsumerWidget {
  const CounterButton({
    required this.done,
    required this.total,
    required this.onTap,
    this.doneLabel,
    super.key,
  });

  final String done;
  final String total;
  final VoidCallback onTap;

  /// Shown instead of the numbers once the count is complete.
  final String? doneLabel;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final onAccent = theme.colorScheme.onPrimary;
    final l10n = AppLocalizations.of(context);
    final doneLabel = this.doneLabel;
    return Padding(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: AppSpacing.screenMargin,
      ),
      child: Semantics(
        button: true,
        excludeSemantics: true,
        liveRegion: true,
        label: doneLabel ?? l10n.counterLabel,
        value: l10n.progressOf(done, total),
        onTap: onTap,
        child: Material(
          color: theme.colorScheme.primary,
          borderRadius: BorderRadius.circular(AppSpacing.unit * 3),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            key: const ValueKey('counter'),
            enableFeedback: false,
            onTap: onTap,
            child: SizedBox(
              height: ref.watch(settingsProvider).seniorMode ? 152 : 128,
              width: double.infinity,
              child: Padding(
                padding: const EdgeInsetsDirectional.all(AppSpacing.unit),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: doneLabel != null
                      ? Text(
                          doneLabel,
                          style: theme.textTheme.headlineMedium?.copyWith(
                            color: onAccent,
                          ),
                        )
                      : Column(
                          children: [
                            Text(
                              done,
                              style: theme.textTheme.displayMedium?.copyWith(
                                color: onAccent,
                                fontWeight: FontWeight.w600,
                                height: 1.2,
                              ),
                            ),
                            Text(
                              l10n.outOf(total),
                              style: theme.textTheme.titleMedium?.copyWith(
                                color: onAccent,
                              ),
                            ),
                          ],
                        ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
