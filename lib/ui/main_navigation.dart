import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mind_flow/theme/app_theme.dart';
import 'package:mind_flow/theme/theme_provider.dart';

class MainNavigation extends StatelessWidget {
  final StatefulNavigationShell navigationShell;

  const MainNavigation({
    super.key,
    required this.navigationShell,
  });

  void _onTap(int index) {
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      drawer: const _SettingsDrawer(),
      body: navigationShell,
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(color: theme.colorScheme.outline),
          ),
        ),
        child: BottomNavigationBar(
          currentIndex: navigationShell.currentIndex,
          onTap: _onTap,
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
          selectedLabelStyle: const TextStyle(
              fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 1.2),
          unselectedLabelStyle: const TextStyle(
              fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 1.2),
        ),
      ),
    );
  }
}

class _SettingsDrawer extends ConsumerWidget {
  const _SettingsDrawer();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Drawer(
      backgroundColor: theme.scaffoldBackgroundColor,
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(24.0),
              child: Row(
                children: [
                  const Icon(Icons.settings, color: AppTheme.primary),
                  const SizedBox(width: 12),
                  Text(
                    'SETTINGS',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontSize: 18,
                      letterSpacing: 2,
                    ),
                  ),
                ],
              ),
            ),
            Divider(color: theme.colorScheme.outline),

            // Quick theme toggle
            ListTile(
              leading: Icon(
                isDark ? Icons.dark_mode : Icons.light_mode,
                color: AppTheme.primary,
              ),
              title: Text(
                'Appearance',
                style: TextStyle(color: theme.colorScheme.onSurface),
              ),
              subtitle: Text(
                isDark ? 'Dark Mode' : 'Light Mode',
                style: TextStyle(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.5)),
              ),
              trailing: Switch(
                value: isDark,
                onChanged: (val) {
                  ref.read(themeModeProvider.notifier).state =
                      val ? ThemeMode.dark : ThemeMode.light;
                },
                activeThumbColor: AppTheme.primary,
              ),
            ),

            ListTile(
              leading: Icon(Icons.security,
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.7)),
              title: Text('Security & Privacy',
                  style: TextStyle(color: theme.colorScheme.onSurface)),
              onTap: () {},
            ),

            ListTile(
              leading: Icon(Icons.storage,
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.7)),
              title: Text('Data & Export',
                  style: TextStyle(color: theme.colorScheme.onSurface)),
              onTap: () {},
            ),

            const Divider(),

            ListTile(
              leading: Icon(Icons.settings_outlined,
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.7)),
              title: Text('All Settings',
                  style: TextStyle(color: theme.colorScheme.onSurface)),
              trailing: Icon(Icons.chevron_right,
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.3)),
              onTap: () {
                Navigator.pop(context); // Close drawer
                context.push('/settings');
              },
            ),

            const Spacer(),

            Padding(
              padding: const EdgeInsets.all(24.0),
              child: Text(
                'MINDFLOW v1.0.0\nLocal AI: Qwen 3.5 0.8B',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.4),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
