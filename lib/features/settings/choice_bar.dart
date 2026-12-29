import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:material_ui/material_ui.dart';

/// One option of a [ChoiceBar].
typedef Choice<T> = ({T value, String label, IconData? icon});

/// A segmented choice of a few options. They stand side by side, and under
/// each other when the labels would not fit.
class ChoiceBar<T> extends StatelessWidget {
  const ChoiceBar({
    required this.choices,
    required this.selected,
    required this.onSelected,
    super.key,
  });

  final List<Choice<T>> choices;
  final T selected;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border.all(color: colors.border),
        borderRadius: BorderRadius.circular(AppRadius.medium),
      ),
      child: Padding(
        padding: const EdgeInsets.all(5),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final stacked = constraints.maxWidth / choices.length < 92 * scale;
            final options = [
              for (final choice in choices)
                _Option(
                  label: choice.label,
                  icon: choice.icon,
                  stacked: stacked,
                  selected: choice.value == selected,
                  onTap: () => onSelected(choice.value),
                ),
            ];
            return stacked
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: options,
                  )
                : IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final option in options) Expanded(child: option),
                      ],
                    ),
                  );
          },
        ),
      ),
    );
  }
}

class _Option extends StatelessWidget {
  const _Option({
    required this.label,
    required this.icon,
    required this.stacked,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData? icon;
  final bool stacked;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final radius = BorderRadius.circular(AppRadius.small);
    final icon = this.icon;
    final text = Text(
      label,
      textAlign: stacked ? TextAlign.start : TextAlign.center,
      style: Theme.of(context).textTheme.labelLarge?.copyWith(
        color: selected ? colors.gold : colors.textSecondary,
        fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
      ),
    );
    final mark = icon == null
        ? null
        : Icon(
            icon,
            size: AppIconSize.inline,
            color: selected ? colors.gold : colors.textSecondary,
          );
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: AnimatedContainer(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : AppMotion.standard,
            curve: AppMotion.curve,
            constraints: const BoxConstraints(
              minHeight: AppSpacing.minTouchTarget,
            ),
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: 8,
              vertical: 8,
            ),
            decoration: BoxDecoration(
              color: selected ? colors.gold.withValues(alpha: 0.12) : null,
              // The edge tells the selection apart without color too.
              border: Border.all(
                color: selected ? colors.gold : const Color(0x00000000),
              ),
              borderRadius: radius,
            ),
            child: stacked
                ? Row(
                    children: [
                      if (mark != null) ...[mark, const SizedBox(width: 12)],
                      Expanded(child: text),
                      if (selected)
                        Icon(
                          AppIcons.check,
                          size: AppIconSize.inline,
                          color: colors.gold,
                        ),
                    ],
                  )
                : Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (mark != null) ...[mark, const SizedBox(height: 4)],
                      text,
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}
