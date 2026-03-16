import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mind_flow/theme/app_theme.dart';
import 'package:mind_flow/ui/screens/notes_screen.dart';

// Current active tab provider
final navigationIndexProvider = StateProvider<int>((ref) => 2); // Default to Notes (index 2)

class MainNavigation extends ConsumerWidget {
  const MainNavigation({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final index = ref.watch(navigationIndexProvider);

    return Scaffold(
      drawer: const _SettingsDrawer(),
      body: IndexedStack(
        index: index,
        children: const [
          _PlaceholderScreen(title: 'AI Inbox'),
          _PlaceholderScreen(title: 'Tasks'),
          NotesScreen(),
          _PlaceholderScreen(title: 'Routine'),
          _PlaceholderScreen(title: 'Statistics'),
        ],
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: Color(0xFF1E293B))),
        ),
        child: BottomNavigationBar(
          currentIndex: index,
          onTap: (val) => ref.read(navigationIndexProvider.notifier).state = val,
          items: const [
            BottomNavigationBarItem(
              icon: Icon(Icons.auto_awesome_outlined),
              activeIcon: Icon(Icons.auto_awesome),
              label: 'INBOX',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.check_circle_outline),
              activeIcon: Icon(Icons.check_circle),
              label: 'TASKS',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.note_alt_outlined),
              activeIcon: Icon(Icons.note_alt),
              label: 'NOTES',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.schedule_outlined),
              activeIcon: Icon(Icons.schedule),
              label: 'ROUTINE',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.insights_outlined),
              activeIcon: Icon(Icons.insights),
              label: 'STATS',
            ),
          ],
          selectedLabelStyle: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 1.2),
          unselectedLabelStyle: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 1.2),
        ),
      ),
    );
  }
}

class _PlaceholderScreen extends StatelessWidget {
  final String title;
  const _PlaceholderScreen({required this.title});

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

class _SettingsDrawer extends StatelessWidget {
  const _SettingsDrawer();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    
    return Drawer(
      backgroundColor: AppTheme.background,
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(24.0),
              child: Row(
                children: [
                  const Icon(Icons.settings, color: AppTheme.primary),
                  const SizedBox(width: 12),
                  Text('SETTINGS', style: theme.textTheme.titleLarge?.copyWith(fontSize: 18, letterSpacing: 2)),
                ],
              ),
            ),
            const Divider(color: AppTheme.border),
            ListTile(
              leading: const Icon(Icons.dark_mode, color: Colors.white70),
              title: const Text('Appearance'),
              subtitle: const Text('Dark Mode (Master)'),
              onTap: () {},
            ),
            ListTile(
              leading: const Icon(Icons.security, color: Colors.white70),
              title: const Text('Security & Privacy'),
              onTap: () {},
            ),
            ListTile(
              leading: const Icon(Icons.storage, color: Colors.white70),
              title: const Text('Data & Export'),
              onTap: () {},
            ),
            const Spacer(),
            Padding(
              padding: const EdgeInsets.all(24.0),
              child: Text(
                'MINDFLOW v1.0.0-ALPHA\nLocal AI: Qwen 3.5 0.8B',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(color: Colors.white24),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
