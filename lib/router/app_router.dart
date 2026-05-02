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
    GoRoute(
      path: '/inbox',
      pageBuilder: (context, state) => NoTransitionPage<void>(
        child: MainNavigation(
          currentIndex: 0,
          body: InboxScreen(
            initialNoteId: int.tryParse(
              state.uri.queryParameters['noteId'] ?? '',
            ),
            initialNoteRevision: int.tryParse(
              state.uri.queryParameters['noteRevision'] ?? '',
            ),
          ),
        ),
      ),
    ),
    GoRoute(
      path: '/tasks',
      pageBuilder: (context, state) => const NoTransitionPage<void>(
        child: MainNavigation(
          currentIndex: 1,
          body: TasksScreen(),
        ),
      ),
    ),
    GoRoute(
      path: '/notes',
      pageBuilder: (context, state) => const NoTransitionPage<void>(
        child: MainNavigation(
          currentIndex: 2,
          body: NotesScreen(),
        ),
      ),
    ),
    GoRoute(
      path: '/routine',
      pageBuilder: (context, state) => const NoTransitionPage<void>(
        child: MainNavigation(
          currentIndex: 3,
          body: RoutineScreen(),
        ),
      ),
    ),
    GoRoute(
      path: '/stats',
      pageBuilder: (context, state) => const NoTransitionPage<void>(
        child: MainNavigation(
          currentIndex: 4,
          body: StatsScreen(),
        ),
      ),
    ),
  ],
);
