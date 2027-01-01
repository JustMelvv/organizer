import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/archive/archive_screen.dart';
import '../features/goals/presentation/goals_screen.dart';
import '../features/habits/presentation/habits_screen.dart';
import '../features/settings/settings_screen.dart';
import '../features/tasks/presentation/tasks_screen.dart';
import '../features/today/today_screen.dart';
import 'shell/app_shell.dart';
import 'state/ui_prefs_provider.dart';

bool _isRetiredRoute(String path) {
  return path == '/health' ||
      path.startsWith('/health/') ||
      path == '/daily-note' ||
      path.startsWith('/daily-note/') ||
      path == '/daily_note' ||
      path.startsWith('/daily_note/') ||
      path == '/note' ||
      path.startsWith('/note/') ||
      path == '/notes' ||
      path.startsWith('/notes/');
}

/// Builds a [GoRouter] instance using [StatefulShellRoute.indexedStack].
///
/// Branch map:
/// 0 = Today, 1 = Tasks, 2 = Habits, 3 = Settings, 4 = Goals, 5 = Archive.
GoRouter createAppRouter({String initialLocation = '/today'}) {
  final safeInitialLocation =
      _isRetiredRoute(initialLocation) ? '/today' : initialLocation;
  return GoRouter(
    initialLocation: safeInitialLocation,
    redirect: (BuildContext context, GoRouterState state) {
      if (_isRetiredRoute(state.uri.path)) {
        return '/today';
      }
      return null;
    },
    routes: <RouteBase>[
      StatefulShellRoute.indexedStack(
        builder: (
          BuildContext context,
          GoRouterState state,
          StatefulNavigationShell navigationShell,
        ) {
          return AppShell(navigationShell: navigationShell);
        },
        branches: <StatefulShellBranch>[
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/today',
                builder: (context, state) => const TodayScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/tasks',
                builder: (context, state) => const TasksScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/habits',
                builder: (context, state) => const HabitsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/settings',
                builder: (context, state) => const SettingsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/goals',
                builder: (context, state) => const GoalsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/archive',
                builder: (context, state) => const ArchiveScreen(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
}

final appRouterProvider = Provider<GoRouter>((ref) {
  final initialRoute = ref.read(initialUiPrefsProvider).initialRoutePath;
  final router = createAppRouter(initialLocation: initialRoute);
  ref.onDispose(router.dispose);
  return router;
});
