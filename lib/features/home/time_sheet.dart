import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/core/wird_planner.dart';
import 'package:adhkari/features/session/session_controller.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

Future<void> showTimeSheet(BuildContext context, WirdKind kind) =>
    showModalBottomSheet<void>(
      context: context,
      // Above the bottom dock.
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => _TimeSheet(kind),
    );

class _TimeSheet extends ConsumerWidget {
  const _TimeSheet(this.kind);

  final WirdKind kind;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final wird = ref.watch(contentProvider).of(kind);
    // Keeps the session alive while the choice is being saved.
    ref.watch(sessionProvider(kind));

    Widget option(String title, int? minutes) {
      final pace = settings.secondsPerWord;
      final chosen = minutes == null
          ? wird
          : selectForTime(wird, Duration(minutes: minutes), pace);
      final time = (totalReadingTime(chosen, pace).inSeconds / 60).ceil();
      return ListTile(
        title: Text(title),
        subtitle: Text(
          l10n.selectionSize(
            settings.number(chosen.length),
            settings.number(time),
          ),
        ),
        trailing: const Icon(AppIcons.next),
        onTap: () async {
          final router = GoRouter.of(context);
          final navigator = Navigator.of(context);
          await ref.read(sessionProvider(kind).future);
          await ref.read(sessionProvider(kind).notifier).limitTo(minutes);
          navigator.pop();
          await router.push(AppRoutes.session(kind));
        },
      );
    }

    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: AppSpacing.screenMargin,
            ),
            child: Text(
              l10n.timeQuestion,
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
          option(l10n.minutesOption(settings.number(3)), 3),
          option(l10n.minutesOption(settings.number(7)), 7),
          option(l10n.fullWird, null),
          Padding(
            padding: const EdgeInsetsDirectional.all(AppSpacing.screenMargin),
            child: Text(l10n.timeNote),
          ),
        ],
      ),
    );
  }
}
