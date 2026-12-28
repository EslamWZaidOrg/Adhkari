import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/core/arabic_text.dart';
import 'package:material_ui/material_ui.dart';

/// When the dhikr is said, as a small quiet heading over its text.
class OccasionHeading extends StatelessWidget {
  const OccasionHeading(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: AppSpacing.unit * 2),
      child: Semantics(
        header: true,
        child: Text(
          text,
          textAlign: TextAlign.center,
          textDirection: isArabic(text) ? TextDirection.rtl : TextDirection.ltr,
          style: Theme.of(context).textTheme.labelLarge
              ?.copyWith(color: context.colors.gold, height: 1.6),
        ),
      ),
    );
  }
}
