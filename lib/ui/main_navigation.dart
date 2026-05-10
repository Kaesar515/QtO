import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mind_flow/ai/application/ai_cooling_status.dart';
import 'package:mind_flow/l10n/app_l10n.dart';
import 'package:mind_flow/ai/application/ai_chat_service.dart';
import 'package:mind_flow/ai/application/ai_runtime_control.dart';
import 'package:mind_flow/ai/application/ai_runtime_manager.dart';
import 'package:mind_flow/diagnostics/app_diagnostics.dart';
import 'package:mind_flow/theme/app_theme.dart';
import 'package:mind_flow/theme/theme_provider.dart';
import 'package:mind_flow/ui/components/app_icon_action_button.dart';
import 'package:mind_flow/ui/components/app_dialog_shell.dart';
import 'package:mind_flow/ui/components/quick_theme_toggle.dart';
import 'package:mind_flow/ui/components/theme_mode_selector.dart';
import 'package:mind_flow/ui/layout/app_breakpoints.dart';
import 'package:mind_flow/ui/main_navigation_performance_probe.dart';
import 'package:mind_flow/ui/screens/inbox_screen.dart';
import 'package:mind_flow/ui/screens/notes_screen_performance_probe.dart';
import 'package:mind_flow/ui/state/ai_runtime_localizations.dart';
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
  int _inboxBadgeVisibleBuildCount = 0;
  int _currentPendingCount = 0;
  int? _lastPendingCount;
  final ShellNavFrameStats _bottomBarFrameStats = ShellNavFrameStats();
  late final NotesFrameSampler _frameSampler;
  Timer? _bottomBarDiagnosticsTimer;

  void _openDrawer() {
    final state = _scaffoldKey.currentState;
    if (state != null && state.hasEndDrawer) {
      state.openEndDrawer();
    }
  }

  void _closeDrawer() {
    final state = _scaffoldKey.currentState;
    if (state != null && state.isEndDrawerOpen) {
      state.closeEndDrawer();
    }
  }

  @override
  void initState() {
    super.initState();
    _frameSampler = ref.read(shellNavFrameSamplerProvider);
    _frameSampler.addListener(_handleFrameSamples);
    registerAppShellCallbacks(
      open: _openDrawer,
      close: _closeDrawer,
    );
  }

  @override
  void dispose() {
    _bottomBarDiagnosticsTimer?.cancel();
    _frameSampler.removeListener(_handleFrameSamples);
    unregisterAppShellCallbacks(
      open: _openDrawer,
      close: _closeDrawer,
    );
    super.dispose();
  }

  Future<void> _onTap(BuildContext context, WidgetRef ref, int index) async {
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

  @override
  Widget build(BuildContext context) {
    _recordShellBuild();
    final theme = Theme.of(context);
    final width = MediaQuery.sizeOf(context).width;
    final l10n = appL10n(context);

    return Scaffold(
      key: _scaffoldKey,
      endDrawer: _SettingsPanel(
        drawerWidth: responsiveDrawerWidth(width),
      ),
      body: SizedBox.expand(
        child: widget.navigationShell,
      ),
      bottomNavigationBar: Container(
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
            child: BottomNavigationBar(
              currentIndex: widget.navigationShell.currentIndex,
              onTap: (index) => _onTap(context, ref, index),
              items: [
                BottomNavigationBarItem(
                  icon: _InboxBottomNavItem(
                    active: false,
                    onBuildReported: _recordInboxNavBuild,
                  ),
                  activeIcon: _InboxBottomNavItem(
                    active: true,
                    onBuildReported: _recordInboxNavBuild,
                  ),
                  label: l10n.navInbox,
                ),
                BottomNavigationBarItem(
                  icon: const Icon(Icons.check_circle_outline),
                  activeIcon: const Icon(Icons.check_circle),
                  label: l10n.navTasks,
                ),
                BottomNavigationBarItem(
                  icon: const Icon(Icons.note_alt_outlined),
                  activeIcon: const Icon(Icons.note_alt),
                  label: l10n.navNotes,
                ),
                BottomNavigationBarItem(
                  icon: const Icon(Icons.schedule_outlined),
                  activeIcon: const Icon(Icons.schedule),
                  label: l10n.navRoutine,
                ),
                BottomNavigationBarItem(
                  icon: const Icon(Icons.insights_outlined),
                  activeIcon: const Icon(Icons.insights),
                  label: l10n.navStats,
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

  void _recordInboxNavBuild({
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
    if (_bottomBarDiagnosticsStartedAt == null) {
      return;
    }
    _inboxNavBuildCount += 1;
    if (badgeVisible) {
      _inboxBadgeVisibleBuildCount += 1;
    }
  }

  void _handleFrameSamples(List<NotesFrameSample> samples) {
    if (_bottomBarDiagnosticsStartedAt == null || samples.isEmpty) {
      return;
    }
    _bottomBarFrameStats.addAll(samples);
  }

  void _startBottomBarDiagnosticsWindow(String interaction) {
    _bottomBarDiagnosticsStartedAt = DateTime.now();
    _bottomBarInteraction = interaction;
    _shellBuildCount = 0;
    _inboxNavBuildCount = 0;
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
    _inboxBadgeVisibleBuildCount = 0;
    _bottomBarFrameStats.reset();
  }
}

class _InboxBottomNavItem extends ConsumerWidget {
  const _InboxBottomNavItem({
    required this.active,
    this.onBuildReported,
  });

  final bool active;
  final void Function({
    required bool badgeVisible,
    required int pendingCount,
  })? onBuildReported;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pendingCount = ref.watch(
      pendingSuggestionsProvider.select(
        (value) => value.maybeWhen(
          data: (items) => items.length,
          orElse: () => 0,
        ),
      ),
    );
    onBuildReported?.call(
      badgeVisible: pendingCount > 0,
      pendingCount: pendingCount,
    );

    return _InboxNavIcon(
      active: active,
      pendingCount: pendingCount,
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
  const _SettingsPanel({required this.drawerWidth});

  final double drawerWidth;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final themeMode = ref.watch(themeModeProvider);
    final currentAiModelLabel = ref.watch(currentAiModelLabelProvider);
    final coolingStatus = ref.watch(aiCoolingStatusProvider);
    final runtimeControlStatus =
        ref.watch(aiRuntimeControlStatusProvider).valueOrNull ??
            const AiRuntimeControlStatus(
              residency: AiRuntimeResidency.unloaded,
              backgroundQueuePaused: false,
            );
    final runtimeControlPresentation = deriveAiRuntimeControlPresentation(
      controlStatus: runtimeControlStatus,
      coolingStatus: coolingStatus,
    );
    final l10n = appL10n(context);
    final thermalPanelSubtitle = coolingStatus.isVisible
        ? localizedAiCoolingLabel(context, coolingStatus)
        : localizedAiRuntimeStatusLabel(
            context,
            runtimeControlPresentation,
            coolingStatus: coolingStatus,
          );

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
                  _ThemePanelTile(
                    title: l10n.themeLabel,
                    subtitle: themeModeLabel(context, themeMode),
                    selector: QuickThemeToggle(
                      mode: themeMode,
                      onChanged: (mode) => ref
                          .read(themeModeProvider.notifier)
                          .setThemeMode(mode),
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
                      const TrashNotesDialog(),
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
                    icon: Icons.device_thermostat_rounded,
                    title: l10n.panelThermalTitle,
                    subtitle: thermalPanelSubtitle,
                    onTap: () {
                      Navigator.pop(context);
                      context.push('/settings/ai');
                    },
                  ),
                  _PanelTile(
                    icon: Icons.security_outlined,
                    title: l10n.panelSecurityTitle,
                    subtitle: l10n.panelSecuritySubtitle,
                    onTap: () => _showPlannedPanelDialog(
                      context,
                      title: l10n.panelSecurityTitle,
                      message: l10n.settingsPrivacyPlannedMessage,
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

  void _showPlannedPanelDialog(
    BuildContext context, {
    required String title,
    required String message,
  }) {
    final rootNavigator = Navigator.of(context, rootNavigator: true);
    Navigator.pop(context);
    unawaited(
      showDialog<void>(
        context: rootNavigator.context,
        builder: (_) => AppDialogShell(
          title: title,
          icon: Icons.info_outline_rounded,
          maxWidth: 420,
          bodyPadding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
          child: Text(message),
        ),
      ),
    );
  }
}

class _ThemePanelTile extends StatelessWidget {
  const _ThemePanelTile({
    required this.title,
    required this.subtitle,
    required this.selector,
  });

  final String title;
  final String subtitle;
  final Widget selector;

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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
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
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: AppTheme.mutedTextColor(context, opacity: 0.86),
                        letterSpacing: 0.4,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          selector,
        ],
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
