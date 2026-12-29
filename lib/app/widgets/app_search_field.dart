import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:material_ui/material_ui.dart';

/// A rounded search input with a button that clears it.
class AppSearchField extends StatelessWidget {
  const AppSearchField({
    required this.controller,
    required this.hint,
    required this.clearTooltip,
    this.onChanged,
    super.key,
  });

  final TextEditingController controller;
  final String hint;

  /// Called on typing, and with an empty text on clearing.
  final ValueChanged<String>? onChanged;
  final String clearTooltip;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: controller,
      builder: (context, value, _) => TextField(
        controller: controller,
        onChanged: onChanged,
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          hintText: hint,
          hintMaxLines: 1,
          prefixIcon: const Icon(AppIcons.search, size: AppIconSize.inline),
          suffixIcon: value.text.isEmpty
              ? null
              : IconButton(
                  tooltip: clearTooltip,
                  icon: const Icon(AppIcons.close, size: AppIconSize.inline),
                  onPressed: () {
                    controller.clear();
                    onChanged?.call('');
                  },
                ),
        ),
      ),
    );
  }
}
