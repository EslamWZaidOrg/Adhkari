import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/library_cache.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// In the settings: how much of the library the phone keeps, and a way to
/// clear it.
class LibraryStorageRow extends ConsumerStatefulWidget {
  const LibraryStorageRow({this.showIcon = true, super.key});

  final bool showIcon;

  @override
  ConsumerState<LibraryStorageRow> createState() => _LibraryStorageRowState();
}

class _LibraryStorageRowState extends ConsumerState<LibraryStorageRow> {
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final cache = ref.watch(libraryCacheProvider).value;
    // Rounded up, so that something never reads as nothing.
    final megabytes = ((cache?.size ?? 0) / (1024 * 1024)).ceil();
    return ListGroup(
      children: [
        NavRow(
          icon: widget.showIcon ? AppIcons.trash : null,
          title: l10n.olibClear,
          subtitle: l10n.olibClearSize(settings.number(megabytes)),
          onTap: cache == null
              ? null
              : () {
                  cache.clear();
                  setState(() {});
                  ScaffoldMessenger.of(context)
                      .showSnackBar(SnackBar(content: Text(l10n.olibCleared)));
                },
        ),
      ],
    );
  }
}
