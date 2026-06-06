import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mind_flow/l10n/app_l10n.dart';
import 'package:mind_flow/ai/application/ai_chat_service.dart';
import 'package:mind_flow/ai/application/ai_runtime_manager.dart';
import 'package:mind_flow/database/trash_repository.dart';
import 'package:mind_flow/diagnostics/app_diagnostics.dart';
import 'package:mind_flow/diagnostics/ui_performance_diagnostics_flag.dart';
import 'package:mind_flow/theme/app_theme.dart';
import 'package:mind_flow/theme/theme_provider.dart';
import 'package:mind_flow/ui/components/app_icon_action_button.dart';
import 'package:mind_flow/ui/layout/app_breakpoints.dart';
import 'package:mind_flow/ui/main_navigation_performance_probe.dart';
import 'package:mind_flow/ui/screens/inbox_screen.dart';
import 'package:mind_flow/ui/screens/notes_screen_performance_probe.dart';
import 'package:mind_flow/ui/state/app_shell_controller.dart';
import 'package:mind_flow/ui/screens/trash_screen.dart';
import 'package:mind_flow/ui/widgets/label_management_dialog.dart';
import 'package:mind_flow/ui/widgets/data_export_dialog.dart';

const _panelLogoAsset = 'assets/logo/qto_logo_icon_transparent.png';

class MainNavigation extends ConsumerStatefulWidget {
  const MainNavigation({
    super.key,
    required this.navigationShell,
  });

  final StatefulNavigationShell navigationShell;

  @override
  ConsumerState<MainNavigation> createState() => _MainNavigationState();
}

class _MainNavigationState extends ConsumerState<MainNavigation> {
  static const Duration _bottomBarDiagnosticsWindow = Duration(seconds: 2);
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  DateTime? _bottomBarDiagnosticsStartedAt;
  String? _bottomBarInteraction;
  int _shellBuildCount = 0;
  int _inboxNavBuildCount = 0;
  int _inboxBadgeBuildCount = 0;
  int _inboxBadgeVisibleBuildCount = 0;
  int _currentPendingCount = 0;
  int? _lastPendingCount;
  final ShellNavFrameStats _bottomBarFrameStats = ShellNavFrameStats();
  late final NotesFrameSampler _frameSampler;
  late final bool _diagnosticsEnabled;
  Timer? _bottomBarDiagnosticsTimer;
  bool _drawerOpen = false;
  bool _endDrawerOpen = false;

  void _openDrawer() {
    final state = _scaffoldKey.currentState;
    if (state != null && state.hasEndDrawer) {
      state.openEndDrawer();
    }
  }

  void _closeDrawer() {
    final state = _scaffoldKey.currentState;
    if (state == null) {
      return;
    }
    if (state.isEndDrawerOpen) {
      state.closeEndDrawer();
      return;
    }
    if (state.isDrawerOpen) {
      state.closeDrawer();
    }
  }

  @override
  void initState() {
    super.initState();
    _diagnosticsEnabled = ref.read(uiPerformanceDiagnosticsEnabledProvider);
    _frameSampler = ref.read(shellNavFrameSamplerProvider);
    if (_diagnosticsEnabled) {
      _frameSampler.addListener(_handleFrameSamples);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_purgeExpiredTrash());
    });
    registerAppShellCallbacks(
      open: _openDrawer,
      close: _closeDrawer,
    );
  }

  @override
  void dispose() {
    _bottomBarDiagnosticsTimer?.cancel();
    if (_diagnosticsEnabled) {
      _frameSampler.removeListener(_handleFrameSamples);
    }
    unregisterAppShellCallbacks(
      open: _openDrawer,
      close: _closeDrawer,
    );
    super.dispose();
  }

  Future<void> _onTap(BuildContext context, WidgetRef ref, int index) async {
    FocusManager.instance.primaryFocus?.unfocus();
    _startBottomBarDiagnosticsWindow(
      'tab_switch_${widget.navigationShell.currentIndex}_to_$index',
    );
    if (index != widget.navigationShell.currentIndex &&
        ref.read(aiChatSheetOpenProvider)) {
      await Navigator.of(context, rootNavigator: true).maybePop();
      ref.read(aiChatSheetOpenProvider.notifier).state = false;
    }
    if (index == widget.navigationShell.currentIndex) {
      return;
    }
    widget.navigationShell.goBranch(index);
  }

  Future<void> _purgeExpiredTrash() async {
    try {
      final result = await ref.read(trashRepositoryProvider).purgeExpiredTrash();
      if (result.total == 0) {
        return;
      }
      unawaited(
        ref.read(appDiagnosticsServiceProvider).logEvent(
          scope: 'trash',
          event: 'expired_trash_purged',
          data: <String, Object?>{
            'notes': result.notes,
            'tasks': result.tasks,
            'routines': result.routines,
            'suggestions': result.suggestions,
          },
        ),
      );
    } catch (error) {
      unawaited(
        ref.read(appDiagnosticsServiceProvider).logEvent(
          scope: 'trash',
          event: 'expired_trash_purge_failed',
          data: <String, Object?>{
            'errorType': error.runtimeType.toString(),
          },
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    _recordShellBuild();
    final theme = Theme.of(context);
    final width = MediaQuery.sizeOf(context).width;
    final l10n = appL10n(context);

    return PopScope<void>(
      canPop: !(_drawerOpen || _endDrawerOpen),
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) {
          return;
        }
        final state = _scaffoldKey.currentState;
        if (state == null) {
          return;
        }
        if (state.isEndDrawerOpen) {
          state.closeEndDrawer();
          return;
        }
        if (state.isDrawerOpen) {
          state.closeDrawer();
        }
      },
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Scaffold(
          key: _scaffoldKey,
          onDrawerChanged: (isOpen) {
            if (_drawerOpen == isOpen || !mounted) {
              return;
            }
            setState(() {
              _drawerOpen = isOpen;
            });
          },
          onEndDrawerChanged: (isOpen) {
            if (_endDrawerOpen == isOpen || !mounted) {
              return;
            }
            setState(() {
              _endDrawerOpen = isOpen;
            });
          },
          endDrawer: Directionality(
            textDirection: TextDirection.ltr,
            child: _SettingsPanel(
              drawerWidth: responsiveDrawerWidth(width),
            ),
          ),
          body: SizedBox.expand(
            child: widget.navigationShell,
          ),
          bottomNavigationBar: Container(
            key: const ValueKey<String>('app-bottom-nav-container'),
            decoration: BoxDecoration(
              color: theme.bottomNavigationBarTheme.backgroundColor,
              border: Border(
                top: BorderSide(
                  color: AppTheme.borderColorFor(context, opacity: 0.92),
                ),
              ),
            ),
            child: Align(
              alignment: Alignment.center,
              heightFactor: 1,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: largeScreenNavMaxWidth,
                ),
                child: _StaticBottomNavBar(
                  key: const ValueKey<String>('app-bottom-nav-bar'),
                  currentIndex: widget.navigationShell.currentIndex,
                  onTap: (index) => _onTap(context, ref, index),
                  items: [
                    _NavItemData(
                      icon: Icons.auto_awesome_outlined,
                      selectedIcon: Icons.auto_awesome,
                      label: l10n.navInbox,
                    ),
                    _NavItemData(
                      icon: Icons.check_circle_outline,
                      selectedIcon: Icons.check_circle,
                      label: l10n.navTasks,
                    ),
                    _NavItemData(
                      icon: Icons.note_alt_outlined,
                      selectedIcon: Icons.note_alt,
                      label: l10n.navNotes,
                    ),
                    _NavItemData(
                      icon: Icons.schedule_outlined,
                      selectedIcon: Icons.schedule,
                      label: l10n.navRoutine,
                    ),
                    _NavItemData(
                      icon: Icons.insights_outlined,
                      selectedIcon: Icons.insights,
                      label: l10n.navStats,
                    ),
                  ],
                  onInboxBadgeCountObserved: _observeInboxPendingCount,
                  onInboxBadgeBuildReported: _recordInboxBadgeBuild,
                  onInboxBuildReported: _recordInboxNavBuild,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _recordShellBuild() {
    if (_bottomBarDiagnosticsStartedAt == null) {
      return;
    }
    _shellBuildCount += 1;
  }

  void _observeInboxPendingCount({
    required bool badgeVisible,
    required int pendingCount,
  }) {
    _currentPendingCount = pendingCount;
    if (_lastPendingCount == null && pendingCount > 0) {
      _startBottomBarDiagnosticsWindow('pending_badge_bootstrap_to_$pendingCount');
    } else if (_lastPendingCount != null && _lastPendingCount != pendingCount) {
      _startBottomBarDiagnosticsWindow(
        'pending_badge_${_lastPendingCount}_to_$pendingCount',
      );
    }
    _lastPendingCount = pendingCount;
  }

  void _recordInboxNavBuild() {
    if (_bottomBarDiagnosticsStartedAt == null) {
      return;
    }
    _inboxNavBuildCount += 1;
  }

  void _recordInboxBadgeBuild({
    required bool badgeVisible,
  }) {
    if (_bottomBarDiagnosticsStartedAt == null) {
      return;
    }
    _inboxBadgeBuildCount += 1;
    if (badgeVisible) {
      _inboxBadgeVisibleBuildCount += 1;
    }
  }

  void _handleFrameSamples(List<NotesFrameSample> samples) {
    if (!_diagnosticsEnabled) {
      return;
    }
    if (_bottomBarDiagnosticsStartedAt == null || samples.isEmpty) {
      return;
    }
    _bottomBarFrameStats.addAll(samples);
  }

  void _startBottomBarDiagnosticsWindow(String interaction) {
    if (!_diagnosticsEnabled) {
      return;
    }
    _bottomBarDiagnosticsStartedAt = DateTime.now();
    _bottomBarInteraction = interaction;
    _shellBuildCount = 0;
    _inboxNavBuildCount = 0;
    _inboxBadgeBuildCount = 0;
    _inboxBadgeVisibleBuildCount = 0;
    _bottomBarFrameStats.reset();
    _bottomBarDiagnosticsTimer?.cancel();
    _bottomBarDiagnosticsTimer = Timer(
      _bottomBarDiagnosticsWindow,
      () => _flushBottomBarDiagnostics('window_complete'),
    );
  }

  void _flushBottomBarDiagnostics(String reason) {
    final startedAt = _bottomBarDiagnosticsStartedAt;
    if (startedAt == null) {
      return;
    }
    final width = MediaQuery.sizeOf(context).width;
    unawaited(
      ref.read(appDiagnosticsServiceProvider).logEvent(
        scope: 'ui.shell_nav',
        event: 'bottom_bar_performance_window',
        data: <String, Object?>{
          'reason': reason,
          'interaction': _bottomBarInteraction,
          'windowMs': DateTime.now().difference(startedAt).inMilliseconds,
          'currentIndex': widget.navigationShell.currentIndex,
          'pendingCount': _currentPendingCount,
          'shellBuilds': _shellBuildCount,
          'inboxNavBuilds': _inboxNavBuildCount,
          'inboxBadgeBuilds': _inboxBadgeBuildCount,
          'inboxBadgeVisibleBuilds': _inboxBadgeVisibleBuildCount,
          'frameSampleCount': _bottomBarFrameStats.frameCount,
          'framesOver16ms': _bottomBarFrameStats.framesOver16ms,
          'framesOver33ms': _bottomBarFrameStats.framesOver33ms,
          'avgBuildMs': _bottomBarFrameStats.averageBuildMs,
          'maxBuildMs': _bottomBarFrameStats.maxBuildMs,
          'avgRasterMs': _bottomBarFrameStats.averageRasterMs,
          'maxRasterMs': _bottomBarFrameStats.maxRasterMs,
          'avgFrameMs': _bottomBarFrameStats.averageFrameMs,
          'maxFrameMs': _bottomBarFrameStats.maxFrameMs,
          'viewportWidth': width.round(),
          'widthClass': appLayoutSizeForWidth(width).name,
        },
      ),
    );
    _bottomBarDiagnosticsTimer?.cancel();
    _bottomBarDiagnosticsStartedAt = null;
    _bottomBarInteraction = null;
    _shellBuildCount = 0;
    _inboxNavBuildCount = 0;
    _inboxBadgeBuildCount = 0;
    _inboxBadgeVisibleBuildCount = 0;
    _bottomBarFrameStats.reset();
  }
}

class _NavItemData {
  const _NavItemData({
    required this.icon,
    required this.selectedIcon,
    required this.label,
  });

  final IconData icon;
  final IconData selectedIcon;
  final String label;
}

class _StaticBottomNavBar extends StatelessWidget {
  const _StaticBottomNavBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
    required this.items,
    this.onInboxBadgeCountObserved,
    this.onInboxBadgeBuildReported,
    this.onInboxBuildReported,
  });

  final int currentIndex;
  final ValueChanged<int> onTap;
  final List<_NavItemData> items;
  final void Function({
    required bool badgeVisible,
    required int pendingCount,
  })? onInboxBadgeCountObserved;
  final void Function({
    required bool badgeVisible,
  })? onInboxBadgeBuildReported;
  final VoidCallback? onInboxBuildReported;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 74,
      child: Row(
        children: [
          for (var index = 0; index < items.length; index++)
            Expanded(
              child: _StaticBottomNavButton(
                key: ValueKey<String>('app-bottom-nav-button-$index'),
                selected: index == currentIndex,
                icon: items[index].icon,
                selectedIcon: items[index].selectedIcon,
                label: items[index].label,
                onBuildReported: index == 0 ? onInboxBuildReported : null,
                badge: index == 0
                    ? _InboxBottomNavBadge(
                        onCountObserved: onInboxBadgeCountObserved,
                        onBuildReported: onInboxBadgeBuildReported,
                      )
                    : null,
                onTap: () => onTap(index),
              ),
            ),
        ],
      ),
    );
  }
}

class _StaticBottomNavButton extends StatelessWidget {
  const _StaticBottomNavButton({
    super.key,
    required this.selected,
    required this.icon,
    required this.selectedIcon,
    required this.label,
    required this.onTap,
    this.onBuildReported,
    this.badge,
  });

  final bool selected;
  final IconData icon;
  final IconData selectedIcon;
  final String label;
  final VoidCallback onTap;
  final VoidCallback? onBuildReported;
  final Widget? badge;

  @override
  Widget build(BuildContext context) {
    onBuildReported?.call();
    final theme = Theme.of(context);
    final color = selected
        ? AppTheme.primary
        : theme.colorScheme.onSurface.withValues(alpha: 0.62);

    return Material(
      color: Colors.transparent,
      child: InkResponse(
        onTap: onTap,
        containedInkWell: true,
        radius: 30,
        highlightShape: BoxShape.circle,
        customBorder: const CircleBorder(),
        child: Center(
          child: SizedBox(
            height: 58,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Icon(selected ? selectedIcon : icon, size: 23, color: color),
                    if (badge != null)
                      Positioned(
                        right: -10,
                        top: -7,
                        child: badge!,
                      ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w700,
                    letterSpacing: 1.0,
                    color: color,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BottomNavBadge extends StatelessWidget {
  const _BottomNavBadge({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 17,
      constraints: const BoxConstraints(minWidth: 17),
      padding: const EdgeInsets.symmetric(horizontal: 4),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppTheme.primary,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        count > 99 ? '99+' : '$count',
        textAlign: TextAlign.center,
        style: const TextStyle(
          color: Colors.black,
          fontSize: 9,
          fontWeight: FontWeight.w800,
          height: 1,
        ),
      ),
    );
  }
}

class _InboxBottomNavBadge extends ConsumerWidget {
  const _InboxBottomNavBadge({
    this.onCountObserved,
    this.onBuildReported,
  });

  final void Function({
    required bool badgeVisible,
    required int pendingCount,
  })? onCountObserved;
  final void Function({
    required bool badgeVisible,
  })? onBuildReported;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pendingCount = ref.watch(
      pendingSuggestionCountProvider.select(
        (value) => value.maybeWhen(
          data: (count) => count,
          orElse: () => 0,
        ),
      ),
    );
    final badgeVisible = pendingCount > 0;
    onCountObserved?.call(
      badgeVisible: badgeVisible,
      pendingCount: pendingCount,
    );
    onBuildReported?.call(
      badgeVisible: badgeVisible,
    );
    if (!badgeVisible) {
      return const SizedBox.shrink();
    }
    return _BottomNavBadge(count: pendingCount);
  }
}

class _SettingsPanel extends ConsumerWidget {
  const _SettingsPanel({required this.drawerWidth});

  final double drawerWidth;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final themeMode = ref.watch(themeModeProvider);
    final currentAiModelLabel = ref.watch(currentAiModelLabelProvider);
    final l10n = appL10n(context);
    final darkSelected = switch (themeMode) {
      ThemeMode.dark => true,
      ThemeMode.light => false,
      ThemeMode.system =>
        MediaQuery.platformBrightnessOf(context) == Brightness.dark,
    };

    return Drawer(
      width: drawerWidth,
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
                          l10n.settingsTitle,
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
                  const AppIconActionButton(
                    icon: Icons.menu_rounded,
                    onTap: closeAppShellSettingsPanel,
                    surface: false,
                    size: 36,
                    iconSize: 30,
                    borderRadius: 14,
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
                  _CompactThemePanelTile(
                    title: l10n.themeLabel,
                    value: darkSelected,
                    onChanged: (enabled) => ref
                        .read(themeModeProvider.notifier)
                        .setThemeMode(
                          enabled ? ThemeMode.dark : ThemeMode.light,
                        ),
                  ),
                  _PanelTile(
                    icon: Icons.label_outline_rounded,
                    title: l10n.panelLabelsTitle,
                    subtitle: l10n.panelLabelsSubtitle,
                    onTap: () => _showDialogFromPanel(
                      context,
                      const LabelManagementDialog.manage(),
                    ),
                  ),
                  _PanelTile(
                    icon: Icons.delete_outline_rounded,
                    title: l10n.panelTrashTitle,
                    subtitle: l10n.panelTrashSubtitle,
                    onTap: () => _showDialogFromPanel(
                      context,
                      const TrashDialog(),
                    ),
                  ),
                  _PanelTile(
                    icon: Icons.archive_outlined,
                    title: l10n.panelArchiveTitle,
                    subtitle: l10n.panelArchiveSubtitle,
                    onTap: () => _showDialogFromPanel(
                      context,
                      const ArchiveNotesDialog(),
                    ),
                  ),
                  _PanelTile(
                    icon: Icons.storage_outlined,
                    title: l10n.panelDataTitle,
                    subtitle: l10n.panelDataSubtitle,
                    onTap: () => _showDialogFromPanel(
                      context,
                      const DataExportDialog(),
                    ),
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
                title: l10n.settingsTitle,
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

class _CompactThemePanelTile extends StatelessWidget {
  const _CompactThemePanelTile({
    required this.title,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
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
              Icons.dark_mode_outlined,
              color: AppTheme.mutedTextColor(context, opacity: 0.94),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              title,
              style: theme.textTheme.bodyLarge?.copyWith(
                color: theme.colorScheme.onSurface,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          _InstantThemeToggle(
            value: value,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}

class _InstantThemeToggle extends StatelessWidget {
  const _InstantThemeToggle({
    required this.value,
    required this.onChanged,
  });

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      button: true,
      toggled: value,
      label: value ? 'Dark mode' : 'Light mode',
      child: GestureDetector(
        key: const ValueKey('drawer-theme-toggle'),
        behavior: HitTestBehavior.opaque,
        onTap: () => onChanged(!value),
        child: Container(
          width: 62,
          height: 34,
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: value ? AppTheme.primary : theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: AppTheme.borderColorFor(context, opacity: 0.78),
            ),
          ),
          child: Align(
            alignment: value ? Alignment.centerRight : Alignment.centerLeft,
            child: Container(
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                color: value ? Colors.black : AppTheme.primary,
                shape: BoxShape.circle,
              ),
            ),
          ),
        ),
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
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;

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
