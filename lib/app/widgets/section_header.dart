import 'package:adhkari/app/tokens.dart';
import 'package:material_ui/material_ui.dart';

/// The title of a section, with an optional action at its end.
class SectionHeader extends StatelessWidget {
  const SectionHeader(this.text, {this.trailing, super.key});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final trailing = this.trailing;
    final title = Semantics(
      header: true,
      child: Text(text, style: Theme.of(context).textTheme.titleMedium),
    );
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 32),
      child: trailing == null
          ? Align(
              alignment: AlignmentDirectional.centerStart,
              heightFactor: 1,
              child: title,
            )
          // The action moves to its own line when both do not fit.
          : SizedBox(
              width: double.infinity,
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: AppSpacing.unit,
                children: [title, trailing],
              ),
            ),
    );
  }
}
