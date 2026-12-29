import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/progress_ring.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The counting area: a ring with the number, in thumb reach. The whole width
/// around it is one button.
class CounterButton extends ConsumerStatefulWidget {
  const CounterButton({
    required this.done,
    required this.total,
    required this.progress,
    required this.onTap,
    this.single = false,
    this.doneLabel,
    this.subject,
    super.key,
  });

  final String done;
  final String total;

  /// From 0 to 1.
  final double progress;
  final VoidCallback onTap;

  /// Read once: a check mark and "once" instead of the numbers.
  final bool single;

  /// Shown with a check mark once the count is complete.
  final String? doneLabel;

  /// What is being counted. The ring of another one starts fresh instead of
  /// unwinding from the last.
  final String? subject;

  @override
  ConsumerState<CounterButton> createState() => _CounterButtonState();
}

class _CounterButtonState extends ConsumerState<CounterButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.colors;
    final l10n = AppLocalizations.of(context);
    final doneLabel = widget.doneLabel;
    final senior = ref.watch(settingsProvider).seniorMode;
    // Short screens leave more of the height to the text.
    final compact = MediaQuery.sizeOf(context).height < 640;
    final size = (senior ? 160.0 : 136.0) - (compact ? 32 : 0);

    final Widget content;
    if (doneLabel != null) {
      content = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(AppIcons.check, size: 40, color: colors.gold),
          // Wraps instead of shrinking to one long line inside the ring.
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: size * 0.8),
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.2,
              child: Text(
                doneLabel,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleSmall?.copyWith(color: colors.gold),
              ),
            ),
          ),
        ],
      );
    } else if (widget.single) {
      content = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(AppIcons.check, size: 40, color: colors.text),
          Text(
            l10n.times(1, widget.total),
            style: theme.textTheme.labelLarge?.copyWith(
              color: colors.textSecondary,
            ),
          ),
        ],
      );
    } else {
      content = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            widget.done,
            style: theme.textTheme.displayLarge?.copyWith(
              fontSize: 48,
              height: 1.1,
            ),
          ),
          Text(
            l10n.outOf(widget.total),
            style: theme.textTheme.labelLarge?.copyWith(
              color: colors.textSecondary,
            ),
          ),
        ],
      );
    }

    return Padding(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: AppSpacing.screenMargin,
      ),
      child: Semantics(
        button: true,
        excludeSemantics: true,
        liveRegion: true,
        label: doneLabel ?? l10n.counterLabel,
        value: l10n.progressOf(widget.done, widget.total),
        onTap: widget.onTap,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            key: const ValueKey('counter'),
            enableFeedback: false,
            borderRadius: BorderRadius.circular(AppRadius.large),
            onTap: widget.onTap,
            onHighlightChanged: (pressed) => setState(() => _pressed = pressed),
            child: SizedBox(
              height: size + AppSpacing.unit * 2,
              width: double.infinity,
              child: Center(
                child: AnimatedScale(
                  scale: _pressed ? 0.97 : 1,
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : AppMotion.fast,
                  curve: AppMotion.curve,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: colors.surface,
                      boxShadow: colors.softShadow,
                    ),
                    child: ProgressRing(
                      key: ValueKey(widget.subject),
                      value: widget.progress,
                      size: size,
                      stroke: 5,
                      child: content,
                    ),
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
