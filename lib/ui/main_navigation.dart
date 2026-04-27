import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mind_flow/ai/application/ai_chat_service.dart';
import 'package:mind_flow/ai/application/ai_runtime_manager.dart';
import 'package:mind_flow/theme/app_theme.dart';
import 'package:mind_flow/theme/theme_provider.dart';
import 'package:mind_flow/ui/components/app_icon_action_button.dart';
import 'package:mind_flow/ui/screens/inbox_screen.dart';
import 'package:mind_flow/ui/screens/trash_screen.dart';
import 'package:mind_flow/ui/widgets/label_management_dialog.dart';

const _panelLogoAsset = 'assets/logo/qto_logo_icon_square.png';

class MainNavigation extends ConsumerWidget {
  const MainNavigation({
    super.key,
    required this.navigationShell,
  });

  final StatefulNavigationShell navigationShell;

  Future<void> _onTap(BuildContext context, WidgetRef ref, int index) async {
    if (index != navigationShell.currentIndex &&
        ref.read(aiChatSheetOpenProvider)) {
      await Navigator.of(context, rootNavigator: true).maybePop();
      ref.read(aiChatSheetOpenProvider.notifier).state = false;
    }
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final pendingCount = ref.watch(pendingSuggestionsProvider).maybeWhen(
          data: (items) => items.length,
          orElse: () => 0,
        );

    return Scaffold(
      endDrawer: const _SettingsPanel(),
      body: navigationShell,
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: theme.bottomNavigationBarTheme.backgroundColor,
          border: Border(
            top: BorderSide(
              color: AppTheme.borderColorFor(context, opacity: 0.92),
            ),
          ),
        ),
        child: BottomNavigationBar(
          currentIndex: navigationShell.currentIndex,
          onTap: (index) => _onTap(context, ref, index),
          items: [
            BottomNavigationBarItem(
              icon: _InboxNavIcon(
                active: false,
                pendingCount: pendingCount,
              ),
              activeIcon: _InboxNavIcon(
                active: true,
                pendingCount: pendingCount,
              ),
              label: 'INBOX',
            ),
            const BottomNavigationBarItem(
              icon: Icon(Icons.check_circle_outline),
              activeIcon: Icon(Icons.check_circle),
              label: 'TASKS',
            ),
            const BottomNavigationBarItem(
              icon: Icon(Icons.note_alt_outlined),
              activeIcon: Icon(Icons.note_alt),
              label: 'NOTES',
            ),
            const BottomNavigationBarItem(
              icon: Icon(Icons.schedule_outlined),
              activeIcon: Icon(Icons.schedule),
              label: 'ROUTINE',
            ),
            const BottomNavigationBarItem(
              icon: Icon(Icons.insights_outlined),
              activeIcon: Icon(Icons.insights),
              label: 'STATS',
            ),
          ],
          selectedLabelStyle: const TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.2,
          ),
          unselectedLabelStyle: const TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.2,
          ),
        ),
      ),
    );
  }
}

class _InboxNavIcon extends StatelessWidget {
  const _InboxNavIcon({
    required this.active,
    required this.pendingCount,
  });

  final bool active;
  final int pendingCount;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Icon(active ? Icons.auto_awesome : Icons.auto_awesome_outlined),
        if (pendingCount > 0)
          Positioned(
            right: -8,
            top: -4,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              decoration: BoxDecoration(
                color: AppTheme.primary,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                pendingCount > 99 ? '99+' : '$pendingCount',
                style: const TextStyle(
                  color: Colors.black,
                  fontSize: 9,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _SettingsPanel extends ConsumerWidget {
  const _SettingsPanel();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final currentAiModelLabel = ref.watch(currentAiModelLabelProvider);

    return Drawer(
      width: 320,
      backgroundColor: AppTheme.panelSurfaceColor(context),
      child: SafeArea(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 12),
              child: Row(
                children: [
                  SizedBox(
                    width: 63,
                    height: 63,
                    child: Image.asset(
                      _panelLogoAsset,
                      fit: BoxFit.contain,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'QtO',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          'App panel',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: AppTheme.mutedTextColor(
                              context,
                              opacity: 0.82,
                            ),
                            letterSpacing: 0.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                  AppIconActionButton(
                    onTap: () => Navigator.pop(context),
                    icon: Icons.close_rounded,
                  ),
                ],
              ),
            ),
            Divider(color: AppTheme.borderColorFor(context, opacity: 0.86)),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Column(
                children: [
                  _PanelTile(
                    icon: isDark ? Icons.dark_mode : Icons.light_mode,
                    title: 'Appearance',
                    subtitle: isDark ? 'Dark mode' : 'Light mode',
                    trailing: Switch(
                      value: isDark,
                      onChanged: (value) {
                        ref.read(themeModeProvider.notifier).state =
                            value ? ThemeMode.dark : ThemeMode.light;
                      },
                      activeThumbColor: AppTheme.primary,
                    ),
                  ),
                  _PanelTile(
                    icon: Icons.label_outline_rounded,
                    title: 'Labels',
                    subtitle: 'Manage & filter',
                    onTap: () => _showDialogFromPanel(
                      context,
                      const LabelManagementDialog.manage(),
                    ),
                  ),
                  _PanelTile(
                    icon: Icons.delete_outline_rounded,
                    title: 'Trash',
                    subtitle: 'Deleted notes',
                    onTap: () => _showDialogFromPanel(
                      context,
                      const TrashNotesDialog(),
                    ),
                  ),
                  _PanelTile(
                    icon: Icons.archive_outlined,
                    title: 'Archive',
                    subtitle: 'Archived notes',
                    onTap: () => _showDialogFromPanel(
                      context,
                      const ArchiveNotesDialog(),
                    ),
                  ),
                  const _PanelTile(
                    icon: Icons.security_outlined,
                    title: 'Security & Privacy',
                    subtitle: 'Protected on-device',
                  ),
                  const _PanelTile(
                    icon: Icons.storage_outlined,
                    title: 'Data & Export',
                    subtitle: 'Backups and cleanup',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Divider(color: AppTheme.borderColorFor(context, opacity: 0.86)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: _PanelTile(
                icon: Icons.settings_outlined,
                title: 'All Settings',
                onTap: () {
                  Navigator.pop(context);
                  context.push('/settings');
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'QTO v1.0.0\nLocal AI: $currentAiModelLabel',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: AppTheme.mutedTextColor(context, opacity: 0.8),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showDialogFromPanel(BuildContext context, Widget child) {
    final rootNavigator = Navigator.of(context, rootNavigator: true);
    Navigator.pop(context);
    unawaited(
      showDialog<void>(
        context: rootNavigator.context,
        builder: (_) => child,
      ),
    );
  }
}

class _PanelTile extends StatelessWidget {
  const _PanelTile({
    required this.icon,
    required this.title,
    this.subtitle,
    this.onTap,
    this.trailing,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 6),
          padding: const EdgeInsets.all(AppTheme.spaceSm),
          decoration: BoxDecoration(
            color: AppTheme.softSurfaceColor(context),
            borderRadius: BorderRadius.circular(AppTheme.radiusLg),
            border: Border.all(
              color: AppTheme.borderColorFor(context, opacity: 0.9),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppTheme.cardSurfaceColor(context),
                  borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                ),
                child: Icon(
                  icon,
                  color: AppTheme.mutedTextColor(context, opacity: 0.94),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: theme.colorScheme.onSurface,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color:
                              AppTheme.mutedTextColor(context, opacity: 0.86),
                          letterSpacing: 0.4,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              trailing ??
                  Icon(
                    Icons.chevron_right_rounded,
                    color: AppTheme.mutedTextColor(context, opacity: 0.8),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}
