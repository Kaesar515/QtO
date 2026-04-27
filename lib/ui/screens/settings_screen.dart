import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mind_flow/ai/application/ai_quality_review_report_service.dart';
import 'package:mind_flow/ai/application/ai_note_scenario_runner.dart';
import 'package:go_router/go_router.dart';
import 'package:mind_flow/ai/application/ai_runtime_manager.dart';
import 'package:mind_flow/ai/domain/entities/ai_backend_type.dart';
import 'package:mind_flow/database/notes_repository.dart';
import 'package:mind_flow/diagnostics/app_diagnostics.dart';
import 'package:mind_flow/platform/platform_share_service.dart';
import 'package:mind_flow/theme/app_theme.dart';
import 'package:mind_flow/theme/theme_provider.dart';
import 'package:mind_flow/ui/state/stats_preferences.dart';
import 'package:mind_flow/ui/widgets/backup_manager_dialog.dart';
import 'package:mind_flow/ui/widgets/note_import_dialog.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final themeMode = ref.watch(themeModeProvider);
    final showPersonalScore = ref.watch(showPersonalScoreProvider);
    final currentAiModelLabel = ref.watch(currentAiModelLabelProvider);
    final runtimeSelection = ref.watch(aiRuntimeSelectionProvider).valueOrNull;
    final aiQualityReviewEligibility =
        ref.watch(aiQualityReviewEligibilityProvider).valueOrNull;
    final selectedBackendLabel = runtimeSelection == null
        ? 'CPU (llama.cpp)'
        : AiBackendType.fromValue(runtimeSelection.selectedBackend).label;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: 8),
        children: [
          _SectionHeader(title: 'APPEARANCE', theme: theme),
          _SettingsTile(
            icon: Icons.dark_mode_outlined,
            title: 'Theme',
            subtitle: _themeModeLabel(themeMode),
            theme: theme,
            onTap: () => _showThemePicker(context, ref, themeMode),
          ),
          const SizedBox(height: 24),
          _SectionHeader(title: 'APP BEHAVIOR', theme: theme),
          _SettingsTile(
            icon: Icons.edit_note,
            title: 'Default Note Style',
            subtitle: 'Plain text',
            theme: theme,
            onTap: () {},
          ),
          _SettingsTile(
            icon: Icons.save_outlined,
            title: 'Auto-Save Notes',
            subtitle: 'Enabled',
            theme: theme,
            trailing: Switch(
              value: true,
              onChanged: (_) {},
              activeThumbColor: AppTheme.primary,
            ),
          ),
          _SettingsTile(
            icon: Icons.insights_outlined,
            title: 'Show Personal Score',
            subtitle: 'Off by default on Statistics',
            theme: theme,
            trailing: Switch(
              value: showPersonalScore,
              onChanged: (value) {
                ref.read(showPersonalScoreProvider.notifier).state = value;
              },
              activeThumbColor: AppTheme.primary,
            ),
          ),
          const SizedBox(height: 24),
          _SectionHeader(title: 'AI', theme: theme),
          _SettingsTile(
            icon: Icons.memory_outlined,
            title: 'AI Settings',
            subtitle: '$currentAiModelLabel â€¢ $selectedBackendLabel',
            theme: theme,
            onTap: () => context.push('/settings/ai'),
          ),
          const SizedBox(height: 24),
          _SectionHeader(title: 'DATA MANAGEMENT', theme: theme),
          _SettingsTile(
            icon: Icons.backup_outlined,
            title: 'Manage Backups',
            subtitle: 'Create, restore, delete, or share zip backups',
            theme: theme,
            onTap: () => _openBackupManager(context),
          ),
          _SettingsTile(
            icon: Icons.file_upload_outlined,
            title: 'Import Note Text / JSON',
            subtitle: 'Paste outside notes into MindFlow without full restore',
            theme: theme,
            onTap: () => _openNoteImport(context),
          ),
          _SettingsTile(
            icon: Icons.bug_report_outlined,
            title: 'Export Diagnostics Log',
            subtitle:
                'Temporary debugging export with AI timings, note flow, and native logs',
            theme: theme,
            onTap: () => unawaited(_exportDiagnosticsLog(context, ref)),
          ),
          _SettingsTile(
            icon: Icons.cleaning_services_outlined,
            title: 'Clear Diagnostics Log',
            subtitle: 'Delete temporary app and native AI diagnostics only',
            theme: theme,
            onTap: () => unawaited(_clearDiagnostics(context, ref)),
          ),
          if (!kReleaseMode) ...[
            _SettingsTile(
              icon: Icons.rate_review_outlined,
              title: 'Export AI Quality Review',
              subtitle: _aiQualityReviewSubtitle(aiQualityReviewEligibility),
              theme: theme,
              onTap: () =>
                  unawaited(_confirmAndExportAiQualityReview(context, ref)),
            ),
            _SettingsTile(
              icon: Icons.playlist_add_check_circle_outlined,
              title: AiScenarioRunMode.actionRecallSmoke.settingsTitle,
              subtitle: AiScenarioRunMode.actionRecallSmoke.settingsSubtitle,
              theme: theme,
              onTap: () => unawaited(
                _runAiScenarioTest(
                  context,
                  ref,
                  mode: AiScenarioRunMode.actionRecallSmoke,
                ),
              ),
            ),
            _SettingsTile(
              icon: Icons.science_outlined,
              title: AiScenarioRunMode.smokeSequential.settingsTitle,
              subtitle: AiScenarioRunMode.smokeSequential.settingsSubtitle,
              theme: theme,
              onTap: () => unawaited(
                _runAiScenarioTest(
                  context,
                  ref,
                  mode: AiScenarioRunMode.smokeSequential,
                ),
              ),
            ),
            _SettingsTile(
              icon: Icons.speed_outlined,
              title: AiScenarioRunMode.coverageSequential.settingsTitle,
              subtitle: AiScenarioRunMode.coverageSequential.settingsSubtitle,
              theme: theme,
              onTap: () => unawaited(
                _runAiScenarioTest(
                  context,
                  ref,
                  mode: AiScenarioRunMode.coverageSequential,
                ),
              ),
            ),
            _SettingsTile(
              icon: Icons.fact_check_outlined,
              title: AiScenarioRunMode.coverageRepeated.settingsTitle,
              subtitle: AiScenarioRunMode.coverageRepeated.settingsSubtitle,
              theme: theme,
              onTap: () => unawaited(
                _runAiScenarioTest(
                  context,
                  ref,
                  mode: AiScenarioRunMode.coverageRepeated,
                ),
              ),
            ),
            _SettingsTile(
              icon: Icons.bolt_outlined,
              title: AiScenarioRunMode.loadWaves.settingsTitle,
              subtitle: AiScenarioRunMode.loadWaves.settingsSubtitle,
              theme: theme,
              onTap: () => unawaited(
                _runAiScenarioTest(
                  context,
                  ref,
                  mode: AiScenarioRunMode.loadWaves,
                ),
              ),
            ),
            _SettingsTile(
              icon: Icons.cleaning_services_outlined,
              title: 'Clean AI Scenario Notes',
              subtitle: 'Remove synthetic diagnostic notes from this device',
              theme: theme,
              onTap: () => unawaited(_cleanupAiScenarioNotes(context, ref)),
            ),
          ],
          _SettingsTile(
            icon: Icons.delete_forever_outlined,
            title: 'Clear All Data',
            subtitle: 'Reset app to defaults',
            theme: theme,
            iconColor: Colors.redAccent,
            onTap: () => _showClearDataDialog(context, ref),
          ),
          const SizedBox(height: 24),
          _SectionHeader(title: 'ABOUT', theme: theme),
          _SettingsTile(
            icon: Icons.info_outline,
            title: 'MindFlow',
            subtitle: 'v1.0.0',
            theme: theme,
            onTap: () {},
          ),
          _SettingsTile(
            icon: Icons.privacy_tip_outlined,
            title: 'Privacy',
            subtitle: '100% offline | No cloud | No telemetry',
            theme: theme,
            onTap: () {},
          ),
          const SizedBox(height: 48),
        ],
      ),
    );
  }

  void _showThemePicker(
    BuildContext context,
    WidgetRef ref,
    ThemeMode current,
  ) {
    final theme = Theme.of(context);

    showModalBottomSheet(
      context: context,
      backgroundColor: theme.colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Choose Theme',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: theme.colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 20),
              _ThemeOption(
                icon: Icons.dark_mode,
                label: 'Dark Mode',
                isSelected: current == ThemeMode.dark,
                onTap: () {
                  ref.read(themeModeProvider.notifier).state = ThemeMode.dark;
                  Navigator.pop(context);
                },
              ),
              _ThemeOption(
                icon: Icons.light_mode,
                label: 'Light Mode',
                isSelected: current == ThemeMode.light,
                onTap: () {
                  ref.read(themeModeProvider.notifier).state = ThemeMode.light;
                  Navigator.pop(context);
                },
              ),
              _ThemeOption(
                icon: Icons.brightness_auto,
                label: 'System Default',
                isSelected: current == ThemeMode.system,
                onTap: () {
                  ref.read(themeModeProvider.notifier).state = ThemeMode.system;
                  Navigator.pop(context);
                },
              ),
              const SizedBox(height: 16),
            ],
          ),
        );
      },
    );
  }

  void _showClearDataDialog(BuildContext context, WidgetRef ref) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: Theme.of(context).colorScheme.surface,
          title: const Text('Clear All Data?'),
          content: const Text(
            'This will permanently delete all notes, tasks, routines, AI suggestions, and temporary diagnostics logs. Local model files are kept. This action cannot be undone.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('CANCEL'),
            ),
            TextButton(
              onPressed: () async {
                final db = ref.read(databaseProvider);
                await db.delete(db.notes).go();
                await db.delete(db.tasks).go();
                await db.delete(db.routineItems).go();
                await db.delete(db.routineLogs).go();
                await db.delete(db.aiJobs).go();
                await db.delete(db.aiSuggestions).go();
                await db.delete(db.eventSuggestions).go();
                await db.delete(db.aiRuntimeEvents).go();
                await db.delete(db.aiRuntimeSelections).go();
                await db.delete(db.aiRuntimeProfiles).go();
                await db.delete(db.aiModelLibrary).go();
                await ref
                    .read(appDiagnosticsServiceProvider)
                    .clearTemporaryDiagnostics();

                if (context.mounted) {
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('All data cleared.'),
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                }
              },
              child: const Text(
                'DELETE ALL',
                style: TextStyle(color: Colors.redAccent),
              ),
            ),
          ],
        );
      },
    );
  }

  void _openBackupManager(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (context) => const BackupManagerDialog(),
    );
  }

  void _openNoteImport(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (context) => const NoteImportDialog(),
    );
  }

  Future<void> _exportDiagnosticsLog(
      BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    messenger.showSnackBar(
      const SnackBar(
        content: Text('Preparing temporary diagnostics export...'),
        behavior: SnackBarBehavior.floating,
      ),
    );

    try {
      final diagnostics = ref.read(appDiagnosticsServiceProvider);
      final activeModel = ref.read(aiRuntimeActiveModelProvider).valueOrNull;
      final runtimeSelection = ref.read(aiRuntimeSelectionProvider).valueOrNull;
      final currentAiModelLabel = ref.read(currentAiModelLabelProvider);
      final selectedBackend = runtimeSelection == null
          ? null
          : AiBackendType.fromValue(runtimeSelection.selectedBackend);
      await diagnostics.logEvent(
        scope: 'diagnostics',
        event: 'export_requested',
        data: <String, Object?>{
          'currentAiModelLabel': currentAiModelLabel,
          'deviceKey': ref.read(aiRuntimeManagerProvider).deviceKey,
          'selectedBackend': runtimeSelection?.selectedBackend,
          'selectedBackendLabel': selectedBackend == null
              ? 'CPU (llama.cpp)'
              : selectedBackend.label,
          'activeModelId': activeModel?.modelId,
          'activeModelDisplayName': activeModel?.displayName,
          'activeModelFileName': activeModel?.modelFileName,
          'activeModelQuantization': activeModel?.quantization,
          'activeModelInstallSource': activeModel?.installSource,
          'activeModelInstallState': activeModel?.installState,
          'activeModelExpectedSizeBytes': activeModel?.expectedSizeBytes,
          'activeModelInstalledPath': activeModel?.installedPath,
        },
      );
      final exportPath = await diagnostics.exportCombinedLog();
      final shared = await ref.read(platformShareServiceProvider).shareFile(
            filePath: exportPath,
            mimeType: 'text/markdown',
            subject: 'MindFlow diagnostics export',
            text:
                'Temporary diagnostics export for debugging AI/UI regressions.',
            chooserTitle: 'Export diagnostics log',
          );

      if (!context.mounted) {
        return;
      }
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            shared
                ? 'Diagnostics export is ready and the share sheet is open.'
                : 'Diagnostics export saved to:\n$exportPath',
          ),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 5),
        ),
      );
    } catch (error) {
      if (!context.mounted) {
        return;
      }
      messenger.showSnackBar(
        SnackBar(
          content: Text('Failed to export diagnostics log: $error'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _confirmAndExportAiQualityReview(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final eligibility =
        await ref.read(aiQualityReviewEligibilityProvider.future);
    if (!context.mounted) {
      return;
    }
    if (!eligibility.canExport) {
      await _showAiQualityReviewUnavailableDialog(
        context,
        eligibility: eligibility,
      );
      return;
    }
    final confirmed = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Export AI Quality Review?'),
            content: Text(
              eligibility.scenarioOnlyExportAvailable
                  ? 'This creates a separate local report with raw note input, refined output, and AI suggestions for manual review. It is not part of diagnostics.\n\nNo reviewed real notes are available yet, so this export will include reviewed scenario-test notes for certification/debugging.\n\nEligible reviewed notes: ${eligibility.eligibleRealNoteCount}\nScenario-reviewed notes: ${eligibility.excludedScenarioNoteCount}'
                  : 'This creates a separate local report with raw note input, refined output, and AI suggestions for manual review. It is not part of diagnostics.\n\nEligible reviewed notes: ${eligibility.eligibleRealNoteCount}'
                      '${eligibility.excludedScenarioNoteCount > 0 ? '\nScenario-reviewed notes excluded from this export mode: ${eligibility.excludedScenarioNoteCount}' : ''}',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: const Text('Export'),
              ),
            ],
          ),
        ) ??
        false;
    if (!confirmed || !context.mounted) {
      return;
    }
    await _exportAiQualityReview(context, ref);
  }

  Future<void> _exportAiQualityReview(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    messenger.showSnackBar(
      const SnackBar(
        content: Text('Preparing AI quality review export...'),
        behavior: SnackBarBehavior.floating,
      ),
    );

    try {
      final export =
          await ref.read(aiQualityReviewReportServiceProvider).exportReport();
      final shared = await ref.read(platformShareServiceProvider).shareFile(
            filePath: export.markdownPath,
            mimeType: 'text/markdown',
            subject: 'MindFlow AI quality review',
            text:
                'Local-only AI quality review export with raw note input/output for manual evaluation.',
            chooserTitle: 'Export AI quality review',
          );

      if (!context.mounted) {
        return;
      }
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            shared
                ? 'AI quality review export is ready for ${export.noteCount} note(s) and the share sheet is open.'
                : 'AI quality review export saved to:\n${export.markdownPath}',
          ),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 6),
        ),
      );
    } on StateError {
      final eligibility =
          await ref.read(aiQualityReviewEligibilityProvider.future);
      if (!context.mounted) {
        return;
      }
      await _showAiQualityReviewUnavailableDialog(
        context,
        eligibility: eligibility,
      );
    } catch (error) {
      if (!context.mounted) {
        return;
      }
      messenger.showSnackBar(
        SnackBar(
          content: Text('Failed to export AI quality review: $error'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _showAiQualityReviewUnavailableDialog(
    BuildContext context, {
    required AiQualityReviewEligibility eligibility,
  }) {
    return showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('AI quality review unavailable'),
        content: Text(
          'There are no reviewed notes to export yet.\n\n'
          'Eligible reviewed notes: ${eligibility.eligibleRealNoteCount}\n'
          'Scenario-reviewed notes: ${eligibility.excludedScenarioNoteCount}\n\n'
          'Create or review at least one AI-processed note, or run a scenario test that completes AI review output.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  Future<void> _runAiScenarioTest(
    BuildContext context,
    WidgetRef ref, {
    required AiScenarioRunMode mode,
  }) async {
    final shouldWarnForGpuRun = mode.isCoverage || mode.isLoad;
    final backendUsage = shouldWarnForGpuRun
        ? await ref.read(aiRuntimeBackendUsageSnapshotProvider.future)
        : null;
    if (!context.mounted) {
      return;
    }
    if (shouldWarnForGpuRun &&
        backendUsage != null &&
        backendUsage.shouldWarnForLongScenario) {
      final action = await showDialog<String>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(
            mode.isLoad ? 'Run Load Test On GPU?' : 'Run Coverage On GPU?',
          ),
          content: Text(
            'This run can stress the device if GPU note work stays active for the full scenario.\n\n'
            'Selected backend: ${backendUsage.selectedBackend.label}\n'
            'Manual override: ${backendUsage.manualOverrideBackend?.label ?? 'None'}\n'
            'Effective note backend: ${backendUsage.effectiveNoteBackend.label}\n\n'
            'CPU is safer for long certification or load runs on some devices.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop('cancel'),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop('switch_cpu'),
              child: const Text('Switch To CPU'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop('continue'),
              child: const Text('Continue'),
            ),
          ],
        ),
      );
      if (action == null || action == 'cancel' || !context.mounted) {
        return;
      }
      await ref.read(appDiagnosticsServiceProvider).logEvent(
        scope: 'ai.scenario',
        event: 'backend_user_choice',
        data: <String, Object?>{
          'mode': mode.analyticsValue,
          'choice': action,
          'selectedBackend': backendUsage.selectedBackend.value,
          'manualOverrideBackend': backendUsage.manualOverrideBackend?.value,
          'effectiveNoteBackend': backendUsage.effectiveNoteBackend.value,
        },
      );
      if (action == 'switch_cpu') {
        await ref.read(aiRuntimeManagerProvider).setManualOverride(
              AiBackendType.llamaCpu,
            );
      }
      if (!context.mounted) {
        return;
      }
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(mode.pendingMessage),
        behavior: SnackBarBehavior.floating,
      ),
    );

    try {
      final export = await ref.read(aiNoteScenarioRunnerProvider).run(
            mode: mode,
          );
      final diagnosticsPath =
          await ref.read(appDiagnosticsServiceProvider).exportCombinedLog();
      if (!context.mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Scenario report ready: ${export.passed}/${export.scenarioCount} passed in ${export.mode}.\nReport: ${export.markdownPath}\nDiagnostics: $diagnosticsPath',
          ),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 8),
        ),
      );
    } catch (error) {
      if (!context.mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('AI scenario test failed: $error'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _clearDiagnostics(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(appDiagnosticsServiceProvider).clearTemporaryDiagnostics();
      if (!context.mounted) {
        return;
      }
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Temporary diagnostics were cleared.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (error) {
      if (!context.mounted) {
        return;
      }
      messenger.showSnackBar(
        SnackBar(
          content: Text('Failed to clear diagnostics: $error'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _cleanupAiScenarioNotes(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final deleted =
          await ref.read(aiNoteScenarioRunnerProvider).cleanupScenarioNotes();
      if (!context.mounted) {
        return;
      }
      messenger.showSnackBar(
        SnackBar(
          content: Text('Removed $deleted synthetic scenario notes.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (error) {
      if (!context.mounted) {
        return;
      }
      messenger.showSnackBar(
        SnackBar(
          content: Text('Failed to clean scenario notes: $error'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  String _themeModeLabel(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.dark:
        return 'Dark Mode';
      case ThemeMode.light:
        return 'Light Mode';
      case ThemeMode.system:
        return 'System Default';
    }
  }

  String _aiQualityReviewSubtitle(AiQualityReviewEligibility? eligibility) {
    if (eligibility == null) {
      return 'Checking reviewed-note eligibility...';
    }
    if (!eligibility.canExport) {
      return 'No reviewed notes available yet';
    }
    if (eligibility.scenarioOnlyExportAvailable) {
      return 'Scenario-reviewed notes available: ';
    }
    return eligibility.excludedScenarioNoteCount > 0
        ? 'Eligible reviewed notes:  - Scenario-reviewed notes: '
        : 'Eligible reviewed notes: ';
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final ThemeData theme;

  const _SectionHeader({
    required this.title,
    required this.theme,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 12),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.bold,
          letterSpacing: 2,
          color: theme.colorScheme.onSurface.withValues(alpha: 0.4),
        ),
      ),
    );
  }
}

class _SettingsTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final ThemeData theme;
  final Widget? trailing;
  final Color? iconColor;
  final VoidCallback? onTap;

  const _SettingsTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.theme,
    this.trailing,
    this.iconColor,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(
        icon,
        color: iconColor ?? theme.colorScheme.onSurface.withValues(alpha: 0.7),
      ),
      title: Text(
        title,
        style: TextStyle(
          fontWeight: FontWeight.w600,
          color: theme.colorScheme.onSurface,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: TextStyle(
          color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
          fontSize: 13,
        ),
      ),
      trailing: trailing ??
          Icon(
            Icons.chevron_right,
            color: theme.colorScheme.onSurface.withValues(alpha: 0.3),
          ),
      onTap: onTap,
    );
  }
}

class _ThemeOption extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _ThemeOption({
    required this.icon,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListTile(
      leading: Icon(
        icon,
        color: isSelected
            ? AppTheme.primary
            : theme.colorScheme.onSurface.withValues(alpha: 0.5),
      ),
      title: Text(
        label,
        style: TextStyle(
          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
          color: isSelected ? AppTheme.primary : theme.colorScheme.onSurface,
        ),
      ),
      trailing: isSelected
          ? const Icon(Icons.check_circle, color: AppTheme.primary)
          : null,
      onTap: onTap,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    );
  }
}
