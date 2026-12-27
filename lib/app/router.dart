import 'package:adhkari/app/app_shell.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/features/home/home_screen.dart';
import 'package:adhkari/features/library/library_screen.dart';
import 'package:adhkari/features/memorize/memorize_screen.dart';
import 'package:adhkari/features/settings/settings_screen.dart';
import 'package:adhkari/features/tasbih/tasbih_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

abstract final class AppRoutes {
  static const home = '/';
  static const library = '/library';
  static const memorize = '/memorize';
  static const tasbih = '/tasbih';
  static const settings = '/settings';
}

final routerProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => AppShell(shell: shell),
        branches: [
          _branch(AppRoutes.home, const HomeScreen()),
          _branch(AppRoutes.library, const LibraryScreen()),
          _branch(AppRoutes.memorize, const MemorizeScreen()),
          _branch(AppRoutes.tasbih, const TasbihScreen()),
        ],
      ),
      GoRoute(
        path: AppRoutes.settings,
        pageBuilder: (context, state) =>
            _fadePage(context, state, const SettingsScreen()),
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});

StatefulShellBranch _branch(String path, Widget screen) => StatefulShellBranch(
  routes: [GoRoute(path: path, builder: (context, state) => screen)],
);

Page<void> _fadePage(BuildContext context, GoRouterState state, Widget child) {
  final duration = MediaQuery.disableAnimationsOf(context)
      ? Duration.zero
      : AppMotion.standard;
  return CustomTransitionPage<void>(
    key: state.pageKey,
    transitionDuration: duration,
    reverseTransitionDuration: duration,
    transitionsBuilder: (context, animation, secondaryAnimation, child) =>
        FadeTransition(opacity: animation, child: child),
    child: child,
  );
}
