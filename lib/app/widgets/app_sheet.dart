import 'dart:async';

import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// The one way to open a bottom sheet: with a handle to drag it down and, for
/// who does not know that, a button to close it.
Future<T?> showAppSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool useRootNavigator = false,
}) => showModalBottomSheet<T>(
  context: context,
  useRootNavigator: useRootNavigator,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const _SheetTop(),
      Flexible(child: Builder(builder: builder)),
    ],
  ),
);

class _SheetTop extends StatelessWidget {
  const _SheetTop();

  @override
  Widget build(BuildContext context) => SizedBox(
    height: AppSpacing.minTouchTarget,
    child: Stack(
      alignment: Alignment.center,
      children: [
        ExcludeSemantics(
          child: Container(
            width: 32,
            height: 4,
            decoration: BoxDecoration(
              color: context.colors.textMuted,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ),
        PositionedDirectional(
          end: AppSpacing.unit,
          child: IconButton(
            tooltip: AppLocalizations.of(context).close,
            icon: const Icon(AppIcons.close, size: AppIconSize.inline),
            onPressed: () => unawaited(Navigator.maybePop(context)),
          ),
        ),
      ],
    ),
  );
}
