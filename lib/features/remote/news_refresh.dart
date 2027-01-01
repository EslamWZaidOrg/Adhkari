/// What the owner publishes shows at once: asked for at every start and return,
/// when the home screen is pulled down and when a push arrives. Messages, the
/// switches, the library and the most shared all come along.
library;

import 'package:adhkari/core/library_api.dart';
import 'package:adhkari/features/online_library/library_state.dart';
import 'package:adhkari/features/remote/remote_app.dart';
import 'package:adhkari/features/remote/remote_state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// [force] asks although a minute has not passed. Never throws.
Future<void> refreshNews(WidgetRef ref, {bool force = false}) async {
  final remote = ref.read(remoteAppProvider.notifier);
  final home = ref.read(libraryHomeProvider.notifier);
  final stale = ref.read(libraryStaleProvider.notifier);
  final hasLibrary = ref.read(libraryBaseProvider) != null;
  final container = ProviderScope.containerOf(ref.context, listen: false);
  await remote.refresh(force: force);
  if (!hasLibrary ||
      !container.read(remoteSwitchProvider(RemoteFeature.library)).on) {
    return;
  }
  if (force) stale.mark();
  await home.check(force: force);
}

/// The safe area of the home screen, which can be pulled down for news.
class PullForNews extends ConsumerWidget {
  const PullForNews({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) => SafeArea(
    bottom: false,
    child: RefreshIndicator(
      onRefresh: () => refreshNews(ref, force: true),
      child: child,
    ),
  );
}
