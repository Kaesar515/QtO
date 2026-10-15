import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:mind_flow/ui/screens/ai_settings_screen.dart';
import 'package:mind_flow/ui/screens/inbox_screen.dart';
import 'package:mind_flow/ui/main_navigation.dart';
import 'package:mind_flow/ui/screens/notes_screen.dart';
import 'package:mind_flow/ui/screens/routine_screen.dart';
import 'package:mind_flow/ui/screens/settings_screen.dart';
import 'package:mind_flow/ui/screens/stats_screen.dart';
import 'package:mind_flow/ui/screens/tasks_screen.dart';
import 'package:mind_flow/ui/screens/thermal_safety_settings_screen.dart';
import 'package:mind_flow/ui/screens/trash_screen.dart';

// Placeholder screens for routes not yet implemented
class PlaceholderScreen extends StatelessWidget {
  final String title;
  const PlaceholderScreen({super.key, required this.title});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text(
        title,
        style: Theme.of(context).textTheme.displayLarge,
      ),
    );
  }
}

final rootNavigatorKey = GlobalKey<NavigatorState>();

final appRouter = GoRouter(
  navigatorKey: rootNavigatorKey,
  initialLocation: '/notes', // Notes is the default/home
  routes: [
    // Settings — full screen, outside the shell (no bottom nav)
    GoRoute(
      path: '/settings',
      parentNavigatorKey: rootNavigatorKey,
      builder: (context, state) => const SettingsScreen(),
    ),
      GoRoute(
        path: '/settings/ai',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const AiSettingsScreen(),
      ),
      GoRoute(
        path: '/settings/thermal',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const ThermalSafetySettingsScreen(),
      ),
    GoRoute(
      path: '/trash',
      parentNavigatorKey: rootNavigatorKey,
      builder: (context, state) => const TrashScreen(),
    ),
    StatefulShellRoute.indexedStack(
      builder: (context, state, navigationShell) => MainNavigation(
        navigationShell: navigationShell,
      ),
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/inbox',
              builder: (context, state) => InboxScreen(
                initialNoteId: int.tryParse(
                  state.uri.queryParameters['noteId'] ?? '',
                ),
                initialNoteRevision: int.tryParse(
                  state.uri.queryParameters['noteRevision'] ?? '',
                ),
              ),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/tasks',
              builder: (context, state) => TasksScreen(initialTaskId: int.tryParse(state.uri.queryParameters['taskId'] ?? ''), reminderRequest: state.uri.queryParameters['reminder']),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/notes',
              builder: (context, state) => const NotesScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/routine',
              builder: (context, state) => RoutineScreen(initialRoutineId: int.tryParse(state.uri.queryParameters['routineId'] ?? ''), reminderRequest: state.uri.queryParameters['reminder']),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/stats',
              builder: (context, state) => const StatsScreen(),
            ),
          ],
        ),
      ],
    ),
  ],
);
