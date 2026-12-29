import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// One section of the notification center as one card: its switch with a short
/// summary, and its details once it is on and opened.
class ReminderSection extends StatelessWidget {
  const ReminderSection({
    required this.icon,
    required this.title,
    required this.summary,
    required this.value,
    required this.onChanged,
    required this.open,
    required this.onOpen,
    required this.details,
    super.key,
  });

  final IconData icon;
  final String title;
  final String summary;
  final bool value;
  final ValueChanged<bool> onChanged;

  /// Whether the details are shown, while the section is on. Kept by the
  /// screen, so that scrolling does not close them.
  final bool open;
  final ValueChanged<bool> onOpen;
  final List<Widget> details;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final colors = context.colors;
    return ListGroup(
      children: [
        SwitchListTile(
          contentPadding: const EdgeInsetsDirectional.symmetric(
            horizontal: 16,
            vertical: 6,
          ),
          secondary: showsReminderIcons(context)
              ? IconTile(icon, selected: value, size: 40)
              : null,
          title: Text(title, style: theme.titleMedium),
          subtitle: Text(summary),
          value: value,
          onChanged: (on) {
            // What was just turned on is shown, to be adjusted.
            if (on) onOpen(true);
            onChanged(on);
          },
        ),
        if (value)
          Semantics(
            container: true,
            button: true,
            expanded: open,
            child: InkWell(
              onTap: () => onOpen(!open),
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: AppSpacing.minTouchTarget,
                ),
                child: Padding(
                  padding: const EdgeInsetsDirectional.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          open ? l10n.hideDetails : l10n.showDetails,
                          style: theme.labelLarge?.copyWith(color: colors.gold),
                        ),
                      ),
                      Icon(
                        open ? AppIcons.collapse : AppIcons.expand,
                        size: AppIconSize.inline,
                        color: colors.gold,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        if (value && open) ...details,
      ],
    );
  }
}

/// The icons of the switches give their room to the text on a narrow phone
/// with large text.
bool showsReminderIcons(BuildContext context) =>
    MediaQuery.sizeOf(context).width >= 360 ||
    MediaQuery.textScalerOf(context).scale(14) / 14 <= 1.3;

/// A quiet explanation at the end of the details of a section.
class ReminderNote extends StatelessWidget {
  const ReminderNote(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.all(16),
    child: Text(text, style: Theme.of(context).textTheme.bodySmall),
  );
}
