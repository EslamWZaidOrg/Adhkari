import 'package:material_ui/material_ui.dart';

/// Whether the text is so large that rows of small items have to stack.
bool hasLargeText(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(14) > 14 * 1.3;
