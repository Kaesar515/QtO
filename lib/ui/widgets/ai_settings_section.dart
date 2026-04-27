import 'dart:convert';
import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mind_flow/ai/application/ai_note_scenario_runner.dart';
import 'package:mind_flow/ai/application/ai_prompt_versions.dart';
import 'package:intl/intl.dart';
import 'package:mind_flow/ai/application/ai_work_scheduler.dart';
import 'package:mind_flow/ai/application/ai_runtime_manager.dart';
import 'package:mind_flow/ai/domain/entities/ai_backend_type.dart';
import 'package:mind_flow/ai/domain/entities/ai_calibration_state.dart';
import 'package:mind_flow/ai/domain/entities/ai_performance_mode.dart';
import 'package:mind_flow/ai/model_install_state.dart';
import 'package:mind_flow/ai/model_library_catalog.dart';
import 'package:mind_flow/app_build_info.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/ui/components/app_dialog_shell.dart';

class AiSettingsSection extends ConsumerWidget {
  const AiSettingsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final modelsAsync = ref.watch(aiRuntimeModelsProvider);
    final activeModelAsync = ref.watch(aiRuntimeActiveModelProvider);
    final selectionAsync = ref.watch(aiRuntimeSelectionProvider);
    final profilesAsync = ref.watch(aiRuntimeProfilesProvider);
    final allProfilesAsync = ref.watch(aiRuntimeAllProfilesProvider);
    final benchmarkSummaryAsync = ref.watch(aiRuntimeBenchmarkSummaryProvider);
    final eventsAsync = ref.watch(aiRuntimeEventsProvider);
    final workStatusAsync = ref.watch(aiRuntimeWorkStatusProvider);
    final androidBackendPlanAsync = ref.watch(
      aiRuntimeAndroidBackendPlanProvider,
    );
    final runtimeManager = ref.watch(aiRuntimeManagerProvider);

    return modelsAsync.when(
      data: (models) {
        final activeModel = activeModelAsync.valueOrNull;
        final selection = selectionAsync.valueOrNull;
        final profiles =
            profilesAsync.valueOrNull ?? const <AiRuntimeProfileRecord>[];
        final allProfiles = allProfilesAsync.valueOrNull ?? profiles;
        final events =
            eventsAsync.valueOrNull ?? const <AiRuntimeEventRecord>[];
        final latestBenchmarkEvent = _latestBenchmarkEvent(events);
        final workStatus = workStatusAsync.valueOrNull;
        final androidBackendPlan = androidBackendPlanAsync.valueOrNull;
        final visibleBackends = _visibleBackendsForCurrentPlatform();
        final profileByBackend = {
          for (final profile in profiles)
            AiBackendType.fromValue(profile.backendType): profile,
        };
        final selectedBackend = selection == null
            ? null
            : AiBackendType.fromValue(selection.selectedBackend);
        final benchmarkSummary = benchmarkSummaryAsync.valueOrNull ??
            buildAiBenchmarkSummary(
              selection: selection,
              profiles: profiles,
              allProfiles: allProfiles,
              osVersion: runtimeManager.osVersion,
            );
        final bestBenchmarkProfile = benchmarkSummary.benchmarkWinner;
        final vulkanProfile = profileByBackend[AiBackendType.llamaVulkan];
        final qnnProfile = profileByBackend[AiBackendType.androidQnnNpu];
        final performanceMode = selection == null
            ? AiPerformanceMode.balanced
            : AiPerformanceMode.fromValue(selection.performanceMode);
        final manualOverride = selection?.manualOverrideBackend == null
            ? null
            : AiBackendType.fromValue(selection!.manualOverrideBackend!);
        final calibrationState = selection == null
            ? AiCalibrationState.neverRun
            : AiCalibrationState.fromValue(selection.calibrationState);
        final nativeRuntimeInfo = runtimeManager.nativeRuntimeInfo();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _StatusCard(
              selection: selection,
              calibrationState: calibrationState,
              performanceMode: performanceMode,
              selectedBackend: selectedBackend,
              benchmarkSummary: benchmarkSummary,
              workStatus: workStatus,
              androidBackendPlan: androidBackendPlan,
              activeModelId: activeModel?.modelId,
              currentRuntimeVersion: aiRuntimeCalibrationVersion,
              nativeRuntimeInfo: nativeRuntimeInfo,
              deviceKey: runtimeManager.deviceKey,
              osVersion: runtimeManager.osVersion,
              latestBenchmarkLabel: latestBenchmarkEvent == null
                  ? null
                  : _benchmarkLabelForEvent(latestBenchmarkEvent),
            ),
            if (androidBackendPlan != null) ...[
              const SizedBox(height: 12),
              _SectionCard(
                title: 'Device Acceleration',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      androidBackendPlan.headline,
                      style: theme.textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Detected GPU family: ${androidGpuFamilyLabel(androidBackendPlan.gpuFamily)}',
                      style: theme.textTheme.bodySmall,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Recommended backend: ${androidBackendPlan.preferredBackend.label}',
                      style: theme.textTheme.bodySmall,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Driver / API: ${androidBackendPlan.driverApiLabel}',
                      style: theme.textTheme.bodySmall,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      androidBackendPlan.details,
                      style: theme.textTheme.bodySmall,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'GPU path: ${androidBackendPlan.vulkanStatus}',
                      style: theme.textTheme.bodySmall,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'NPU path: ${androidBackendPlan.qnnStatus}',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 12),
            _SectionCard(
              title: 'Models',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Gemma 4 E2B is the only active AI core. CPU is a valid baseline, and GPU or Android NPU is used only when this build and this phone verify the backend safely.',
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 12),
                  for (final model in models)
                    () {
                      final unsupportedReason =
                          unsupportedReasonForManagedModelId(model.modelId);
                      return _ModelTile(
                        model: model,
                        isActive: activeModel?.modelId == model.modelId,
                        unsupportedReason: unsupportedReason,
                        onUnsupportedTap: unsupportedReason == null
                            ? null
                            : () => _showUnsupportedModelDialog(
                                  context,
                                  model.displayName,
                                  unsupportedReason,
                                ),
                        onInstall: unsupportedReason == null &&
                                !model.isPreinstalled &&
                                !AiModelInstallState.isReady(
                                  model.installState,
                                ) &&
                                !AiModelInstallState.isBusy(model.installState)
                            ? () => _runAction(
                                  context,
                                  () => ref
                                      .read(aiRuntimeManagerProvider)
                                      .installModel(model.modelId),
                                  pendingMessage: model.installSource ==
                                          'manual_local_file'
                                      ? 'Verifying ${model.displayName} in local app storage...'
                                      : 'Installing ${model.displayName} from the local app package...',
                                  successMessage:
                                      model.installSource == 'manual_local_file'
                                          ? '${model.displayName} is ready.'
                                          : '${model.displayName} installed.',
                                )
                            : null,
                        onActivate: unsupportedReason == null &&
                                (model.isPreinstalled ||
                                    AiModelInstallState.isReady(
                                      model.installState,
                                    )) &&
                                activeModel?.modelId != model.modelId
                            ? () => _runAction(
                                  context,
                                  () => ref
                                      .read(aiRuntimeManagerProvider)
                                      .switchActiveModel(model.modelId),
                                  pendingMessage:
                                      'Switching to ${model.displayName}. The first bundled switch can take longer while the local file is being prepared.',
                                  successMessage:
                                      '${model.displayName} activated.',
                                  allowDismissWhileRunning: true,
                                )
                            : null,
                        onRemove: (!model.isPreinstalled &&
                                !model.isActive &&
                                AiModelInstallState.isReady(model.installState))
                            ? () => _runAction(
                                  context,
                                  () => ref
                                      .read(aiRuntimeManagerProvider)
                                      .removeModel(model.modelId),
                                  pendingMessage:
                                      'Removing ${model.displayName} from app storage...',
                                  successMessage:
                                      '${model.displayName} removed.',
                                )
                            : null,
                      );
                    }(),
                ],
              ),
            ),
            const SizedBox(height: 12),
            _SectionCard(
              title: 'Performance Mode',
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: AiPerformanceMode.values
                    .map(
                      (mode) => ChoiceChip(
                        label: Text(mode.label),
                        selected: performanceMode == mode,
                        onSelected: (_) => _runAction(
                          context,
                          () => ref
                              .read(aiRuntimeManagerProvider)
                              .setPerformanceMode(mode),
                          pendingMessage:
                              'Applying ${mode.label.toLowerCase()} mode...',
                          successMessage: '${mode.label} selected.',
                        ),
                      ),
                    )
                    .toList(growable: false),
              ),
            ),
            const SizedBox(height: 12),
            _SectionCard(
              title: 'Backend',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    manualOverride == null
                        ? 'Current override: Auto'
                        : 'Current override: ${manualOverride.label}',
                    style: theme.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    Platform.isIOS
                        ? 'Only iPhone backends are shown here.'
                        : 'Only Android backends are shown here.',
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton(
                        onPressed: () => _showOverridePicker(
                          context,
                          ref,
                          visibleBackends,
                          profileByBackend,
                          selection,
                          activeModel?.modelId,
                        ),
                        child: const Text('Choose backend'),
                      ),
                      OutlinedButton(
                        onPressed: selection?.manualOverrideBackend == null
                            ? null
                            : () => _runAction(
                                  context,
                                  () => ref
                                      .read(aiRuntimeManagerProvider)
                                      .resetToAuto(),
                                  pendingMessage:
                                      'Resetting backend override to Auto...',
                                  successMessage: 'AI backend reset to Auto.',
                                ),
                        child: const Text('Reset to auto'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            _SectionCard(
              title: 'Actions',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Backend check safely verifies CPU and accelerators. Gemma on Android can choose a compatible GPU before CPU-vs-GPU speed numbers exist; run speed benchmark when you want practical timing numbers.',
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Quick benchmark now shortens itself on heavier local models and can stop early when one backend is already losing. Use deep benchmark only for slower investigation work.',
                    style: theme.textTheme.bodySmall,
                  ),
                  if (Platform.isAndroid) ...[
                    const SizedBox(height: 8),
                    Text(
                      'If a previous GPU or NPU run crashed, Clear accelerator lock removes the saved safety block and stale benchmark cache without deleting the local model file.',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton.tonal(
                        onPressed: () => _runAction(
                          context,
                          () async {
                            await ref
                                .read(aiRuntimeManagerProvider)
                                .runBenchmarkNow();
                            ref.invalidate(aiRuntimeAndroidBackendPlanProvider);
                          },
                          pendingMessage:
                              'Checking CPU and available accelerators safely...',
                          successMessage:
                              'Backend check finished. Compatibility status was refreshed below.',
                          allowDismissWhileRunning: true,
                        ),
                        child: const Text('Run backend check'),
                      ),
                      FilledButton.tonalIcon(
                        onPressed: () => _runAction(
                          context,
                          () async {
                            await ref
                                .read(aiRuntimeManagerProvider)
                                .runSpeedBenchmarkNow();
                            ref.invalidate(aiRuntimeAndroidBackendPlanProvider);
                          },
                          pendingMessage:
                              'Running the quick speed benchmark with the shortened practical chat/note cases...',
                          successMessage:
                              'Quick speed benchmark finished. Shortened timing rows were refreshed below when available.',
                          allowDismissWhileRunning: true,
                        ),
                        icon: const Icon(Icons.speed_rounded),
                        label: const Text('Run speed benchmark'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => _runAction(
                          context,
                          () async {
                            await ref
                                .read(aiRuntimeManagerProvider)
                                .runDeepBenchmarkNow();
                            ref.invalidate(aiRuntimeAndroidBackendPlanProvider);
                          },
                          pendingMessage:
                              'Running the deep benchmark with the extended note/chat cases for investigation...',
                          successMessage:
                              'Deep benchmark finished. Extended timing rows were refreshed below when available.',
                          allowDismissWhileRunning: true,
                        ),
                        icon: const Icon(Icons.science_rounded),
                        label: const Text('Run deep benchmark'),
                      ),
                      OutlinedButton(
                        onPressed: () => _runAction(
                          context,
                          () async {
                            await ref
                                .read(aiRuntimeManagerProvider)
                                .recheckCompatibility();
                            ref.invalidate(aiRuntimeAndroidBackendPlanProvider);
                          },
                          pendingMessage: 'Rechecking backend compatibility...',
                          successMessage: 'Compatibility recheck finished.',
                        ),
                        child: const Text('Recheck compatibility'),
                      ),
                      OutlinedButton(
                        onPressed: events.isEmpty
                            ? null
                            : () => _showFallbackHistory(context, events),
                        child: const Text('View fallback history'),
                      ),
                      if (Platform.isAndroid)
                        OutlinedButton(
                          onPressed: () => _runAction(
                            context,
                            () async {
                              await ref
                                  .read(aiRuntimeManagerProvider)
                                  .clearAcceleratorLock();
                              ref.invalidate(
                                aiRuntimeAndroidBackendPlanProvider,
                              );
                            },
                            pendingMessage:
                                'Clearing the saved accelerator lock and stale benchmark results...',
                            successMessage:
                                'Accelerator lock cleared. The local model file was kept. Run the backend check again.',
                          ),
                          child: const Text('Clear accelerator lock'),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Run speed benchmark for the normal short timing check. Run deep benchmark only for slower investigation work. On very large local models, the quick path stays practical by trimming the case list.',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            _SectionCard(
              title: 'Device Backend Check',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Each row below is one local backend. Compare CPU, GPU, and NPU status row-by-row, then use Choose backend if you want to override Auto.',
                    style: theme.textTheme.bodySmall,
                  ),
                  if (bestBenchmarkProfile != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Current winner for ${performanceMode.label.toLowerCase()}: ${AiBackendType.fromValue(bestBenchmarkProfile.backendType).label}',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                  if (androidBackendPlan?.vulkanReady == true &&
                      (vulkanProfile == null ||
                          _isCompatibleWithoutBenchmark(vulkanProfile))) ...[
                    const SizedBox(height: 8),
                    Text(
                      'GPU (Vulkan) is compatible on this device and can already be used. Run the backend check to refresh saved status here.',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                  if (androidBackendPlan?.qnnReady == true &&
                      (qnnProfile == null ||
                          _isCompatibleWithoutBenchmark(qnnProfile))) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Android NPU is compatible on this device and can already be used. Run the backend check to refresh saved status here.',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                  const SizedBox(height: 8),
                  ...visibleBackends.map(
                    (backend) => _BenchmarkTile(
                      backend: backend,
                      record: profileByBackend[backend],
                      isSelected: selectedBackend == backend,
                      isBest:
                          bestBenchmarkProfile?.backendType == backend.value,
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
      loading: () => const _SectionCard(
        title: 'AI',
        child: Padding(
          padding: EdgeInsets.all(12),
          child: LinearProgressIndicator(),
        ),
      ),
      error: (error, _) => _SectionCard(
        title: 'AI',
        child: Text('Failed to load AI settings: $error'),
      ),
    );
  }

  void _showOverridePicker(
    BuildContext parentContext,
    WidgetRef ref,
    List<AiBackendType> visibleBackends,
    Map<AiBackendType, AiRuntimeProfileRecord> profileByBackend,
    AiRuntimeSelectionRecord? selection,
    String? activeModelId,
  ) {
    showDialog<void>(
      context: parentContext,
      builder: (dialogContext) {
        return AppDialogShell(
          title: 'Select Backend',
          icon: Icons.tune_rounded,
          maxWidth: 560,
          maxHeight: 560,
          bodyPadding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
          child: ListView(
            shrinkWrap: true,
            children: [
              ListTile(
                title: const Text('Auto'),
                subtitle: const Text('Use the ranked backend winner'),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
                trailing: selection?.manualOverrideBackend == null
                    ? const Icon(Icons.check)
                    : null,
                onTap: () {
                  Navigator.pop(dialogContext);
                  _runAction(
                    parentContext,
                    () => ref.read(aiRuntimeManagerProvider).resetToAuto(),
                    pendingMessage: 'Resetting backend override to Auto...',
                    successMessage: 'AI backend reset to Auto.',
                  );
                },
              ),
              for (final backend in visibleBackends)
                _BackendOverrideTile(
                  backend: backend,
                  record: profileByBackend[backend],
                  isSelected: selection?.manualOverrideBackend == backend.value,
                  onTap: profileByBackend[backend] == null ||
                          !isBackendUsableFromCompatibilityCheck(
                            modelId: activeModelId ?? '',
                            isAndroidPlatform: Platform.isAndroid,
                            backendType: backend,
                            available: profileByBackend[backend]!.available,
                            compatible: profileByBackend[backend]!.compatible,
                            successful: profileByBackend[backend]!.successful,
                          )
                      ? null
                      : () {
                          Navigator.pop(dialogContext);
                          _runAction(
                            parentContext,
                            () => ref
                                .read(aiRuntimeManagerProvider)
                                .setManualOverride(backend),
                            pendingMessage:
                                'Switching backend to ${backend.label}...',
                            successMessage: '${backend.label} selected.',
                          );
                        },
                ),
            ],
          ),
        );
      },
    );
  }

  void _showFallbackHistory(
    BuildContext context,
    List<AiRuntimeEventRecord> events,
  ) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('AI Runtime History'),
        content: SizedBox(
          width: 420,
          child: ListView(
            shrinkWrap: true,
            children: events
                .map(
                  (event) => ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(_historyTitle(event)),
                    subtitle: Text(
                      '${DateFormat('yyyy-MM-dd HH:mm').format(event.createdAt)}\n${_historyDetails(event)}',
                    ),
                  ),
                )
                .toList(growable: false),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  String _historyTitle(AiRuntimeEventRecord event) {
    switch (event.eventType) {
      case 'benchmark_cases':
        return '${_benchmarkLabelForEvent(event).toLowerCase()} cases';
      default:
        return event.eventType;
    }
  }

  String _historyDetails(AiRuntimeEventRecord event) {
    if (event.eventType != 'benchmark_cases') {
      return event.details;
    }
    try {
      final decoded = jsonDecode(event.details);
      if (decoded is! Map<String, dynamic>) {
        return event.details;
      }
      final benchmarkLabel = _benchmarkLabelForEvent(event);
      final benchmarkPlan = decoded['benchmark_plan'];
      final benchmarkCaseCount = decoded['benchmark_case_count'];
      final tinyRefine = decoded['tiny_refine_total_ms'];
      final passiveRefine = decoded['passive_refine_total_ms'];
      final actionableRefine = decoded['actionable_refine_total_ms'];
      final chatFirst = decoded['chat_first_token_ms'];
      final chatDecode = decoded['chat_decode_ms_per_token'];
      final chatTotal = decoded['chat_total_ms'];
      final action = decoded['action_extract_total_ms'];
      final ocr = decoded['ocr_action_extract_total_ms'];
      final parts = <String>[
        'Run type: $benchmarkLabel',
        if (benchmarkPlan != null) 'Plan: $benchmarkPlan',
        if (benchmarkCaseCount != null) 'Cases: $benchmarkCaseCount',
        if (tinyRefine != null) 'Tiny refine: $tinyRefine ms',
        if (passiveRefine != null) 'Passive refine: $passiveRefine ms',
        if (actionableRefine != null) 'Actionable refine: $actionableRefine ms',
        if (chatFirst != null) 'Chat first token: $chatFirst ms',
        if (chatDecode != null) 'Chat decode: $chatDecode ms/token',
        if (chatTotal != null) 'Short chat total: $chatTotal ms',
        if (action != null) 'Action extract: $action ms',
        if (ocr != null) 'OCR action extract: $ocr ms',
        'These are internal workloads, not one single chat-speed number.',
      ];
      return parts.join('\n');
    } catch (_) {
      return event.details;
    }
  }

  Future<void> _runAction(
    BuildContext context,
    Future<void> Function() action, {
    required String successMessage,
    String? pendingMessage,
    bool allowDismissWhileRunning = false,
  }) async {
    final messenger = ScaffoldMessenger.of(context);
    var loadingShown = false;
    var dialogStillOpen = false;
    if (pendingMessage != null && context.mounted) {
      loadingShown = true;
      dialogStillOpen = true;
      unawaited(
        showDialog<void>(
          context: context,
          barrierDismissible: allowDismissWhileRunning,
          builder: (dialogContext) => PopScope(
            canPop: allowDismissWhileRunning,
            child: AlertDialog(
              content: Row(
                children: [
                  const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2.4),
                  ),
                  const SizedBox(width: 16),
                  Expanded(child: Text(pendingMessage)),
                ],
              ),
            ),
          ),
        ).then((_) {
          dialogStillOpen = false;
        }),
      );
      await Future<void>.delayed(const Duration(milliseconds: 80));
    }

    try {
      await action();
      if (loadingShown && dialogStillOpen && context.mounted) {
        Navigator.of(context, rootNavigator: true).pop();
      }
      if (context.mounted) {
        messenger.showSnackBar(SnackBar(content: Text(successMessage)));
      }
    } catch (error) {
      if (loadingShown && dialogStillOpen && context.mounted) {
        Navigator.of(context, rootNavigator: true).pop();
      }
      if (context.mounted) {
        messenger.showSnackBar(SnackBar(content: Text('$error')));
      }
    }
  }
}

AiRuntimeEventRecord? _latestBenchmarkEvent(List<AiRuntimeEventRecord> events) {
  for (final event in events) {
    if (event.eventType == 'benchmark_cases') {
      return event;
    }
  }
  return null;
}

String _benchmarkLabelForEvent(AiRuntimeEventRecord event) {
  if (event.eventType != 'benchmark_cases') {
    return event.eventType;
  }
  try {
    final decoded = jsonDecode(event.details);
    if (decoded is Map<String, dynamic>) {
      final scope = decodeBenchmarkScope(decoded['benchmark_scope']);
      return benchmarkScopeLabel(scope);
    }
  } catch (_) {
    // Fall through to the default label.
  }
  return benchmarkScopeLabel(AiRuntimeBenchmarkScope.quick);
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({
    required this.selection,
    required this.calibrationState,
    required this.performanceMode,
    required this.selectedBackend,
    required this.benchmarkSummary,
    required this.workStatus,
    required this.androidBackendPlan,
    required this.activeModelId,
    required this.currentRuntimeVersion,
    required this.nativeRuntimeInfo,
    required this.deviceKey,
    required this.osVersion,
    required this.latestBenchmarkLabel,
  });

  final AiRuntimeSelectionRecord? selection;
  final AiCalibrationState calibrationState;
  final AiPerformanceMode performanceMode;
  final AiBackendType? selectedBackend;
  final AiBenchmarkSummary benchmarkSummary;
  final AiWorkSchedulerStatus? workStatus;
  final AiAndroidBackendPlan? androidBackendPlan;
  final String? activeModelId;
  final String currentRuntimeVersion;
  final Map<String, Object?> nativeRuntimeInfo;
  final String deviceKey;
  final String osVersion;
  final String? latestBenchmarkLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final backendLabel = selection == null
        ? 'CPU (llama.cpp)'
        : AiBackendType.fromValue(selection!.selectedBackend).label;
    final chatBackend = selectedBackend;
    final noteBackend = chatBackend == null
        ? null
        : backgroundNoteBackendForSelection(
            modelId: activeModelId ?? '',
            selectedBackend: chatBackend,
            androidVulkanBf16ShadersEnabled:
                nativeAndroidVulkanBf16ShadersEnabled(nativeRuntimeInfo),
          );
    final lastBenchText = selection?.lastBenchAt == null
        ? 'No calibration yet'
        : DateFormat('yyyy-MM-dd HH:mm').format(selection!.lastBenchAt!);
    final laneLabel =
        workStatus?.parallelSupported == true ? 'Parallel lane' : 'Single lane';
    final activeWorkLabel = _buildActiveWorkLabel(workStatus);
    final benchmarkWinner = benchmarkSummary.benchmarkWinner;
    final benchmarkWinnerBackend = benchmarkSummary.benchmarkWinnerBackend;
    final benchmarkedBackendLabels = benchmarkSummary.benchmarkedBackends
        .map((backend) => backend.label)
        .toList(growable: false);
    final compatibleWithoutBenchmarkLabels = benchmarkSummary
        .compatibleWithoutBenchmarkBackends
        .map((backend) => backend.label)
        .toList(growable: false);
    final selectedTimingStatus = benchmarkSummary.selectedTimingStatus;
    final selectedCompatibleWithoutBenchmark =
        benchmarkSummary.selectedCompatibleWithoutBenchmark;
    final nativeBuildStamp =
        nativeRuntimeInfo['nativeBuildStamp']?.toString().trim();
    final nativeInfoAvailable = nativeRuntimeInfo['available'] == true;
    final nativeInfoError = nativeRuntimeInfo['error']?.toString().trim();
    final gemmaRenderer = nativeRuntimeInfo['gemma4TurnRenderer'] == true;
    final gemmaThoughtPrefix =
        nativeRuntimeInfo['gemma4AddsThoughtChannel'] == true;
    final nativeAbiVersion = nativeRuntimeInfo['nativeAbiVersion'];
    final androidBf16Shaders =
        nativeRuntimeInfo['androidVulkanBf16ShadersEnabled'];

    return _SectionCard(
      title: 'AI Runtime',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Selected backend: $backendLabel'),
          if (chatBackend != null) ...[
            const SizedBox(height: 4),
            Text('Chat backend: ${chatBackend.label}'),
          ],
          if (noteBackend != null) ...[
            const SizedBox(height: 4),
            Text(
              noteBackend == chatBackend
                  ? 'Note refinement backend: ${noteBackend.label}'
                  : 'Note refinement backend: ${noteBackend.label} for safer background processing',
            ),
          ],
          const SizedBox(height: 4),
          Text('Mode: ${performanceMode.label}'),
          const SizedBox(height: 4),
          Text('Execution: $laneLabel'),
          const SizedBox(height: 4),
          Text('Last calibration: $lastBenchText'),
          if (latestBenchmarkLabel != null) ...[
            const SizedBox(height: 4),
            Text('Latest timing run: $latestBenchmarkLabel'),
          ],
          const SizedBox(height: 4),
          const Text('App build: $mindFlowAppVersion ($mindFlowBuildStamp)'),
          const SizedBox(height: 4),
          Text('Runtime check: $currentRuntimeVersion'),
          const SizedBox(height: 4),
          const Text('Prompt contract: $aiPromptVersion'),
          const SizedBox(height: 4),
          Text(
            nativeBuildStamp == null || nativeBuildStamp.isEmpty
                ? 'Native build: missing ai_runtime_info proof'
                : 'Native build: $nativeBuildStamp',
          ),
          if (nativeAbiVersion != null) ...[
            const SizedBox(height: 4),
            Text('Native ABI: $nativeAbiVersion'),
          ],
          const SizedBox(height: 4),
          Text(
            'Gemma renderer: ${gemmaRenderer ? 'turn renderer present' : 'not proven'}; thought prefix: ${gemmaThoughtPrefix ? 'enabled' : 'off'}',
            style: theme.textTheme.bodySmall,
          ),
          if (androidBf16Shaders != null) ...[
            const SizedBox(height: 4),
            Text(
              'Android Vulkan BF16 shaders: ${androidBf16Shaders == true ? 'enabled' : 'off'}',
              style: theme.textTheme.bodySmall,
            ),
          ],
          if (!nativeInfoAvailable && nativeInfoError != null) ...[
            const SizedBox(height: 4),
            Text(nativeInfoError, style: theme.textTheme.bodySmall),
          ],
          const SizedBox(height: 4),
          Text('Device key: $deviceKey', style: theme.textTheme.bodySmall),
          const SizedBox(height: 4),
          Text('OS: $osVersion', style: theme.textTheme.bodySmall),
          const SizedBox(height: 4),
          Text(
            'Scenario load cap: $aiScenarioLoadQueueCap; load wave size: $aiScenarioLoadWaveSize; bundled fonts: on',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 4),
          Text(
            'Device profile rows: ${benchmarkSummary.visibleProfileRows}/${benchmarkSummary.totalProfileRows}',
          ),
          const SizedBox(height: 4),
          Text('Selected timing row: $selectedTimingStatus'),
          if (selectedCompatibleWithoutBenchmark) ...[
            const SizedBox(height: 4),
            Text(
              'Selected from a compatibility probe. CPU-vs-GPU timing numbers are not saved yet; run speed benchmark to measure them.',
              style: theme.textTheme.bodySmall,
            ),
          ],
          if (benchmarkSummary.staleProfileRows > 0) ...[
            const SizedBox(height: 4),
            Text(
              '${benchmarkSummary.staleProfileRows} older backend row${benchmarkSummary.staleProfileRows == 1 ? '' : 's'} are stored but hidden from current ranking.',
              style: theme.textTheme.bodySmall,
            ),
          ],
          if (benchmarkSummary.missingRowReason != null) ...[
            const SizedBox(height: 4),
            Text(
              benchmarkSummary.missingRowReason!,
              style: theme.textTheme.bodySmall,
            ),
          ],
          if (benchmarkedBackendLabels.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              'Benchmarked backends: ${benchmarkedBackendLabels.join(', ')}',
            ),
          ],
          if (compatibleWithoutBenchmarkLabels.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              'Compatible but not benchmarked yet: ${compatibleWithoutBenchmarkLabels.join(', ')}',
            ),
          ],
          if (Platform.isAndroid) ...[
            const SizedBox(height: 8),
            Text(
              'Android acceleration depends on what this build and this phone actually support. CPU, Vulkan, and Android NPU results are shown below with the exact availability reason for each backend.',
              style: theme.textTheme.bodySmall,
            ),
            if ((androidBackendPlan?.vulkanReady == true ||
                    androidBackendPlan?.qnnReady == true) &&
                compatibleWithoutBenchmarkLabels.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                'Compatibility has already been verified for those backends. Auto mode and Choose backend can use them now; run speed benchmark for CPU-vs-GPU timing numbers.',
                style: theme.textTheme.bodySmall,
              ),
            ],
          ],
          if (benchmarkSummary.selectedProfile != null) ...[
            const SizedBox(height: 4),
            Text(
              workStatus?.parallelSupported == true
                  ? 'Parallel AI is enabled for this model on this device.'
                  : 'Parallel AI stays limited until this model/device combination has enough headroom.',
              style: theme.textTheme.bodySmall,
            ),
          ],
          if (activeWorkLabel != null) ...[
            const SizedBox(height: 4),
            Text('Active work: $activeWorkLabel'),
          ],
          if (benchmarkWinner != null && benchmarkWinnerBackend != null) ...[
            const SizedBox(height: 8),
            Text(
              selectedBackend == benchmarkWinnerBackend
                  ? 'Benchmark winner: ${benchmarkWinnerBackend.label}'
                  : 'Benchmark winner: ${benchmarkWinnerBackend.label} (current backend: $backendLabel)',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 4),
            Text(
              _buildBenchmarkSummary(
                benchmarkWinner,
                backend: benchmarkWinnerBackend,
              ),
              style: theme.textTheme.bodySmall,
            ),
          ] else if (benchmarkSummary.hasVisibleProfiles) ...[
            const SizedBox(height: 8),
            Text(
              compatibleWithoutBenchmarkLabels.isNotEmpty
                  ? 'Compatibility is verified for some backends. Auto mode can use them now, and speed benchmark saves timing results.'
                  : 'Benchmark data is available, but no backend finished successfully yet. Check the backend rows below for the exact reason on each backend.',
              style: theme.textTheme.bodySmall,
            ),
          ] else if (selection?.lastBenchAt != null) ...[
            const SizedBox(height: 8),
            Text(
              'A backend-check timestamp exists, but no backend rows are visible for the current runtime profile yet. Run the backend check again to refresh the details here.',
              style: theme.textTheme.bodySmall,
            ),
          ],
          if (selection?.selectionReason != null &&
              selection!.selectionReason.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(selection!.selectionReason, style: theme.textTheme.bodySmall),
          ],
          if (calibrationState == AiCalibrationState.running) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: theme.colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                'AI optimizing in background',
                style: TextStyle(color: theme.colorScheme.onPrimaryContainer),
              ),
            ),
          ],
          if (workStatus?.backgroundPausedForInteractive == true) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: theme.colorScheme.secondaryContainer,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                'Background AI is paused for chat',
                style: TextStyle(color: theme.colorScheme.onSecondaryContainer),
              ),
            ),
          ],
        ],
      ),
    );
  }

  String? _buildActiveWorkLabel(AiWorkSchedulerStatus? status) {
    final activeTypes = status?.activeWorkTypes;
    if (activeTypes == null || activeTypes.isEmpty) {
      return null;
    }
    return activeTypes.map(_labelForWorkType).join(', ');
  }

  String _labelForWorkType(AiWorkType workType) {
    switch (workType) {
      case AiWorkType.chatInteractive:
        return 'Chat';
      case AiWorkType.noteRefine:
        return 'Note refine';
      case AiWorkType.noteRetry:
        return 'Note retry';
      case AiWorkType.benchmark:
        return 'Benchmark';
      case AiWorkType.warmup:
        return 'Warmup';
    }
  }

  String _buildBenchmarkSummary(
    AiRuntimeProfileRecord record, {
    AiBackendType? backend,
  }) {
    final benchmarkNote = aiRuntimeProfileBenchmarkNote(record);
    if (_isCompatibleWithoutBenchmark(record)) {
      final backendLabel = backend?.label ?? 'This backend';
      return '$backendLabel is compatible on this device, but no saved timing result exists yet. Run speed benchmark to measure it.';
    }
    if (!record.available) {
      return 'Latest result: ${record.failureReason ?? 'Backend unavailable'}';
    }
    if (!record.compatible) {
      return 'Latest result: ${record.failureReason ?? 'Backend incompatible'}';
    }
    if (!record.successful) {
      return 'Latest result: ${record.failureReason ?? 'Benchmark failed'}';
    }
    if (!_hasTokenTiming(record)) {
      final backendLabel = backend?.label ?? 'this backend';
      return 'Latest result for $backendLabel: timing incomplete. The benchmark finished without generated timing tokens, so chat-start and decode numbers are not valid. Refine ${record.promptMs} ms | action extract ${record.realisticCaseMs} ms';
    }
    final estimatedShortChatMs =
        record.firstTokenMs + (record.decodeMsPerToken * 10).round();
    final backendLabel = backend?.label ?? 'this backend';
    final summary =
        'Latest result for $backendLabel: backend score ${record.score.toStringAsFixed(1)} | refine ${record.promptMs} ms | chat starts in ${record.firstTokenMs} ms | estimated short chat ~$estimatedShortChatMs ms | action extract ${record.realisticCaseMs} ms';
    if (benchmarkNote == null) {
      return summary;
    }
    return '$summary | $benchmarkNote';
  }
}

class _ModelTile extends StatelessWidget {
  const _ModelTile({
    required this.model,
    required this.isActive,
    required this.unsupportedReason,
    required this.onUnsupportedTap,
    required this.onInstall,
    required this.onActivate,
    required this.onRemove,
  });

  final AiManagedModel model;
  final bool isActive;
  final String? unsupportedReason;
  final VoidCallback? onUnsupportedTap;
  final VoidCallback? onInstall;
  final VoidCallback? onActivate;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final subtitleParts = <String>[
      model.quantization,
      _formatBytes(model.expectedSizeBytes),
      _installLabel(model.installState, installSource: model.installSource),
      if (isActive) 'Active',
      if (unsupportedReason != null) 'Unsupported in current engine',
      if (model.installSource == 'bundled_asset') 'Bundled local package',
      if (model.installSource == 'manual_local_file') 'Managed local model',
    ];

    return Column(
      children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(model.displayName),
          subtitle: Text(subtitleParts.join(' • ')),
          trailing: Wrap(
            spacing: 8,
            children: [
              if (onInstall != null)
                OutlinedButton(
                  onPressed: onInstall,
                  child: Text(
                    model.installSource == 'manual_local_file'
                        ? 'Verify'
                        : 'Install',
                  ),
                ),
              if (isActive)
                const FilledButton.tonal(onPressed: null, child: Text('In use'))
              else if (unsupportedReason != null)
                FilledButton.tonal(
                  onPressed: onUnsupportedTap,
                  child: const Text('Use'),
                )
              else if (onActivate != null)
                FilledButton.tonal(
                  onPressed: onActivate,
                  child: const Text('Use'),
                ),
              if (onRemove != null)
                IconButton(
                  onPressed: onRemove,
                  icon: const Icon(Icons.delete_outline),
                ),
            ],
          ),
        ),
        if (model.installSource == 'manual_local_file')
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                unsupportedReason ??
                    (AiModelInstallState.isReady(model.installState)
                        ? 'Gemma is ready in app storage. You can switch to it now like the main AI model.'
                        : 'Gemma is not bundled in this build. Copy it into app storage, then tap Verify.'),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          ),
        if (AiModelInstallState.isBusy(model.installState))
          const Padding(
            padding: EdgeInsets.only(bottom: 12),
            child: LinearProgressIndicator(),
          ),
      ],
    );
  }
}

void _showUnsupportedModelDialog(
  BuildContext context,
  String modelDisplayName,
  String reason,
) {
  showDialog<void>(
    context: context,
    builder: (context) {
      return AlertDialog(
        title: Text('$modelDisplayName is not usable here'),
        content: Text(reason),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      );
    },
  );
}

class _BenchmarkTile extends StatelessWidget {
  const _BenchmarkTile({
    required this.backend,
    required this.record,
    required this.isSelected,
    required this.isBest,
  });

  final AiBackendType backend;
  final AiRuntimeProfileRecord? record;
  final bool isSelected;
  final bool isBest;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final estimatedShortChatMs = record == null
        ? null
        : record!.firstTokenMs + (record!.decodeMsPerToken * 10).round();
    final benchmarkNote =
        record == null ? null : aiRuntimeProfileBenchmarkNote(record!);
    final subtitle = switch (record) {
      null =>
        'Run backend check to see whether this phone exposes this backend.',
      _ when _isCompatibleWithoutBenchmark(record!) =>
        'Compatible on this device. AI can use it now. Run speed benchmark to measure timing here.',
      _ when !record!.available => record!.failureReason ?? 'Unavailable',
      _ when !record!.compatible => record!.failureReason ?? 'Incompatible',
      _ when !record!.successful => record!.failureReason ?? 'Benchmark failed',
      _ when !_hasTokenTiming(record!) =>
        'Timing incomplete. This benchmark generated no timing tokens, so zero chat/decode values are ignored. Refine ${record!.promptMs} ms | action extract ${record!.realisticCaseMs} ms',
      _ =>
        'Backend score ${record!.score.toStringAsFixed(1)} | refine ${record!.promptMs} ms | chat starts ${record!.firstTokenMs} ms | short chat ~$estimatedShortChatMs ms | action extract ${record!.realisticCaseMs} ms',
    };
    final displaySubtitle =
        benchmarkNote == null ? subtitle : '$subtitle\n$benchmarkNote';

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(backend.label, style: theme.textTheme.titleSmall),
              ),
              if (isBest) ...[
                const SizedBox(width: 8),
                _BenchmarkBadge(
                  label: 'Winner',
                  backgroundColor: theme.colorScheme.primaryContainer,
                  foregroundColor: theme.colorScheme.onPrimaryContainer,
                ),
              ],
              if (isSelected) ...[
                const SizedBox(width: 8),
                _BenchmarkBadge(
                  label: 'In use',
                  backgroundColor: theme.colorScheme.secondaryContainer,
                  foregroundColor: theme.colorScheme.onSecondaryContainer,
                ),
              ],
            ],
          ),
          const SizedBox(height: 4),
          Text(displaySubtitle, style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }
}

class _BenchmarkBadge extends StatelessWidget {
  const _BenchmarkBadge({
    required this.label,
    required this.backgroundColor,
    required this.foregroundColor,
  });

  final String label;
  final Color backgroundColor;
  final Color foregroundColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: Theme.of(
          context,
        ).textTheme.labelSmall?.copyWith(color: foregroundColor),
      ),
    );
  }
}

class _BackendOverrideTile extends StatelessWidget {
  const _BackendOverrideTile({
    required this.backend,
    required this.record,
    required this.isSelected,
    required this.onTap,
  });

  final AiBackendType backend;
  final AiRuntimeProfileRecord? record;
  final bool isSelected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final isEnabled = onTap != null;
    return ListTile(
      title: Text(backend.label),
      subtitle: Text(
        record == null
            ? 'Run backend check to see whether this phone exposes this backend.'
            : _isCompatibleWithoutBenchmark(record!)
                ? 'Compatible on this device. You can choose it now; speed benchmark refreshes timing results.'
                : !record!.available
                    ? (record!.failureReason ?? 'Unavailable')
                    : !record!.compatible
                        ? (record!.failureReason ?? 'Incompatible')
                        : !record!.successful
                            ? (record!.failureReason ?? 'Benchmark failed')
                            : 'Ready from the latest backend check',
      ),
      trailing: isSelected ? const Icon(Icons.check) : null,
      enabled: isEnabled,
      onTap: onTap,
    );
  }
}

String _installLabel(String installState, {String? installSource}) {
  switch (installState) {
    case AiModelInstallState.ready:
      return 'Ready';
    case AiModelInstallState.downloading:
      return 'Downloading';
    case AiModelInstallState.downloaded:
      return 'Downloaded';
    case AiModelInstallState.verifying:
      return installSource == 'manual_local_file' ? 'Verifying' : 'Installing';
    case AiModelInstallState.failed:
      return installSource == 'manual_local_file'
          ? 'Local file missing'
          : 'Install failed';
    case AiModelInstallState.updateAvailable:
      return 'Update available';
    case AiModelInstallState.notDownloaded:
    default:
      return installSource == 'manual_local_file'
          ? 'Waiting for local file'
          : 'Not installed';
  }
}

String _formatBytes(int bytes) {
  final mb = bytes / (1024 * 1024);
  if (mb >= 1024) {
    return '${(mb / 1024).toStringAsFixed(1)} GB';
  }
  return '${mb.toStringAsFixed(0)} MB';
}

bool _hasTokenTiming(AiRuntimeProfileRecord record) {
  return aiRuntimeProfileHasTokenTiming(record);
}

bool _isCompatibleWithoutBenchmark(AiRuntimeProfileRecord record) {
  return aiRuntimeProfileIsCompatibleWithoutBenchmark(record);
}

List<AiBackendType> _visibleBackendsForCurrentPlatform() {
  if (Platform.isIOS) {
    return const <AiBackendType>[
      AiBackendType.llamaCpu,
      AiBackendType.iosCoreMlCpuOnly,
      AiBackendType.iosCoreMlCpuGpu,
      AiBackendType.iosCoreMlCpuNe,
      AiBackendType.iosCoreMlAll,
    ];
  }
  return const <AiBackendType>[
    AiBackendType.llamaCpu,
    AiBackendType.llamaVulkan,
    AiBackendType.androidQnnNpu,
  ];
}
