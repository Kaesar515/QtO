import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:mind_flow/ui/main_navigation.dart';
import 'package:mind_flow/ui/screens/notes_screen.dart';
import 'package:mind_flow/ui/screens/tasks_screen.dart';
import 'package:mind_flow/ui/screens/routine_screen.dart';
import 'package:mind_flow/ui/screens/stats_screen.dart';
import 'package:mind_flow/ui/screens/inbox_screen.dart';
import 'package:mind_flow/ui/screens/ai_settings_screen.dart';
import 'package:mind_flow/ui/screens/settings_screen.dart';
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
final shellNavigatorKeyInbox =
    GlobalKey<NavigatorState>(debugLabel: 'shellInbox');
final shellNavigatorKeyTasks =
    GlobalKey<NavigatorState>(debugLabel: 'shellTasks');
final shellNavigatorKeyNotes =
    GlobalKey<NavigatorState>(debugLabel: 'shellNotes');
final shellNavigatorKeyRoutine =
    GlobalKey<NavigatorState>(debugLabel: 'shellRoutine');
final shellNavigatorKeyStats =
    GlobalKey<NavigatorState>(debugLabel: 'shellStats');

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
      path: '/trash',
      parentNavigatorKey: rootNavigatorKey,
      builder: (context, state) => const TrashScreen(),
    ),
    StatefulShellRoute.indexedStack(
      builder: (context, state, navigationShell) {
        return MainNavigation(navigationShell: navigationShell);
      },
      branches: [
        StatefulShellBranch(
          navigatorKey: shellNavigatorKeyInbox,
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
          navigatorKey: shellNavigatorKeyTasks,
          routes: [
            GoRoute(
              path: '/tasks',
              builder: (context, state) => const TasksScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          navigatorKey: shellNavigatorKeyNotes,
          routes: [
            GoRoute(
              path: '/notes',
              builder: (context, state) => const NotesScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          navigatorKey: shellNavigatorKeyRoutine,
          routes: [
            GoRoute(
              path: '/routine',
              builder: (context, state) => const RoutineScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          navigatorKey: shellNavigatorKeyStats,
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
