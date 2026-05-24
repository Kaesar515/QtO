import 'dart:convert';
import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mind_flow/ai/ai_model_download_manager.dart';
import 'package:mind_flow/ai/application/ai_cooling_status.dart';
import 'package:mind_flow/ai/application/ai_model_runtime_policy.dart';
import 'package:mind_flow/ai/application/ai_note_processor.dart';
import 'package:mind_flow/ai/application/ai_runtime_control.dart';
import 'package:mind_flow/ai/application/ai_runtime_contract.dart';
import 'package:mind_flow/ai/application/ai_note_scenario_runner.dart';
import 'package:mind_flow/ai/application/ai_thermal_guard.dart';
import 'package:intl/intl.dart';
import 'package:mind_flow/ai/application/ai_work_scheduler.dart';
import 'package:mind_flow/ai/application/ai_runtime_manager.dart';
import 'package:mind_flow/ai/model_presentation.dart';
import 'package:mind_flow/ai/domain/ai_runtime_capabilities.dart';
import 'package:mind_flow/ai/domain/entities/ai_backend_type.dart';
import 'package:mind_flow/ai/domain/entities/ai_calibration_state.dart';
import 'package:mind_flow/ai/domain/entities/ai_litert_executor_preference.dart';
import 'package:mind_flow/ai/domain/entities/ai_performance_mode.dart';
import 'package:mind_flow/ai/model_library_catalog.dart';
import 'package:mind_flow/ai/model_install_state.dart';
import 'package:mind_flow/ai/model_install_source.dart';
import 'package:mind_flow/app_build_info.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/l10n/app_l10n.dart';
import 'package:mind_flow/platform/thermal_guard_service.dart';
import 'package:mind_flow/theme/app_theme.dart';
import 'package:mind_flow/ui/components/app_dialog_shell.dart';
import 'package:mind_flow/ui/components/ai_runtime_control_confirmation_dialog.dart';
import 'package:mind_flow/ui/components/app_top_notification.dart';
import 'package:mind_flow/ui/state/ai_runtime_action_feedback.dart';
import 'package:mind_flow/ui/state/ai_runtime_localizations.dart';

class AiSettingsSection extends ConsumerWidget {
  const AiSettingsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final l10n = appL10n(context);
    final modelsAsync = ref.watch(aiRuntimeModelsProvider);
    final activeModelAsync = ref.watch(aiRuntimeActiveModelProvider);
    final selectionAsync = ref.watch(aiRuntimeSelectionProvider);
    final profilesAsync = ref.watch(aiRuntimeProfilesProvider);
    final allProfilesAsync = ref.watch(aiRuntimeAllProfilesProvider);
    final benchmarkSummaryAsync = ref.watch(aiRuntimeBenchmarkSummaryProvider);
    final eventsAsync = ref.watch(aiRuntimeEventsProvider);
    final workStatusAsync = ref.watch(aiRuntimeWorkStatusProvider);
    final runtimeControlStatusAsync = ref.watch(aiRuntimeControlStatusProvider);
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
        final runtimeControlStatus = runtimeControlStatusAsync.valueOrNull ??
            const AiRuntimeControlStatus(
              residency: AiRuntimeResidency.unloaded,
              backgroundQueuePaused: false,
            );
        final androidBackendPlan = androidBackendPlanAsync.valueOrNull;
        final nativeRuntimeInfo = runtimeManager.nativeRuntimeInfo();
        final backendModelId = activeModel?.modelId ??
            (models.isEmpty ? null : models.first.modelId);
        final visibleBackends = backendModelId == null
            ? _visibleBackendsForCurrentPlatform()
            : backendsForModelIdInCurrentRuntime(
                modelId: backendModelId,
                nativeRuntimeInfo: nativeRuntimeInfo,
                isAndroidPlatform: !Platform.isIOS,
                isIosPlatform: Platform.isIOS,
              );
        final profileByBackend = {
          for (final profile in profiles)
            AiBackendType.fromValue(profile.backendType): profile,
        };
        final liteRtProfiles = profiles
            .where(
              (profile) =>
                  profile.backendType == AiBackendType.androidLiteRtLm.value,
            )
            .toList(growable: false);
        final liteRtProfilesByExecutor = <String, AiRuntimeProfileRecord>{};
        for (final profile in liteRtProfiles) {
          final executor =
              normalizeLiteRtRuntimeExecutor(profile.runtimeExecutor) ??
                  normalizeLiteRtRuntimeExecutor(
                    profile.requestedRuntimeExecutor,
                  ) ??
                  normalizeLiteRtRuntimeExecutor(profile.actualRuntimeExecutor);
          if (executor != null &&
              !liteRtProfilesByExecutor.containsKey(executor)) {
            liteRtProfilesByExecutor[executor] = profile;
          }
        }
        final selectedBackend = selection == null
            ? null
            : AiBackendType.fromValue(selection.selectedBackend);
        final effectiveBackend = selection == null || activeModel == null
            ? selectedBackend
            : effectiveSelectedBackendForCurrentRuntime(
                modelId: activeModel.modelId,
                selection: selection,
                currentProfileCount: profiles.length,
                nativeRuntimeInfo: nativeRuntimeInfo,
              );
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
        final activeRuntimeFamily = activeModel == null
            ? null
            : runtimeFamilyForModelIdOrThrow(activeModel.modelId);
        final liteRtDeepBenchmarkDisabled =
            activeRuntimeFamily == aiRuntimeFamilyLiteRtLm;
        final liteRtExecutorPreference =
            activeRuntimeFamily == aiRuntimeFamilyLiteRtLm
                ? AiLiteRtExecutorPreferenceX.fromValue(
                    selection?.selectedRuntimeExecutor,
                  )
                : null;
        final coolingStatus = ref.watch(aiCoolingStatusProvider);
        final runtimeControlPresentation = deriveAiRuntimeControlPresentation(
          controlStatus: runtimeControlStatus,
          coolingStatus: coolingStatus,
          workStatus: workStatus,
        );

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _StatusCard(
              selection: selection,
              calibrationState: calibrationState,
              performanceMode: performanceMode,
              selectedBackend: selectedBackend,
              effectiveBackend: effectiveBackend,
              benchmarkSummary: benchmarkSummary,
              profiles: profiles,
              workStatus: workStatus,
              androidBackendPlan: androidBackendPlan,
              activeModel: activeModel,
              activeModelId: activeModel?.modelId,
              currentRuntimeVersion: aiRuntimeCalibrationVersion,
              nativeRuntimeInfo: nativeRuntimeInfo,
              deviceKey: runtimeManager.deviceKey,
              osVersion: runtimeManager.osVersion,
              latestBenchmarkLabel: latestBenchmarkEvent == null
                  ? null
                  : _benchmarkLabelForEvent(latestBenchmarkEvent),
            ),
            const SizedBox(height: 12),
            if (androidBackendPlan != null) ...[
              const SizedBox(height: 12),
              _SectionCard(
                title: localizedText(
                  context,
                  en: 'Device Acceleration',
                  ar: 'ØªØ³Ø±ÙŠØ¹ Ø§Ù„Ø¬Ù‡Ø§Ø²',
                  de: 'GerÃ¤tebeschleunigung',
                  ru: 'Ð£ÑÐºÐ¾Ñ€ÐµÐ½Ð¸Ðµ ÑƒÑÑ‚Ñ€Ð¾Ð¹ÑÑ‚Ð²Ð°',
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      androidBackendPlan.headline,
                      style: theme.textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 10),
                    Theme(
                      data: Theme.of(context).copyWith(
                        dividerColor: Colors.transparent,
                      ),
                      child: ExpansionTile(
                        tilePadding: EdgeInsets.zero,
                        childrenPadding: EdgeInsets.zero,
                        title: Text(
                          localizedText(
                            context,
                            en: 'View acceleration details',
                            ar: 'Ø¹Ø±Ø¶ ØªÙØ§ØµÙŠÙ„ Ø§Ù„ØªØ³Ø±ÙŠØ¹',
                            de: 'Beschleunigungsdetails anzeigen',
                            ru: 'ÐŸÐ¾ÐºÐ°Ð·Ð°Ñ‚ÑŒ Ð´ÐµÑ‚Ð°Ð»Ð¸ ÑƒÑÐºÐ¾Ñ€ÐµÐ½Ð¸Ñ',
                          ),
                        ),
                        children: [
                          const SizedBox(height: 4),
                          Text(
                            localizedText(
                              context,
                              en: 'Detected GPU family: ${androidGpuFamilyLabel(androidBackendPlan.gpuFamily)}',
                              ar: 'ÙØ¦Ø© Ø§Ù„Ù…Ø¹Ø§Ù„Ø¬ Ø§Ù„Ø±Ø³ÙˆÙ…ÙŠ Ø§Ù„Ù…ÙƒØªØ´ÙØ©: ${androidGpuFamilyLabel(androidBackendPlan.gpuFamily)}',
                              de: 'Erkannte GPU-Familie: ${androidGpuFamilyLabel(androidBackendPlan.gpuFamily)}',
                              ru: 'ÐžÐ±Ð½Ð°Ñ€ÑƒÐ¶ÐµÐ½Ð½Ð¾Ðµ ÑÐµÐ¼ÐµÐ¹ÑÑ‚Ð²Ð¾ GPU: ${androidGpuFamilyLabel(androidBackendPlan.gpuFamily)}',
                            ),
                            style: theme.textTheme.bodySmall,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            localizedText(
                              context,
                              en: 'Recommended backend: ${androidBackendPlan.preferredBackend.label}',
                              ar: 'Ø§Ù„ÙˆØ§Ø¬Ù‡Ø© Ø§Ù„Ù…ÙˆØµÙ‰ Ø¨Ù‡Ø§: ${androidBackendPlan.preferredBackend.label}',
                              de: 'Empfohlenes Backend: ${androidBackendPlan.preferredBackend.label}',
                              ru: 'Ð ÐµÐºÐ¾Ð¼ÐµÐ½Ð´ÑƒÐµÐ¼Ñ‹Ð¹ Ð±ÑÐºÐµÐ½Ð´: ${androidBackendPlan.preferredBackend.label}',
                            ),
                            style: theme.textTheme.bodySmall,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            localizedText(
                              context,
                              en: 'Driver / API: ${androidBackendPlan.driverApiLabel}',
                              ar: 'Ø¨Ø±Ù†Ø§Ù…Ø¬ Ø§Ù„ØªØ´ØºÙŠÙ„ / Ø§Ù„ÙˆØ§Ø¬Ù‡Ø©: ${androidBackendPlan.driverApiLabel}',
                              de: 'Treiber / API: ${androidBackendPlan.driverApiLabel}',
                              ru: 'Ð”Ñ€Ð°Ð¹Ð²ÐµÑ€ / API: ${androidBackendPlan.driverApiLabel}',
                            ),
                            style: theme.textTheme.bodySmall,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            androidBackendPlan.details,
                            style: theme.textTheme.bodySmall,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            localizedText(
                              context,
                              en: 'GPU path: ${androidBackendPlan.vulkanStatus}',
                              ar: 'Ù…Ø³Ø§Ø± Ø§Ù„Ù…Ø¹Ø§Ù„Ø¬ Ø§Ù„Ø±Ø³ÙˆÙ…ÙŠ: ${androidBackendPlan.vulkanStatus}',
                              de: 'GPU-Pfad: ${androidBackendPlan.vulkanStatus}',
                              ru: 'ÐŸÑƒÑ‚ÑŒ GPU: ${androidBackendPlan.vulkanStatus}',
                            ),
                            style: theme.textTheme.bodySmall,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            localizedText(
                              context,
                              en: 'NPU path: ${androidBackendPlan.qnnStatus}',
                              ar: 'Ù…Ø³Ø§Ø± ÙˆØ­Ø¯Ø© Ø§Ù„Ù…Ø¹Ø§Ù„Ø¬Ø© Ø§Ù„Ø¹ØµØ¨ÙŠØ©: ${androidBackendPlan.qnnStatus}',
                              de: 'NPU-Pfad: ${androidBackendPlan.qnnStatus}',
                              ru: 'ÐŸÑƒÑ‚ÑŒ NPU: ${androidBackendPlan.qnnStatus}',
                            ),
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 12),
            _SectionCard(
              title: localizedText(
                context,
                en: 'Models',
                ar: 'Ø§Ù„Ù†Ù…Ø§Ø°Ø¬',
                de: 'Modelle',
                ru: 'ÐœÐ¾Ð´ÐµÐ»Ð¸',
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    localizedText(
                      context,
                      en: 'The active local model depends on what this phone can verify. Faster backends stay active only after runtime checks pass.',
                      ar: 'Gemma 4 E2B Ù‡Ùˆ Ø§Ù„Ù†Ù…ÙˆØ°Ø¬ Ø§Ù„Ù…Ø­Ù„ÙŠ Ø§Ù„Ù†Ø´Ø·. ØªØ¸Ù‡Ø± Ø§Ù„Ù…Ø³Ø§Ø±Ø§Øª Ø§Ù„Ø£Ø³Ø±Ø¹ ÙÙ‚Ø· Ø¨Ø¹Ø¯ Ø£Ù† ÙŠØªØ­Ù‚Ù‚ Ù‡Ø°Ø§ Ø§Ù„Ù‡Ø§ØªÙ Ù…Ù†Ù‡Ø§.',
                      de: 'Gemma 4 E2B ist das aktive lokale Modell. Schnellere Backends erscheinen erst, wenn dieses GerÃ¤t sie bestÃ¤tigt.',
                      ru: 'Gemma 4 E2B â€” Ð°ÐºÑ‚Ð¸Ð²Ð½Ð°Ñ Ð»Ð¾ÐºÐ°Ð»ÑŒÐ½Ð°Ñ Ð¼Ð¾Ð´ÐµÐ»ÑŒ. Ð‘Ð¾Ð»ÐµÐµ Ð±Ñ‹ÑÑ‚Ñ€Ñ‹Ðµ Ð¿ÑƒÑ‚Ð¸ Ð¿Ð¾ÑÐ²ÑÑ‚ÑÑ Ñ‚Ð¾Ð»ÑŒÐºÐ¾ Ð¿Ð¾ÑÐ»Ðµ Ð¿Ñ€Ð¾Ð²ÐµÑ€ÐºÐ¸ Ð½Ð° ÑÑ‚Ð¾Ð¼ ÑƒÑÑ‚Ñ€Ð¾Ð¹ÑÑ‚Ð²Ðµ.',
                    ),
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 12),
                  for (final model in models.where(
                    (model) => model.modelId != 'gemma-4-e2b-it-q4_k_m',
                  ))
                    () {
                      final unsupportedReason =
                          unsupportedReasonForModelIdInCurrentRuntime(
                        modelId: model.modelId,
                        nativeRuntimeInfo: nativeRuntimeInfo,
                      );
                      final hasInstalledPath =
                          model.installedPath?.trim().isNotEmpty ?? false;
                      final hasPartialDownload =
                          (model.downloadedBytes ?? 0) > 0;
                      final hasConfiguredAppManagedSource =
                          model.installSource !=
                                  AiModelInstallSource.appManagedDownload ||
                              aiManagedModelHasConfiguredDownloadSource(model);
                      final needsManualVerification = model.installSource ==
                              AiModelInstallSource.manualLocalFile &&
                          !hasInstalledPath;
                      final canActivateModel = unsupportedReason == null &&
                          activeModel?.modelId != model.modelId &&
                          (model.isPreinstalled ||
                              (AiModelInstallState.isReady(
                                    model.installState,
                                  ) &&
                                  (model.installSource !=
                                          AiModelInstallSource
                                              .manualLocalFile ||
                                      hasInstalledPath)));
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
                                hasConfiguredAppManagedSource &&
                                (!AiModelInstallState.isReady(
                                      model.installState,
                                    ) ||
                                    needsManualVerification) &&
                                !AiModelInstallState.isBusy(model.installState)
                            ? () => _runAction(
                                  context,
                                  () => ref
                                      .read(aiRuntimeManagerProvider)
                                      .installModel(model.modelId),
                                  pendingMessage: model.installSource ==
                                          AiModelInstallSource.manualLocalFile
                                      ? 'Verifying ${model.displayName} in local app storage...'
                                      : model.installSource ==
                                              AiModelInstallSource
                                                  .appManagedDownload
                                          ? null
                                          : 'Installing ${model.displayName} from the local app package...',
                                  successMessage: model.installSource ==
                                          AiModelInstallSource.manualLocalFile
                                      ? '${model.displayName} is ready.'
                                      : model.installSource ==
                                              AiModelInstallSource
                                                  .appManagedDownload
                                          ? null
                                          : '${model.displayName} installed.',
                                )
                            : null,
                        onActivate: canActivateModel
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
                                !(model.isActive &&
                                    AiModelInstallState.isReady(
                                      model.installState,
                                    )) &&
                                (AiModelInstallState.isReady(
                                      model.installState,
                                    ) ||
                                    hasPartialDownload ||
                                    (model.installSource ==
                                            AiModelInstallSource
                                                .appManagedDownload &&
                                        (model.installState ==
                                                AiModelInstallState.failed ||
                                            AiModelInstallState.isBusy(
                                              model.installState,
                                            )))))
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
              title: localizedText(
                context,
                en: 'Performance Mode',
                ar: 'ÙˆØ¶Ø¹ Ø§Ù„Ø£Ø¯Ø§Ø¡',
                de: 'Leistungsmodus',
                ru: 'Ð ÐµÐ¶Ð¸Ð¼ Ð¿Ñ€Ð¾Ð¸Ð·Ð²Ð¾Ð´Ð¸Ñ‚ÐµÐ»ÑŒÐ½Ð¾ÑÑ‚Ð¸',
              ),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: AiPerformanceMode.values
                    .map(
                      (mode) => ChoiceChip(
                        label: Text(_performanceModeLabel(context, mode)),
                        selected: performanceMode == mode,
                        onSelected: (_) => _runAction(
                          context,
                          () => ref
                              .read(aiRuntimeManagerProvider)
                              .setPerformanceMode(mode),
                          pendingMessage: localizedText(
                            context,
                            en: 'Applying ${_performanceModeLabel(context, mode).toLowerCase()} mode...',
                            ar: 'Ø¬Ø§Ø±Ù ØªØ·Ø¨ÙŠÙ‚ ÙˆØ¶Ø¹ ${_performanceModeLabel(context, mode)}...',
                            de: 'Modus ${_performanceModeLabel(context, mode)} wird angewendet...',
                            ru: 'ÐŸÑ€Ð¸Ð¼ÐµÐ½ÑÐµÑ‚ÑÑ Ñ€ÐµÐ¶Ð¸Ð¼ ${_performanceModeLabel(context, mode)}...',
                          ),
                          successMessage: localizedText(
                            context,
                            en: '${_performanceModeLabel(context, mode)} selected.',
                            ar: 'ØªÙ… Ø§Ø®ØªÙŠØ§Ø± ${_performanceModeLabel(context, mode)}.',
                            de: '${_performanceModeLabel(context, mode)} ausgewÃ¤hlt.',
                            ru: 'Ð’Ñ‹Ð±Ñ€Ð°Ð½ Ñ€ÐµÐ¶Ð¸Ð¼ ${_performanceModeLabel(context, mode)}.',
                          ),
                        ),
                      ),
                    )
                    .toList(growable: false),
              ),
            ),
            const SizedBox(height: 12),
            if (activeRuntimeFamily == aiRuntimeFamilyLiteRtLm) ...[
              _SectionCard(
                title: 'LiteRT Executor',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      activeModel?.modelId == 'gemma-3-1b-it-litert-lm'
                          ? 'Choose the preferred LiteRT path here. Gemma 3 starts on CPU by default.'
                          : 'Choose the preferred LiteRT path here. Auto keeps GPU first with CPU fallback.',
                      style: theme.textTheme.bodySmall,
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: AiLiteRtExecutorPreference.values
                          .map(
                            (preference) => ChoiceChip(
                              label: Text(
                                switch (preference) {
                                  AiLiteRtExecutorPreference.auto => 'Auto',
                                  AiLiteRtExecutorPreference.cpu => 'CPU',
                                  AiLiteRtExecutorPreference.gpu => 'GPU',
                                },
                              ),
                              selected: liteRtExecutorPreference == preference,
                              onSelected: (_) => _runAction(
                                context,
                                () => ref
                                    .read(aiRuntimeManagerProvider)
                                    .setLiteRtExecutorPreference(preference),
                                pendingMessage:
                                    'Applying LiteRT executor ${preference.value.toUpperCase()}...',
                                successMessage:
                                    'LiteRT executor set to ${preference.value.toUpperCase()}.',
                                allowDismissWhileRunning: true,
                              ),
                            ),
                          )
                          .toList(growable: false),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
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
                        ? 'iPhone backends only.'
                        : 'Android backends only.',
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
                    liteRtDeepBenchmarkDisabled
                        ? 'Run backend check for safe compatibility. Use speed benchmark for practical LiteRT timing.'
                        : 'Run backend check for safe compatibility. Use speed benchmark for practical timing numbers.',
                    style: theme.textTheme.bodySmall,
                  ),
                  if (Platform.isAndroid) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Clear accelerator lock removes saved safety blocks without deleting the local model file.',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (runtimeControlPresentation.hasAction)
                        OutlinedButton.icon(
                          onPressed: () async {
                            final confirmed =
                                await showAiRuntimeControlConfirmationDialog(
                              context,
                              runtimeControlPresentation.action,
                            );
                            if (!confirmed || !context.mounted) {
                              return;
                            }
                            await _runAction(
                              context,
                              () => runAiRuntimeControlAction(
                                ref,
                                runtimeControlPresentation.action,
                              ),
                              pendingMessage: _runtimeActionPendingMessage(
                                context,
                                runtimeControlPresentation.action,
                              ),
                              successMessage: _runtimeActionSuccessMessage(
                                context,
                                runtimeControlPresentation.action,
                              ),
                              allowDismissWhileRunning: true,
                            );
                          },
                          icon: Icon(
                            _runtimeActionIcon(
                                runtimeControlPresentation.action),
                          ),
                          label: Text(
                            _runtimeActionLabelForSettings(
                              context,
                              runtimeControlPresentation,
                            ),
                          ),
                        ),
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
                            ref.invalidate(
                              aiRuntimeAndroidBackendPlanProvider,
                            );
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
                        onPressed: liteRtDeepBenchmarkDisabled
                            ? null
                            : () => _runAction(
                                  context,
                                  () async {
                                    await ref
                                        .read(aiRuntimeManagerProvider)
                                        .runDeepBenchmarkNow();
                                    ref.invalidate(
                                      aiRuntimeAndroidBackendPlanProvider,
                                    );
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
                        child: const Text('History'),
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
                ],
              ),
            ),
            const SizedBox(height: 12),
            _SectionCard(
              title: 'Backend check details',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Open this only when you want raw backend details.',
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 10),
                  Theme(
                    data: Theme.of(context).copyWith(
                      dividerColor: Colors.transparent,
                    ),
                    child: ExpansionTile(
                      tilePadding: EdgeInsets.zero,
                      childrenPadding: EdgeInsets.zero,
                      title: const Text('View backend details'),
                      children: [
                        if (bestBenchmarkProfile != null) ...[
                          const SizedBox(height: 4),
                          Text(
                            'Current winner for ${performanceMode.label.toLowerCase()}: ${AiBackendType.fromValue(bestBenchmarkProfile.backendType).label}',
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                        if (androidBackendPlan?.vulkanReady == true &&
                            (vulkanProfile == null ||
                                _isCompatibleWithoutBenchmark(
                                    vulkanProfile))) ...[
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
                        if (activeRuntimeFamily == aiRuntimeFamilyLiteRtLm) ...[
                          _LiteRtExecutorBenchmarkTile(
                            label: 'LiteRT CPU',
                            record: liteRtProfilesByExecutor['cpu'],
                            isSelected: liteRtExecutorPreference ==
                                AiLiteRtExecutorPreference.cpu,
                            isBest: bestBenchmarkProfile?.runtimeExecutor ==
                                    'cpu' ||
                                bestBenchmarkProfile?.actualRuntimeExecutor ==
                                    'cpu',
                          ),
                          const SizedBox(height: 8),
                          _LiteRtExecutorBenchmarkTile(
                            label: 'LiteRT GPU',
                            record: liteRtProfilesByExecutor['gpu'],
                            isSelected: liteRtExecutorPreference ==
                                AiLiteRtExecutorPreference.gpu,
                            isBest: bestBenchmarkProfile?.runtimeExecutor ==
                                    'gpu' ||
                                bestBenchmarkProfile?.actualRuntimeExecutor ==
                                    'gpu',
                          ),
                        ] else ...[
                          ...visibleBackends.map(
                            (backend) => _BenchmarkTile(
                              backend: backend,
                              record: profileByBackend[backend],
                              isSelected: selectedBackend == backend,
                              isBest: bestBenchmarkProfile?.backendType ==
                                  backend.value,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
      loading: () => _SectionCard(
        title: l10n.aiSettingsTitle,
        child: const Padding(
          padding: EdgeInsets.all(12),
          child: LinearProgressIndicator(),
        ),
      ),
      error: (error, _) => _SectionCard(
        title: l10n.aiSettingsTitle,
        child: Text(
          localizedText(
            context,
            en: 'AI settings are still preparing. Open this page again in a moment if the runtime is still starting.\n\n$error',
            ar: 'Ø¥Ø¹Ø¯Ø§Ø¯Ø§Øª Ø§Ù„Ø°ÙƒØ§Ø¡ Ù…Ø§ Ø²Ø§Ù„Øª Ù‚ÙŠØ¯ Ø§Ù„ØªØ¬Ù‡ÙŠØ². Ø§ÙØªØ­ Ù‡Ø°Ù‡ Ø§Ù„ØµÙØ­Ø© Ù…Ø±Ø© Ø£Ø®Ø±Ù‰ Ø¨Ø¹Ø¯ Ù„Ø­Ø¸Ø© Ø¥Ø°Ø§ ÙƒØ§Ù† Ø§Ù„Ù…Ø­Ø±Ùƒ Ù…Ø§ ÙŠØ²Ø§Ù„ ÙŠØ¨Ø¯Ø£.\n\n$error',
            de: 'Die KI-Einstellungen werden noch vorbereitet. Ã–ffne diese Seite in einem Moment erneut, falls die Laufzeit noch startet.\n\n$error',
            ru: 'ÐÐ°ÑÑ‚Ñ€Ð¾Ð¹ÐºÐ¸ Ð˜Ð˜ ÐµÑ‰Ñ‘ Ð¿Ð¾Ð´Ð³Ð¾Ñ‚Ð°Ð²Ð»Ð¸Ð²Ð°ÑŽÑ‚ÑÑ. ÐžÑ‚ÐºÑ€Ð¾Ð¹Ñ‚Ðµ ÑÑ‚Ñƒ ÑÑ‚Ñ€Ð°Ð½Ð¸Ñ†Ñƒ Ñ‡ÑƒÑ‚ÑŒ Ð¿Ð¾Ð·Ð¶Ðµ, ÐµÑÐ»Ð¸ ÑÑ€ÐµÐ´Ð° Ð²Ñ‹Ð¿Ð¾Ð»Ð½ÐµÐ½Ð¸Ñ Ð²ÑÑ‘ ÐµÑ‰Ñ‘ Ð·Ð°Ð¿ÑƒÑÐºÐ°ÐµÑ‚ÑÑ.\n\n$error',
          ),
        ),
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
      builder: (dialogContext) => AppDialogShell(
        title: 'AI Runtime History',
        icon: Icons.history_rounded,
        maxWidth: 520,
        maxHeight: 620,
        bodyPadding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: events
                    .map(
                      (event) => ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(_historyTitle(event)),
                        subtitle: Text(
                          '${DateFormat('yyyy-MM-dd HH:mm').format(event.createdAt)}\n${_historySummary(event)}',
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => _showHistoryEventDetails(
                          dialogContext,
                          event,
                        ),
                      ),
                    )
                    .toList(growable: false),
              ),
            ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Close'),
              ),
            ),
          ],
        ),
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

  String _historySummary(AiRuntimeEventRecord event) {
    if (event.eventType == 'benchmark_cases') {
      return _benchmarkLabelForEvent(event);
    }
    final details = event.details.trim();
    if (details.isEmpty) {
      return event.eventType;
    }
    final firstLine = details.split('\n').first.trim();
    return firstLine.isEmpty ? event.eventType : firstLine;
  }

  void _showHistoryEventDetails(
    BuildContext context,
    AiRuntimeEventRecord event,
  ) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AppDialogShell(
        title: _historyTitle(event),
        icon: Icons.description_outlined,
        maxWidth: 520,
        maxHeight: 520,
        bodyPadding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              DateFormat('yyyy-MM-dd HH:mm').format(event.createdAt),
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            Flexible(
              child: SingleChildScrollView(
                child: Text(_historyDetails(event)),
              ),
            ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: const Text('Close'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _runAction(
    BuildContext context,
    Future<void> Function() action, {
    String? successMessage,
    String? pendingMessage,
    bool allowDismissWhileRunning = false,
  }) async {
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
            child: AppDialogShell(
              title: 'Working',
              icon: Icons.hourglass_top_rounded,
              maxWidth: 360,
              maxHeight: 180,
              bodyPadding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
              child: Row(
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
      if (context.mounted && successMessage != null) {
        AppTopNotification.show(
          context,
          message: successMessage,
          tone: AppTopNotificationTone.success,
        );
      }
    } catch (error) {
      if (loadingShown && dialogStillOpen && context.mounted) {
        Navigator.of(context, rootNavigator: true).pop();
      }
      if (context.mounted) {
        AppTopNotification.show(
          context,
          message: '$error',
          tone: AppTopNotificationTone.error,
        );
      }
    }
  }
}

String _runtimeActionLabelForSettings(
  BuildContext context,
  AiRuntimeControlPresentation presentation,
) {
  if (!presentation.hasAction) {
    return localizedAiRuntimeStatusLabel(context, presentation);
  }
  return switch (presentation.action) {
    AiRuntimeControlAction.load => localizedText(
        context,
        en: 'Load AI runtime',
        ar: 'ØªØ­Ù…ÙŠÙ„ Ù…Ø­Ø±Ùƒ Ø§Ù„Ø°ÙƒØ§Ø¡',
        de: 'KI-Laufzeit laden',
        ru: 'Ð—Ð°Ð³Ñ€ÑƒÐ·Ð¸Ñ‚ÑŒ ÑÑ€ÐµÐ´Ñƒ Ð˜Ð˜',
      ),
    AiRuntimeControlAction.unload => localizedText(
        context,
        en: 'Unload AI runtime',
        ar: 'Ø¥Ø®Ø±Ø§Ø¬ Ù…Ø­Ø±Ùƒ Ø§Ù„Ø°ÙƒØ§Ø¡',
        de: 'KI-Laufzeit entladen',
        ru: 'Ð’Ñ‹Ð³Ñ€ÑƒÐ·Ð¸Ñ‚ÑŒ ÑÑ€ÐµÐ´Ñƒ Ð˜Ð˜',
      ),
    _ => localizedAiRuntimeActionLabel(context, presentation.action),
  };
}

String _runtimeActionPendingMessage(
  BuildContext context,
  AiRuntimeControlAction action,
) {
  return switch (action) {
    AiRuntimeControlAction.load => localizedText(
        context,
        en: 'Loading the current AI runtime...',
        ar: 'Ø¬Ø§Ø±Ù ØªØ­Ù…ÙŠÙ„ Ù…Ø­Ø±Ùƒ Ø§Ù„Ø°ÙƒØ§Ø¡ Ø§Ù„Ø­Ø§Ù„ÙŠ...',
        de: 'Aktuelle KI-Laufzeit wird geladen...',
        ru: 'Ð—Ð°Ð³Ñ€ÑƒÐ·ÐºÐ° Ñ‚ÐµÐºÑƒÑ‰ÐµÐ¹ ÑÑ€ÐµÐ´Ñ‹ Ð˜Ð˜...',
      ),
    AiRuntimeControlAction.unload => localizedText(
        context,
        en: 'Unloading the current AI runtime...',
        ar: 'Ø¬Ø§Ø±Ù Ø¥Ø®Ø±Ø§Ø¬ Ù…Ø­Ø±Ùƒ Ø§Ù„Ø°ÙƒØ§Ø¡ Ø§Ù„Ø­Ø§Ù„ÙŠ...',
        de: 'Aktuelle KI-Laufzeit wird entladen...',
        ru: 'Ð’Ñ‹Ð³Ñ€ÑƒÐ·ÐºÐ° Ñ‚ÐµÐºÑƒÑ‰ÐµÐ¹ ÑÑ€ÐµÐ´Ñ‹ Ð˜Ð˜...',
      ),
    AiRuntimeControlAction.pauseQueue => localizedText(
        context,
        en: 'Pausing background AI after the current note finishes...',
        ar: 'Ø³ÙŠØªÙ… Ø¥ÙŠÙ‚Ø§Ù Ø§Ù„Ø°ÙƒØ§Ø¡ Ø§Ù„Ø®Ù„ÙÙŠ Ø¨Ø¹Ø¯ Ø§Ù†ØªÙ‡Ø§Ø¡ Ø§Ù„Ù…Ù„Ø§Ø­Ø¸Ø© Ø§Ù„Ø­Ø§Ù„ÙŠØ©...',
        de: 'Hintergrund-KI wird nach der aktuellen Notiz pausiert...',
        ru: 'Ð¤Ð¾Ð½Ð¾Ð²Ñ‹Ð¹ Ð˜Ð˜ Ð±ÑƒÐ´ÐµÑ‚ Ð¿Ñ€Ð¸Ð¾ÑÑ‚Ð°Ð½Ð¾Ð²Ð»ÐµÐ½ Ð¿Ð¾ÑÐ»Ðµ Ñ‚ÐµÐºÑƒÑ‰ÐµÐ¹ Ð·Ð°Ð¼ÐµÑ‚ÐºÐ¸...',
      ),
    AiRuntimeControlAction.resumeQueue => localizedText(
        context,
        en: 'Resuming the background AI queue...',
        ar: 'Ø¬Ø§Ø±Ù Ø§Ø³ØªØ¦Ù†Ø§Ù Ù‚Ø§Ø¦Ù…Ø© Ø§Ù„Ø°ÙƒØ§Ø¡ Ø§Ù„Ø®Ù„ÙÙŠØ©...',
        de: 'Hintergrund-KI-Warteschlange wird fortgesetzt...',
        ru: 'Ð’Ð¾Ð·Ð¾Ð±Ð½Ð¾Ð²Ð»ÐµÐ½Ð¸Ðµ Ñ„Ð¾Ð½Ð¾Ð²Ð¾Ð¹ Ð¾Ñ‡ÐµÑ€ÐµÐ´Ð¸ Ð˜Ð˜...',
      ),
    AiRuntimeControlAction.none => localizedText(
        context,
        en: 'Updating AI runtime control...',
        ar: 'Ø¬Ø§Ø±Ù ØªØ­Ø¯ÙŠØ« Ø§Ù„ØªØ­ÙƒÙ… ÙÙŠ Ù…Ø­Ø±Ùƒ Ø§Ù„Ø°ÙƒØ§Ø¡...',
        de: 'KI-Laufzeitsteuerung wird aktualisiert...',
        ru: 'ÐžÐ±Ð½Ð¾Ð²Ð»ÐµÐ½Ð¸Ðµ ÑƒÐ¿Ñ€Ð°Ð²Ð»ÐµÐ½Ð¸Ñ ÑÑ€ÐµÐ´Ð¾Ð¹ Ð˜Ð˜...',
      ),
  };
}

String _runtimeActionSuccessMessage(
  BuildContext context,
  AiRuntimeControlAction action,
) {
  return switch (action) {
    AiRuntimeControlAction.load => localizedText(
        context,
        en: 'AI runtime loaded.',
        ar: 'ØªÙ… ØªØ­Ù…ÙŠÙ„ Ù…Ø­Ø±Ùƒ Ø§Ù„Ø°ÙƒØ§Ø¡.',
        de: 'KI-Laufzeit geladen.',
        ru: 'Ð¡Ñ€ÐµÐ´Ð° Ð˜Ð˜ Ð·Ð°Ð³Ñ€ÑƒÐ¶ÐµÐ½Ð°.',
      ),
    AiRuntimeControlAction.unload => localizedText(
        context,
        en: 'AI runtime unloaded.',
        ar: 'ØªÙ… Ø¥Ø®Ø±Ø§Ø¬ Ù…Ø­Ø±Ùƒ Ø§Ù„Ø°ÙƒØ§Ø¡.',
        de: 'KI-Laufzeit entladen.',
        ru: 'Ð¡Ñ€ÐµÐ´Ð° Ð˜Ð˜ Ð²Ñ‹Ð³Ñ€ÑƒÐ¶ÐµÐ½Ð°.',
      ),
    AiRuntimeControlAction.pauseQueue => localizedText(
        context,
        en: 'Background AI will pause after the current note.',
        ar: 'Ø³ÙŠØªÙˆÙ‚Ù Ø§Ù„Ø°ÙƒØ§Ø¡ Ø§Ù„Ø®Ù„ÙÙŠ Ø¨Ø¹Ø¯ Ø§Ù„Ù…Ù„Ø§Ø­Ø¸Ø© Ø§Ù„Ø­Ø§Ù„ÙŠØ©.',
        de: 'Hintergrund-KI pausiert nach der aktuellen Notiz.',
        ru: 'Ð¤Ð¾Ð½Ð¾Ð²Ñ‹Ð¹ Ð˜Ð˜ Ð±ÑƒÐ´ÐµÑ‚ Ð¾ÑÑ‚Ð°Ð½Ð¾Ð²Ð»ÐµÐ½ Ð¿Ð¾ÑÐ»Ðµ Ñ‚ÐµÐºÑƒÑ‰ÐµÐ¹ Ð·Ð°Ð¼ÐµÑ‚ÐºÐ¸.',
      ),
    AiRuntimeControlAction.resumeQueue => localizedText(
        context,
        en: 'Background AI queue resumed.',
        ar: 'ØªÙ… Ø§Ø³ØªØ¦Ù†Ø§Ù Ù‚Ø§Ø¦Ù…Ø© Ø§Ù„Ø°ÙƒØ§Ø¡ Ø§Ù„Ø®Ù„ÙÙŠØ©.',
        de: 'Hintergrund-KI-Warteschlange fortgesetzt.',
        ru: 'Ð¤Ð¾Ð½Ð¾Ð²Ð°Ñ Ð¾Ñ‡ÐµÑ€ÐµÐ´ÑŒ Ð˜Ð˜ Ð²Ð¾Ð·Ð¾Ð±Ð½Ð¾Ð²Ð»ÐµÐ½Ð°.',
      ),
    AiRuntimeControlAction.none => localizedText(
        context,
        en: 'AI runtime control updated.',
        ar: 'ØªÙ… ØªØ­Ø¯ÙŠØ« Ø§Ù„ØªØ­ÙƒÙ… ÙÙŠ Ù…Ø­Ø±Ùƒ Ø§Ù„Ø°ÙƒØ§Ø¡.',
        de: 'KI-Laufzeitsteuerung aktualisiert.',
        ru: 'Ð£Ð¿Ñ€Ð°Ð²Ð»ÐµÐ½Ð¸Ðµ ÑÑ€ÐµÐ´Ð¾Ð¹ Ð˜Ð˜ Ð¾Ð±Ð½Ð¾Ð²Ð»ÐµÐ½Ð¾.',
      ),
  };
}

IconData _runtimeActionIcon(AiRuntimeControlAction action) {
  return switch (action) {
    AiRuntimeControlAction.load => Icons.play_arrow_rounded,
    AiRuntimeControlAction.unload => Icons.stop_rounded,
    AiRuntimeControlAction.pauseQueue => Icons.pause_circle_outline_rounded,
    AiRuntimeControlAction.resumeQueue => Icons.play_circle_outline_rounded,
    AiRuntimeControlAction.none => Icons.settings_ethernet_rounded,
  };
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
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppTheme.panelSurfaceColor(context),
        borderRadius: BorderRadius.circular(26),
        border: Border.all(
          color: AppTheme.borderColorFor(context, opacity: 0.88),
        ),
        boxShadow: AppTheme.panelShadow(context),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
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
    required this.effectiveBackend,
    required this.benchmarkSummary,
    required this.profiles,
    required this.workStatus,
    required this.androidBackendPlan,
    required this.activeModel,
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
  final AiBackendType? effectiveBackend;
  final AiBenchmarkSummary benchmarkSummary;
  final List<AiRuntimeProfileRecord> profiles;
  final AiWorkSchedulerStatus? workStatus;
  final AiAndroidBackendPlan? androidBackendPlan;
  final AiManagedModel? activeModel;
  final String? activeModelId;
  final String currentRuntimeVersion;
  final Map<String, Object?> nativeRuntimeInfo;
  final String deviceKey;
  final String osVersion;
  final String? latestBenchmarkLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isPreparingRuntime = selection == null ||
        activeModelId == null ||
        calibrationState == AiCalibrationState.running;
    final activeRuntimeFamily = activeModel == null
        ? null
        : runtimeFamilyForModelIdOrThrow(activeModel!.modelId);
    final selectedBackendLabel = selection == null
        ? 'CPU (llama.cpp)'
        : AiBackendType.fromValue(selection!.selectedBackend).label;
    final effectiveBackendLabel =
        effectiveBackend?.label ?? selectedBackendLabel;
    final chatBackend = effectiveBackend;
    final liteRtExecutorProfiles = profiles
        .where(
          (profile) =>
              profile.backendType == AiBackendType.androidLiteRtLm.value &&
              (profile.runtimeExecutor != null ||
                  profile.actualRuntimeExecutor != null ||
                  profile.runtimeProfile != null),
        )
        .toList(growable: false)
      ..sort((left, right) {
        final leftExecutor =
            normalizeLiteRtRuntimeExecutor(left.runtimeExecutor) ?? '';
        final rightExecutor =
            normalizeLiteRtRuntimeExecutor(right.runtimeExecutor) ?? '';
        return leftExecutor.compareTo(rightExecutor);
      });
    final liteRtBestProfile = liteRtExecutorProfiles
        .where((profile) => profile.successful)
        .fold<AiRuntimeProfileRecord?>(null, (best, current) {
      if (best == null) {
        return current;
      }
      if (current.score < best.score) {
        return current;
      }
      return best;
    });
    final noteBackend = chatBackend == null
        ? null
        : backgroundNoteBackendForSelection(
            modelId: activeModelId ?? '',
            selectedBackend: chatBackend,
            androidVulkanBf16ShadersEnabled:
                nativeAndroidVulkanBf16ShadersEnabled(nativeRuntimeInfo),
          );
    final lastBenchText = selection?.lastBenchAt == null
        ? localizedText(
            context,
            en: 'No calibration yet',
            ar: 'Ù„Ø§ ØªÙˆØ¬Ø¯ Ù…Ø¹Ø§ÙŠØ±Ø© Ø¨Ø¹Ø¯',
            de: 'Noch keine Kalibrierung',
            ru: 'ÐšÐ°Ð»Ð¸Ð±Ñ€Ð¾Ð²ÐºÐ° ÐµÑ‰Ñ‘ Ð½Ðµ Ð²Ñ‹Ð¿Ð¾Ð»Ð½ÑÐ»Ð°ÑÑŒ',
          )
        : DateFormat('yyyy-MM-dd HH:mm').format(selection!.lastBenchAt!);
    final laneLabel = workStatus?.parallelSupported == true
        ? localizedText(
            context,
            en: 'Parallel lane',
            ar: 'Ù…Ø³Ø§Ø± Ù…ØªÙˆØ§Ø²Ù',
            de: 'Parallele Spur',
            ru: 'ÐŸÐ°Ñ€Ð°Ð»Ð»ÐµÐ»ÑŒÐ½Ð°Ñ Ð»Ð¸Ð½Ð¸Ñ',
          )
        : localizedText(
            context,
            en: 'Single lane',
            ar: 'Ù…Ø³Ø§Ø± ÙˆØ§Ø­Ø¯',
            de: 'Einzelspur',
            ru: 'ÐžÐ´Ð¸Ð½Ð¾Ñ‡Ð½Ð°Ñ Ð»Ð¸Ð½Ð¸Ñ',
          );
    final activeWorkLabel = _buildActiveWorkLabel(context, workStatus);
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
    final runtimeContract = evaluateAiNativeRuntimeContract(
      expectedAppRuntimeVersion: currentRuntimeVersion,
      expectedModelRuntimeVersion: activeModel?.runtimeCompatibilityVersion,
      nativeRuntimeInfo: nativeRuntimeInfo,
    );
    final latestBenchmark = latestBenchmarkLabel;
    final runtimeHeadline = isPreparingRuntime
        ? localizedText(
            context,
            en: 'Preparing local AI',
            ar: 'Ø¬Ø§Ø±Ù ØªØ¬Ù‡ÙŠØ² Ø§Ù„Ø°ÙƒØ§Ø¡ Ø§Ù„Ù…Ø­Ù„ÙŠ',
            de: 'Lokale KI wird vorbereitet',
            ru: 'ÐŸÐ¾Ð´Ð³Ð¾Ñ‚Ð°Ð²Ð»Ð¸Ð²Ð°ÐµÑ‚ÑÑ Ð»Ð¾ÐºÐ°Ð»ÑŒÐ½Ñ‹Ð¹ Ð˜Ð˜',
          )
        : localizedText(
            context,
            en: 'Local AI is ready',
            ar: 'Ø§Ù„Ø°ÙƒØ§Ø¡ Ø§Ù„Ù…Ø­Ù„ÙŠ Ø¬Ø§Ù‡Ø²',
            de: 'Lokale KI ist bereit',
            ru: 'Ð›Ð¾ÐºÐ°Ð»ÑŒÐ½Ñ‹Ð¹ Ð˜Ð˜ Ð³Ð¾Ñ‚Ð¾Ð²',
          );
    final runtimeSummary = isPreparingRuntime
        ? localizedText(
            context,
            en: 'QtO is still checking the local model and the safest backend for this device.',
            ar: 'Ù…Ø§ ÙŠØ²Ø§Ù„ QtO ÙŠØªØ­Ù‚Ù‚ Ù…Ù† Ø§Ù„Ù†Ù…ÙˆØ°Ø¬ Ø§Ù„Ù…Ø­Ù„ÙŠ ÙˆÙ…Ù† Ø£ÙƒØ«Ø± Ø§Ù„ÙˆØ§Ø¬Ù‡Ø§Øª Ø£Ù…Ø§Ù†Ù‹Ø§ Ù„Ù‡Ø°Ø§ Ø§Ù„Ø¬Ù‡Ø§Ø².',
            de: 'QtO prÃ¼ft noch das lokale Modell und das sicherste Backend fÃ¼r dieses GerÃ¤t.',
            ru: 'QtO Ð²ÑÑ‘ ÐµÑ‰Ñ‘ Ð¿Ñ€Ð¾Ð²ÐµÑ€ÑÐµÑ‚ Ð»Ð¾ÐºÐ°Ð»ÑŒÐ½ÑƒÑŽ Ð¼Ð¾Ð´ÐµÐ»ÑŒ Ð¸ ÑÐ°Ð¼Ñ‹Ð¹ Ð±ÐµÐ·Ð¾Ð¿Ð°ÑÐ½Ñ‹Ð¹ Ð±ÑÐºÐµÐ½Ð´ Ð´Ð»Ñ ÑÑ‚Ð¾Ð³Ð¾ ÑƒÑÑ‚Ñ€Ð¾Ð¹ÑÑ‚Ð²Ð°.',
          )
        : effectiveBackend == noteBackend || noteBackend == null
            ? localizedText(
                context,
                en: 'Chat and notes are using the same local AI route.',
                ar: 'ØªØ³ØªØ®Ø¯Ù… Ø§Ù„Ø¯Ø±Ø¯Ø´Ø© ÙˆØ§Ù„Ù…Ù„Ø§Ø­Ø¸Ø§Øª Ù†ÙØ³ Ù…Ø³Ø§Ø± Ø§Ù„Ø°ÙƒØ§Ø¡ Ø§Ù„Ù…Ø­Ù„ÙŠ.',
                de: 'Chat und Notizen verwenden denselben lokalen KI-Pfad.',
                ru: 'Ð§Ð°Ñ‚ Ð¸ Ð·Ð°Ð¼ÐµÑ‚ÐºÐ¸ Ð¸ÑÐ¿Ð¾Ð»ÑŒÐ·ÑƒÑŽÑ‚ Ð¾Ð´Ð¸Ð½ Ð¸ Ñ‚Ð¾Ñ‚ Ð¶Ðµ Ð»Ð¾ÐºÐ°Ð»ÑŒÐ½Ñ‹Ð¹ Ð¿ÑƒÑ‚ÑŒ Ð˜Ð˜.',
              )
            : localizedText(
                context,
                en: 'Chat stays on $effectiveBackendLabel while notes use ${noteBackend.label} for safer background work.',
                ar: 'ØªØ¨Ù‚Ù‰ Ø§Ù„Ø¯Ø±Ø¯Ø´Ø© Ø¹Ù„Ù‰ $effectiveBackendLabel Ø¨ÙŠÙ†Ù…Ø§ ØªØ³ØªØ®Ø¯Ù… Ø§Ù„Ù…Ù„Ø§Ø­Ø¸Ø§Øª ${noteBackend.label} Ù„Ø¹Ù…Ù„ Ø§Ù„Ø®Ù„ÙÙŠØ© Ø¨Ø´ÙƒÙ„ Ø£ÙƒØ«Ø± Ø£Ù…Ø§Ù†Ù‹Ø§.',
                de: 'Der Chat bleibt auf $effectiveBackendLabel, wÃ¤hrend Notizen ${noteBackend.label} fÃ¼r sicherere Hintergrundarbeit verwenden.',
                ru: 'Ð§Ð°Ñ‚ Ð¾ÑÑ‚Ð°Ñ‘Ñ‚ÑÑ Ð½Ð° $effectiveBackendLabel, Ð° Ð·Ð°Ð¼ÐµÑ‚ÐºÐ¸ Ð¸ÑÐ¿Ð¾Ð»ÑŒÐ·ÑƒÑŽÑ‚ ${noteBackend.label} Ð´Ð»Ñ Ð±Ð¾Ð»ÐµÐµ Ð±ÐµÐ·Ð¾Ð¿Ð°ÑÐ½Ð¾Ð¹ Ñ„Ð¾Ð½Ð¾Ð²Ð¾Ð¹ Ñ€Ð°Ð±Ð¾Ñ‚Ñ‹.',
              );

    return _SectionCard(
      title: localizedText(
        context,
        en: 'AI Runtime',
        ar: 'Ù…Ø­Ø±Ùƒ Ø§Ù„Ø°ÙƒØ§Ø¡',
        de: 'KI-Laufzeit',
        ru: 'Ð¡Ñ€ÐµÐ´Ð° Ð˜Ð˜',
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            runtimeHeadline,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(runtimeSummary, style: theme.textTheme.bodySmall),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _RuntimeChip(
                label: localizedText(
                  context,
                  en: 'Selected backend: $selectedBackendLabel',
                  ar: 'Ø§Ù„ÙˆØ§Ø¬Ù‡Ø© Ø§Ù„Ù…Ø®ØªØ§Ø±Ø©: $selectedBackendLabel',
                  de: 'GewÃ¤hltes Backend: $selectedBackendLabel',
                  ru: 'Ð’Ñ‹Ð±Ñ€Ð°Ð½Ð½Ñ‹Ð¹ Ð±ÑÐºÐµÐ½Ð´: $selectedBackendLabel',
                ),
              ),
              _RuntimeChip(
                label: localizedText(
                  context,
                  en: 'Effective chat backend: $effectiveBackendLabel',
                  ar: 'ÙˆØ§Ø¬Ù‡Ø© Ø§Ù„Ø¯Ø±Ø¯Ø´Ø© Ø§Ù„ÙØ¹Ù„ÙŠØ©: $effectiveBackendLabel',
                  de: 'Effektives Chat-Backend: $effectiveBackendLabel',
                  ru: 'Ð¤Ð°ÐºÑ‚Ð¸Ñ‡ÐµÑÐºÐ¸Ð¹ Ð±ÑÐºÐµÐ½Ð´ Ñ‡Ð°Ñ‚Ð°: $effectiveBackendLabel',
                ),
              ),
              _RuntimeChip(
                label: localizedText(
                  context,
                  en: 'Mode: ${_performanceModeLabel(context, performanceMode)}',
                  ar: 'Ø§Ù„ÙˆØ¶Ø¹: ${_performanceModeLabel(context, performanceMode)}',
                  de: 'Modus: ${_performanceModeLabel(context, performanceMode)}',
                  ru: 'Ð ÐµÐ¶Ð¸Ð¼: ${_performanceModeLabel(context, performanceMode)}',
                ),
              ),
              _RuntimeChip(
                label: localizedText(
                  context,
                  en: 'Last check: $lastBenchText',
                  ar: 'Ø¢Ø®Ø± ÙØ­Øµ: $lastBenchText',
                  de: 'Letzte PrÃ¼fung: $lastBenchText',
                  ru: 'ÐŸÐ¾ÑÐ»ÐµÐ´Ð½ÑÑ Ð¿Ñ€Ð¾Ð²ÐµÑ€ÐºÐ°: $lastBenchText',
                ),
              ),
              if (latestBenchmark != null) _RuntimeChip(label: latestBenchmark),
            ],
          ),
          if (activeWorkLabel != null) ...[
            const SizedBox(height: 8),
            Text(
              localizedText(
                context,
                en: 'Active work: $activeWorkLabel',
                ar: 'Ø§Ù„Ø¹Ù…Ù„ Ø§Ù„Ù†Ø´Ø·: $activeWorkLabel',
                de: 'Aktive Arbeit: $activeWorkLabel',
                ru: 'ÐÐºÑ‚Ð¸Ð²Ð½Ð°Ñ Ñ€Ð°Ð±Ð¾Ñ‚Ð°: $activeWorkLabel',
              ),
              style: theme.textTheme.bodySmall,
            ),
          ],
          if (!isPreparingRuntime &&
              benchmarkWinner != null &&
              benchmarkWinnerBackend != null) ...[
            const SizedBox(height: 8),
            Text(
              selectedBackend == benchmarkWinnerBackend
                  ? localizedText(
                      context,
                      en: 'Benchmark winner: ${benchmarkWinnerBackend.label}',
                      ar: 'Ø§Ù„ÙØ§Ø¦Ø² Ø¨Ø§Ù„Ù‚ÙŠØ§Ø³: ${benchmarkWinnerBackend.label}',
                      de: 'Benchmark-Sieger: ${benchmarkWinnerBackend.label}',
                      ru: 'ÐŸÐ¾Ð±ÐµÐ´Ð¸Ñ‚ÐµÐ»ÑŒ Ð¸Ð·Ð¼ÐµÑ€ÐµÐ½Ð¸Ñ: ${benchmarkWinnerBackend.label}',
                    )
                  : localizedText(
                      context,
                      en: 'Benchmark winner: ${benchmarkWinnerBackend.label} (current backend: $effectiveBackendLabel)',
                      ar: 'Ø§Ù„ÙØ§Ø¦Ø² Ø¨Ø§Ù„Ù‚ÙŠØ§Ø³: ${benchmarkWinnerBackend.label} (Ø§Ù„ÙˆØ§Ø¬Ù‡Ø© Ø§Ù„Ø­Ø§Ù„ÙŠØ©: $effectiveBackendLabel)',
                      de: 'Benchmark-Sieger: ${benchmarkWinnerBackend.label} (aktuelles Backend: $effectiveBackendLabel)',
                      ru: 'ÐŸÐ¾Ð±ÐµÐ´Ð¸Ñ‚ÐµÐ»ÑŒ Ð¸Ð·Ð¼ÐµÑ€ÐµÐ½Ð¸Ñ: ${benchmarkWinnerBackend.label} (Ñ‚ÐµÐºÑƒÑ‰Ð¸Ð¹ Ð±ÑÐºÐµÐ½Ð´: $effectiveBackendLabel)',
                    ),
              style: theme.textTheme.bodySmall,
            ),
          ] else if (benchmarkSummary.hasVisibleProfiles) ...[
            const SizedBox(height: 8),
            Text(
              compatibleWithoutBenchmarkLabels.isNotEmpty
                  ? localizedText(
                      context,
                      en: activeRuntimeFamily == aiRuntimeFamilyLiteRtLm
                          ? 'Compatibility is verified for LiteRT on this device. Auto mode can use it now, and saved timing rows stay visible when they already exist.'
                          : 'Compatibility is verified for some backends. Auto mode can use them now, and speed benchmark saves timing results.',
                      ar: 'ØªÙ… Ø§Ù„ØªØ­Ù‚Ù‚ Ù…Ù† Ø§Ù„ØªÙˆØ§ÙÙ‚ Ù„Ø¨Ø¹Ø¶ Ø§Ù„ÙˆØ§Ø¬Ù‡Ø§Øª. ÙŠÙ…ÙƒÙ† Ù„Ù„ÙˆØ¶Ø¹ Ø§Ù„ØªÙ„Ù‚Ø§Ø¦ÙŠ Ø§Ø³ØªØ®Ø¯Ø§Ù…Ù‡Ø§ Ø§Ù„Ø¢Ù†ØŒ ÙˆÙŠØ­ÙØ¸ Ù‚ÙŠØ§Ø³ Ø§Ù„Ø³Ø±Ø¹Ø© Ù†ØªØ§Ø¦Ø¬ Ø§Ù„ØªÙˆÙ‚ÙŠØª.',
                      de: 'Die KompatibilitÃ¤t ist fÃ¼r einige Backends bestÃ¤tigt. Der Automatikmodus kann sie jetzt verwenden, und der Geschwindigkeitsbenchmark speichert Zeitwerte.',
                      ru: 'Ð”Ð»Ñ Ð½ÐµÐºÐ¾Ñ‚Ð¾Ñ€Ñ‹Ñ… Ð±ÑÐºÐµÐ½Ð´Ð¾Ð² ÑÐ¾Ð²Ð¼ÐµÑÑ‚Ð¸Ð¼Ð¾ÑÑ‚ÑŒ Ð¿Ð¾Ð´Ñ‚Ð²ÐµÑ€Ð¶Ð´ÐµÐ½Ð°. ÐÐ²Ñ‚Ð¾-Ñ€ÐµÐ¶Ð¸Ð¼ ÑƒÐ¶Ðµ Ð¼Ð¾Ð¶ÐµÑ‚ Ð¸Ñ… Ð¸ÑÐ¿Ð¾Ð»ÑŒÐ·Ð¾Ð²Ð°Ñ‚ÑŒ, Ð° ÑÐºÐ¾Ñ€Ð¾ÑÑ‚Ð½Ð¾Ð¹ Ð±ÐµÐ½Ñ‡Ð¼Ð°Ñ€Ðº ÑÐ¾Ñ…Ñ€Ð°Ð½ÑÐµÑ‚ Ñ€ÐµÐ·ÑƒÐ»ÑŒÑ‚Ð°Ñ‚Ñ‹ Ð²Ñ€ÐµÐ¼ÐµÐ½Ð¸.',
                    )
                  : localizedText(
                      context,
                      en: 'Benchmark data is available, but no backend finished successfully yet. Check the backend rows below for the exact reason on each backend.',
                      ar: 'Ø¨ÙŠØ§Ù†Ø§Øª Ø§Ù„Ù‚ÙŠØ§Ø³ Ù…ØªØ§Ø­Ø©ØŒ Ù„ÙƒÙ† Ù„Ù… ÙŠÙƒØªÙ…Ù„ Ø£ÙŠ Ø¨ÙØ¹Ø¯ ÙˆØ§Ø¬Ù‡Ø© Ø¨Ù†Ø¬Ø§Ø­ Ø¨Ø¹Ø¯. Ø±Ø§Ø¬Ø¹ ØµÙÙˆÙ Ø§Ù„ÙˆØ§Ø¬Ù‡Ø§Øª Ø£Ø¯Ù†Ø§Ù‡ Ù„Ù…Ø¹Ø±ÙØ© Ø§Ù„Ø³Ø¨Ø¨ Ø§Ù„Ø¯Ù‚ÙŠÙ‚ Ù„ÙƒÙ„ ÙˆØ§Ø¬Ù‡Ø©.',
                      de: 'Benchmark-Daten sind verfÃ¼gbar, aber noch kein Backend wurde erfolgreich abgeschlossen. PrÃ¼fe die Backend-Zeilen unten fÃ¼r den genauen Grund je Backend.',
                      ru: 'Ð”Ð°Ð½Ð½Ñ‹Ðµ Ð¸Ð·Ð¼ÐµÑ€ÐµÐ½Ð¸Ð¹ Ð´Ð¾ÑÑ‚ÑƒÐ¿Ð½Ñ‹, Ð½Ð¾ Ð½Ð¸ Ð¾Ð´Ð¸Ð½ Ð±ÑÐºÐµÐ½Ð´ ÐµÑ‰Ñ‘ Ð½Ðµ Ð·Ð°Ð²ÐµÑ€ÑˆÐ¸Ð»ÑÑ ÑƒÑÐ¿ÐµÑˆÐ½Ð¾. ÐŸÑ€Ð¾Ð²ÐµÑ€ÑŒÑ‚Ðµ ÑÑ‚Ñ€Ð¾ÐºÐ¸ Ð±ÑÐºÐµÐ½Ð´Ð¾Ð² Ð½Ð¸Ð¶Ðµ, Ñ‡Ñ‚Ð¾Ð±Ñ‹ ÑƒÐ²Ð¸Ð´ÐµÑ‚ÑŒ Ñ‚Ð¾Ñ‡Ð½ÑƒÑŽ Ð¿Ñ€Ð¸Ñ‡Ð¸Ð½Ñƒ Ð´Ð»Ñ ÐºÐ°Ð¶Ð´Ð¾Ð³Ð¾.',
                    ),
              style: theme.textTheme.bodySmall,
            ),
          ] else if (selection?.lastBenchAt != null) ...[
            const SizedBox(height: 8),
            Text(
              localizedText(
                context,
                en: 'A backend-check timestamp exists, but no backend rows are visible for the current runtime profile yet. Run the backend check again to refresh the details here.',
                ar: 'ÙŠÙˆØ¬Ø¯ Ø·Ø§Ø¨Ø¹ Ø²Ù…Ù†ÙŠ Ù„ÙØ­Øµ Ø§Ù„ÙˆØ§Ø¬Ù‡Ø©ØŒ Ù„ÙƒÙ† Ù„Ø§ ØªÙˆØ¬Ø¯ ØµÙÙˆÙ ÙˆØ§Ø¬Ù‡Ø§Øª Ø¸Ø§Ù‡Ø±Ø© Ø¨Ø¹Ø¯ Ù„Ù…Ù„Ù Ø§Ù„ØªØ´ØºÙŠÙ„ Ø§Ù„Ø­Ø§Ù„ÙŠ. Ø´ØºÙ‘Ù„ ÙØ­Øµ Ø§Ù„ÙˆØ§Ø¬Ù‡Ø© Ù…Ø±Ø© Ø£Ø®Ø±Ù‰ Ù„ØªØ­Ø¯ÙŠØ« Ø§Ù„ØªÙØ§ØµÙŠÙ„ Ù‡Ù†Ø§.',
                de: 'Es gibt einen Zeitstempel fÃ¼r die Backend-PrÃ¼fung, aber noch keine sichtbaren Backend-Zeilen fÃ¼r das aktuelle Laufzeitprofil. FÃ¼hre die Backend-PrÃ¼fung erneut aus, um die Details hier zu aktualisieren.',
                ru: 'Ð•ÑÑ‚ÑŒ Ð¾Ñ‚Ð¼ÐµÑ‚ÐºÐ° Ð²Ñ€ÐµÐ¼ÐµÐ½Ð¸ Ð¿Ñ€Ð¾Ð²ÐµÑ€ÐºÐ¸ Ð±ÑÐºÐµÐ½Ð´Ð°, Ð½Ð¾ ÑÑ‚Ñ€Ð¾ÐºÐ¸ Ð±ÑÐºÐµÐ½Ð´Ð¾Ð² Ð´Ð»Ñ Ñ‚ÐµÐºÑƒÑ‰ÐµÐ³Ð¾ Ð¿Ñ€Ð¾Ñ„Ð¸Ð»Ñ Ð²Ñ‹Ð¿Ð¾Ð»Ð½ÐµÐ½Ð¸Ñ ÐµÑ‰Ñ‘ Ð½Ðµ Ð²Ð¸Ð´Ð½Ñ‹. Ð—Ð°Ð¿ÑƒÑÑ‚Ð¸Ñ‚Ðµ Ð¿Ñ€Ð¾Ð²ÐµÑ€ÐºÑƒ Ð±ÑÐºÐµÐ½Ð´Ð° ÑÐ½Ð¾Ð²Ð°, Ñ‡Ñ‚Ð¾Ð±Ñ‹ Ð¾Ð±Ð½Ð¾Ð²Ð¸Ñ‚ÑŒ Ð´ÐµÑ‚Ð°Ð»Ð¸ Ð·Ð´ÐµÑÑŒ.',
              ),
              style: theme.textTheme.bodySmall,
            ),
          ],
          if (!isPreparingRuntime &&
              activeRuntimeFamily == aiRuntimeFamilyLiteRtLm &&
              liteRtExecutorProfiles.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              _liteRtBenchmarkHeadline(
                profiles: liteRtExecutorProfiles,
                selectedExecutor: normalizeLiteRtRuntimeExecutor(
                  selection?.selectedRuntimeExecutor,
                ),
                bestProfile: liteRtBestProfile,
              ),
              style: theme.textTheme.bodySmall,
            ),
          ],
          if (selection?.selectionReason != null &&
              selection!.selectionReason.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(selection!.selectionReason, style: theme.textTheme.bodySmall),
          ],
          const SizedBox(height: 10),
          Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              tilePadding: EdgeInsets.zero,
              childrenPadding: EdgeInsets.zero,
              title: Text(
                localizedText(
                  context,
                  en: 'Runtime details',
                  ar: 'ØªÙØ§ØµÙŠÙ„ Ø§Ù„Ù…Ø­Ø±Ùƒ',
                  de: 'Laufzeitdetails',
                  ru: 'Ð”ÐµÑ‚Ð°Ð»Ð¸ ÑÑ€ÐµÐ´Ñ‹',
                ),
              ),
              children: [
                if (chatBackend != null) ...[
                  const SizedBox(height: 4),
                  Text('Selected backend: $selectedBackendLabel'),
                  const SizedBox(height: 4),
                  Text('Effective chat backend: ${chatBackend.label}'),
                ],
                if (noteBackend != null) ...[
                  const SizedBox(height: 4),
                  Text('Effective note backend: ${noteBackend.label}'),
                ],
                const SizedBox(height: 4),
                Text('Execution: $laneLabel'),
                const SizedBox(height: 4),
                const Text(
                    'App build: $mindFlowAppVersion ($mindFlowBuildStamp)'),
                const SizedBox(height: 4),
                Text('App runtime contract: $currentRuntimeVersion'),
                const SizedBox(height: 4),
                const Text('Prompt contract: $aiPromptVersion'),
                const SizedBox(height: 4),
                Text(
                  'Chat image understanding: ${deriveAiRuntimeCapabilities(nativeRuntimeInfo).supportsImageChat ? 'Vision enabled' : 'OCR only'}',
                ),
                const SizedBox(height: 4),
                Text(
                  'Note image understanding: ${deriveAiRuntimeCapabilities(nativeRuntimeInfo).supportsImageNoteRefine ? 'Vision enabled' : 'OCR only'}',
                ),
                if (activeModel != null) ...[
                  const SizedBox(height: 4),
                  Text('Model: ${activeModel!.displayName}'),
                  const SizedBox(height: 4),
                  Text('Model file: ${activeModel!.modelFileName}'),
                  const SizedBox(height: 4),
                  Text(
                    'Model source: ${_runtimeInstallSourceLabel(activeModel!.installSource)}',
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Model runtime contract: ${activeModel!.runtimeCompatibilityVersion}',
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Expected size: ${_formatBytes(activeModel!.expectedSizeBytes)}',
                  ),
                  const SizedBox(height: 4),
                  Text(
                    activeModel!.installedPath == null
                        ? 'Model path: Not installed yet'
                        : 'Model path: ${activeModel!.installedPath}',
                  ),
                ],
                const SizedBox(height: 4),
                Text(
                  nativeBuildStamp == null || nativeBuildStamp.isEmpty
                      ? 'Native build proof is unavailable in this build.'
                      : 'Native build: $nativeBuildStamp',
                ),
                const SizedBox(height: 4),
                Text(
                  runtimeContract.nativeRuntimeVersion == null ||
                          runtimeContract.nativeRuntimeVersion!.isEmpty
                      ? 'Native runtime contract: unavailable'
                      : 'Native runtime contract: ${runtimeContract.nativeRuntimeVersion}',
                ),
                const SizedBox(height: 4),
                Text(
                  runtimeContract.summary,
                  style: theme.textTheme.bodySmall,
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
                Text('Device key: $deviceKey',
                    style: theme.textTheme.bodySmall),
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
                if (liteRtExecutorProfiles.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    'LiteRT executor rows:',
                    style: theme.textTheme.bodySmall,
                  ),
                  for (final profile in liteRtExecutorProfiles) ...[
                    const SizedBox(height: 4),
                    Text(
                      _liteRtExecutorProfileLine(profile),
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ],
                if (selectedCompatibleWithoutBenchmark) ...[
                  const SizedBox(height: 4),
                  Text(
                    activeRuntimeFamily == aiRuntimeFamilyLiteRtLm
                        ? 'Selected from a compatibility probe. CPU-vs-GPU timing rows are not saved yet; run speed benchmark to measure them.'
                        : 'Selected from a compatibility probe. CPU-vs-GPU timing numbers are not saved yet; run speed benchmark to measure them.',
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
                      activeRuntimeFamily == aiRuntimeFamilyLiteRtLm
                          ? 'Compatibility has already been verified for LiteRT on this device. Auto mode and Choose backend can use it now; run speed benchmark for CPU-vs-GPU timing numbers.'
                          : 'Compatibility has already been verified for those backends. Auto mode and Choose backend can use them now; run speed benchmark for CPU-vs-GPU timing numbers.',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ],
              ],
            ),
          ),
          if (calibrationState == AiCalibrationState.running) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: theme.colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                'Background optimization is running',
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
                'Background note work is paused for chat',
                style: TextStyle(color: theme.colorScheme.onSecondaryContainer),
              ),
            ),
          ],
        ],
      ),
    );
  }

  String? _buildActiveWorkLabel(
    BuildContext context,
    AiWorkSchedulerStatus? status,
  ) {
    final activeTypes = status?.activeWorkTypes;
    if (activeTypes == null || activeTypes.isEmpty) {
      return null;
    }
    return activeTypes
        .map((workType) => _labelForWorkType(context, workType))
        .join(', ');
  }

  String _labelForWorkType(BuildContext context, AiWorkType workType) {
    switch (workType) {
      case AiWorkType.chatInteractive:
        return localizedText(
          context,
          en: 'Chat',
          ar: 'Ø¯Ø±Ø¯Ø´Ø©',
          de: 'Chat',
          ru: 'Ð§Ð°Ñ‚',
        );
      case AiWorkType.noteRefine:
        return localizedText(
          context,
          en: 'Note refine',
          ar: 'ØªÙ†Ù‚ÙŠØ­ Ù…Ù„Ø§Ø­Ø¸Ø©',
          de: 'Notiz verfeinern',
          ru: 'Ð£Ñ‚Ð¾Ñ‡Ð½ÐµÐ½Ð¸Ðµ Ð·Ð°Ð¼ÐµÑ‚ÐºÐ¸',
        );
      case AiWorkType.noteRetry:
        return localizedText(
          context,
          en: 'Note retry',
          ar: 'Ø¥Ø¹Ø§Ø¯Ø© Ù…Ø­Ø§ÙˆÙ„Ø© Ø§Ù„Ù…Ù„Ø§Ø­Ø¸Ø©',
          de: 'Notiz erneut versuchen',
          ru: 'ÐŸÐ¾Ð²Ñ‚Ð¾Ñ€ Ð·Ð°Ð¼ÐµÑ‚ÐºÐ¸',
        );
      case AiWorkType.benchmark:
        return localizedText(
          context,
          en: 'Benchmark',
          ar: 'Ù‚ÙŠØ§Ø³',
          de: 'Benchmark',
          ru: 'Ð˜Ð·Ð¼ÐµÑ€ÐµÐ½Ð¸Ðµ',
        );
      case AiWorkType.warmup:
        return localizedText(
          context,
          en: 'Warmup',
          ar: 'ØªÙ‡ÙŠØ¦Ø©',
          de: 'AufwÃ¤rmen',
          ru: 'ÐŸÑ€Ð¾Ð³Ñ€ÐµÐ²',
        );
    }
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
    final hasInstalledPath = model.installedPath?.trim().isNotEmpty ?? false;
    final manualLocalReady =
        AiModelInstallState.isReady(model.installState) && hasInstalledPath;
    final appManagedReady = AiModelInstallState.isReady(model.installState);
    final downloadBytes = model.downloadedBytes ?? 0;
    final downloadTotalBytes =
        model.downloadTotalBytes ?? model.expectedSizeBytes;
    final downloadFraction = downloadTotalBytes > 0
        ? (downloadBytes / downloadTotalBytes).clamp(0.0, 1.0)
        : 0.0;
    final hasPartialDownload = downloadBytes > 0;
    final modelReady =
        model.installSource == AiModelInstallSource.manualLocalFile
            ? manualLocalReady
            : appManagedReady;
    final installBusy = AiModelInstallState.isBusy(model.installState);
    final hasConfiguredAppManagedSource =
        model.installSource != AiModelInstallSource.appManagedDownload ||
            aiManagedModelHasConfiguredDownloadSource(model);
    final isGemma3Experimental = model.modelId == 'gemma-3-1b-it-litert-lm';
    final subtitleParts = <String>[
      model.quantization,
      _formatBytes(model.expectedSizeBytes),
      _installLabel(
        context,
        model.installState,
        installSource: model.installSource,
        model: model,
      ),
      if (isActive)
        localizedText(
          context,
          en: modelReady ? 'Active' : 'Selected',
          ar: 'Ù†Ø´Ø·',
          de: 'Aktiv',
          ru: 'ÐÐºÑ‚Ð¸Ð²Ð½Ð¾',
        ),
      if (unsupportedReason != null)
        localizedText(
          context,
          en: 'Unsupported in current engine',
          ar: 'ØºÙŠØ± Ù…Ø¯Ø¹ÙˆÙ… ÙÙŠ Ø§Ù„Ù…Ø­Ø±Ùƒ Ø§Ù„Ø­Ø§Ù„ÙŠ',
          de: 'In der aktuellen Engine nicht unterstÃ¼tzt',
          ru: 'ÐÐµ Ð¿Ð¾Ð´Ð´ÐµÑ€Ð¶Ð¸Ð²Ð°ÐµÑ‚ÑÑ Ñ‚ÐµÐºÑƒÑ‰Ð¸Ð¼ Ð´Ð²Ð¸Ð¶ÐºÐ¾Ð¼',
        ),
      if (model.installSource == AiModelInstallSource.bundledAsset)
        localizedText(
          context,
          en: 'Bundled local package',
          ar: 'Ø­Ø²Ù…Ø© Ù…Ø­Ù„ÙŠØ© Ù…Ø¶Ù…Ù‘Ù†Ø©',
          de: 'GebÃ¼ndeltes lokales Paket',
          ru: 'Ð’ÑÑ‚Ñ€Ð¾ÐµÐ½Ð½Ñ‹Ð¹ Ð»Ð¾ÐºÐ°Ð»ÑŒÐ½Ñ‹Ð¹ Ð¿Ð°ÐºÐµÑ‚',
        ),
      if (model.installSource == AiModelInstallSource.manualLocalFile)
        localizedText(
          context,
          en: isGemma3Experimental
              ? 'Experimental manual file'
              : 'Managed local model',
          ar: 'Ù†Ù…ÙˆØ°Ø¬ Ù…Ø­Ù„ÙŠ Ù…ÙØ¯Ø§Ø±',
          de: 'Verwaltetes lokales Modell',
          ru: 'Ð£Ð¿Ñ€Ð°Ð²Ð»ÑÐµÐ¼Ð°Ñ Ð»Ð¾ÐºÐ°Ð»ÑŒÐ½Ð°Ñ Ð¼Ð¾Ð´ÐµÐ»ÑŒ',
        ),
    ];

    return Column(
      children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(model.displayName),
          subtitle: Text(subtitleParts.join(' â€¢ ')),
          trailing: Wrap(
            spacing: 8,
            children: [
              if (onInstall != null)
                OutlinedButton(
                  onPressed: onInstall,
                  child: Text(
                    model.installSource == AiModelInstallSource.manualLocalFile
                        ? localizedText(
                            context,
                            en: 'Verify',
                            ar: 'ØªØ­Ù‚Ù‚',
                            de: 'PrÃ¼fen',
                            ru: 'ÐŸÑ€Ð¾Ð²ÐµÑ€Ð¸Ñ‚ÑŒ',
                          )
                        : model.installSource ==
                                AiModelInstallSource.appManagedDownload
                            ? localizedText(
                                context,
                                en: 'Download',
                                ar: 'Ã˜ÂªÃ™â€ Ã˜Â²Ã™Å Ã™â€ž',
                                de: 'Herunterladen',
                                ru: 'ÃÂ¡ÃÂºÃÂ°Ã‘â€¡ÃÂ°Ã‘â€šÃ‘Å’',
                              )
                            : localizedText(
                                context,
                                en: 'Install',
                                ar: 'ØªØ«Ø¨ÙŠØª',
                                de: 'Installieren',
                                ru: 'Ð£ÑÑ‚Ð°Ð½Ð¾Ð²Ð¸Ñ‚ÑŒ',
                              ),
                  ),
                ),
              if (isActive)
                FilledButton.tonal(
                  onPressed: null,
                  child: Text(
                    localizedText(
                      context,
                      en: modelReady ? 'In use' : 'Selected',
                      ar: 'Ù‚ÙŠØ¯ Ø§Ù„Ø§Ø³ØªØ®Ø¯Ø§Ù…',
                      de: 'In Verwendung',
                      ru: 'Ð˜ÑÐ¿Ð¾Ð»ÑŒÐ·ÑƒÐµÑ‚ÑÑ',
                    ),
                  ),
                )
              else if (unsupportedReason != null)
                FilledButton.tonal(
                  onPressed: onUnsupportedTap,
                  child: Text(
                    localizedText(
                      context,
                      en: 'Use',
                      ar: 'Ø§Ø³ØªØ®Ø¯Ø§Ù…',
                      de: 'Verwenden',
                      ru: 'Ð˜ÑÐ¿Ð¾Ð»ÑŒÐ·Ð¾Ð²Ð°Ñ‚ÑŒ',
                    ),
                  ),
                )
              else if (onActivate != null)
                FilledButton.tonal(
                  onPressed: onActivate,
                  child: Text(
                    localizedText(
                      context,
                      en: 'Use',
                      ar: 'Ø§Ø³ØªØ®Ø¯Ø§Ù…',
                      de: 'Verwenden',
                      ru: 'Ð˜ÑÐ¿Ð¾Ð»ÑŒÐ·Ð¾Ð²Ð°Ñ‚ÑŒ',
                    ),
                  ),
                ),
              if (onRemove != null)
                IconButton(
                  onPressed: onRemove,
                  icon: const Icon(Icons.delete_outline),
                ),
            ],
          ),
        ),
        if (model.installSource == AiModelInstallSource.manualLocalFile ||
            model.installSource == AiModelInstallSource.appManagedDownload)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                unsupportedReason ??
                    ((model.installSource ==
                                AiModelInstallSource.manualLocalFile
                            ? manualLocalReady
                            : AiModelInstallState.isReady(model.installState))
                        ? localizedText(
                            context,
                            en: isGemma3Experimental
                                ? 'The experimental LiteRT-LM file is ready in app storage. You can switch to it now.'
                                : 'Gemma is ready in app storage. You can switch to it now like the main AI model.',
                            ar: 'Gemma Ø¬Ø§Ù‡Ø² ÙÙŠ Ù…Ø³Ø§Ø­Ø© ØªØ®Ø²ÙŠÙ† Ø§Ù„ØªØ·Ø¨ÙŠÙ‚. ÙŠÙ…ÙƒÙ†Ùƒ Ø§Ù„ØªØ¨Ø¯ÙŠÙ„ Ø¥Ù„ÙŠÙ‡ Ø§Ù„Ø¢Ù† Ù…Ø«Ù„ Ù†Ù…ÙˆØ°Ø¬ Ø§Ù„Ø°ÙƒØ§Ø¡ Ø§Ù„Ø±Ø¦ÙŠØ³ÙŠ.',
                            de: 'Gemma ist im App-Speicher bereit. Du kannst jetzt wie beim Haupt-KI-Modell zu ihm wechseln.',
                            ru: 'Gemma Ð³Ð¾Ñ‚Ð¾Ð² Ð² Ñ…Ñ€Ð°Ð½Ð¸Ð»Ð¸Ñ‰Ðµ Ð¿Ñ€Ð¸Ð»Ð¾Ð¶ÐµÐ½Ð¸Ñ. Ð’Ñ‹ Ð¼Ð¾Ð¶ÐµÑ‚Ðµ Ð¿ÐµÑ€ÐµÐºÐ»ÑŽÑ‡Ð¸Ñ‚ÑŒÑÑ Ð½Ð° Ð½ÐµÐ³Ð¾ Ñ‚Ð°Ðº Ð¶Ðµ, ÐºÐ°Ðº Ð½Ð° Ð¾ÑÐ½Ð¾Ð²Ð½ÑƒÑŽ Ð¼Ð¾Ð´ÐµÐ»ÑŒ Ð˜Ð˜.',
                          )
                        : model.installSource ==
                                AiModelInstallSource.appManagedDownload
                            ? !hasConfiguredAppManagedSource
                                ? localizedText(
                                    context,
                                    en: 'A hosted download source is not configured for this build yet. Add a Gemma 1B download URL before enabling Base AI downloads.',
                                    ar: 'A hosted download source is not configured for this build yet. Add a Gemma 1B download URL before enabling Base AI downloads.',
                                    de: 'Für diesen Build ist noch keine gehostete Download-Quelle konfiguriert. Füge eine Gemma-1B-Download-URL hinzu, bevor Base-AI-Downloads aktiviert werden.',
                                    ru: 'A hosted download source is not configured for this build yet. Add a Gemma 1B download URL before enabling Base AI downloads.',
                                  )
                                : localizedText(
                                    context,
                                    en: 'Gemma is not downloaded yet. Tap Download to place it in app storage when this build has a configured source.',
                                    ar: 'Gemma is not downloaded yet. Tap Download to place it in app storage when this build has a configured source.',
                                    de: 'Gemma wurde noch nicht heruntergeladen. Tippe auf Herunterladen, um es im App-Speicher abzulegen, sobald diese Build-Konfiguration eine Quelle hat.',
                                    ru: 'Gemma is not downloaded yet. Tap Download to place it in app storage when this build has a configured source.',
                                  )
                            : localizedText(
                                context,
                                en: isGemma3Experimental
                                    ? 'Manual file required. Copy ${model.modelFileName} into app storage, then tap Verify.'
                                    : 'Gemma is not bundled in this build. Copy it into app storage, then tap Verify.',
                                ar: 'Gemma ØºÙŠØ± Ù…Ø¶Ù…Ù‘Ù† ÙÙŠ Ù‡Ø°Ø§ Ø§Ù„Ø¥ØµØ¯Ø§Ø±. Ø§Ù†Ø³Ø®Ù‡ Ø¥Ù„Ù‰ Ù…Ø³Ø§Ø­Ø© ØªØ®Ø²ÙŠÙ† Ø§Ù„ØªØ·Ø¨ÙŠÙ‚ Ø«Ù… Ø§Ø¶ØºØ· ØªØ­Ù‚Ù‚.',
                                de: 'Gemma ist in diesem Build nicht enthalten. Kopiere es in den App-Speicher und tippe dann auf PrÃ¼fen.',
                                ru: 'Gemma Ð½Ðµ Ð²ÐºÐ»ÑŽÑ‡Ñ‘Ð½ Ð² ÑÑ‚Ñƒ ÑÐ±Ð¾Ñ€ÐºÑƒ. Ð¡ÐºÐ¾Ð¿Ð¸Ñ€ÑƒÐ¹Ñ‚Ðµ ÐµÐ³Ð¾ Ð² Ñ…Ñ€Ð°Ð½Ð¸Ð»Ð¸Ñ‰Ðµ Ð¿Ñ€Ð¸Ð»Ð¾Ð¶ÐµÐ½Ð¸Ñ, Ð·Ð°Ñ‚ÐµÐ¼ Ð½Ð°Ð¶Ð¼Ð¸Ñ‚Ðµ Â«ÐŸÑ€Ð¾Ð²ÐµÑ€Ð¸Ñ‚ÑŒÂ».',
                              )),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          ),
        if (model.installSource == AiModelInstallSource.appManagedDownload &&
            model.installState == AiModelInstallState.verifying)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                localizedText(
                  context,
                  en: 'Download complete • Finishing setup in app storage...',
                  ar: 'Download complete • Finishing setup in app storage...',
                  de: 'Download abgeschlossen • Einrichtung im App-Speicher wird beendet...',
                  ru: 'Download complete • Finishing setup in app storage...',
                ),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          )
        else if (model.installSource ==
                AiModelInstallSource.appManagedDownload &&
            hasPartialDownload)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                installBusy
                    ? _downloadProgressLabel(
                        context,
                        downloadedBytes: downloadBytes,
                        totalBytes: downloadTotalBytes,
                        statusDetail: model.downloadStatusDetail,
                      )
                    : localizedText(
                        context,
                        en: 'Last download reached ${(downloadFraction * 100).floor()}% • ${_formatBytes(downloadBytes)} of ${_formatBytes(downloadTotalBytes)}',
                        ar: 'Last download reached ${(downloadFraction * 100).floor()}% • ${_formatBytes(downloadBytes)} of ${_formatBytes(downloadTotalBytes)}',
                        de: 'Der letzte Download erreichte ${(downloadFraction * 100).floor()} % • ${_formatBytes(downloadBytes)} von ${_formatBytes(downloadTotalBytes)}',
                        ru: 'Last download reached ${(downloadFraction * 100).floor()}% • ${_formatBytes(downloadBytes)} of ${_formatBytes(downloadTotalBytes)}',
                      ),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          ),
        if (installBusy)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: LinearProgressIndicator(
              value:
                  model.installSource == AiModelInstallSource.appManagedDownload
                      ? model.installState == AiModelInstallState.verifying
                          ? 1
                          : hasPartialDownload
                              ? downloadFraction
                              : null
                      : null,
            ),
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
      return AppDialogShell(
        title: '$modelDisplayName is not usable here',
        icon: Icons.info_outline_rounded,
        maxWidth: 460,
        maxHeight: 280,
        bodyPadding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
        child: SizedBox(
          height: 220,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: SingleChildScrollView(
                  child: Text(reason),
                ),
              ),
              const SizedBox(height: 18),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Close'),
                ),
              ),
            ],
          ),
        ),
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
    final proxyTimingNote =
        record == null ? null : aiRuntimeProfileProxyTimingNote(record!);
    final subtitle = switch (record) {
      null =>
        'Run backend check to see whether this phone exposes this backend.',
      _ when _isCompatibleWithoutBenchmark(record!) =>
        'Compatible on this device. AI can use it now. Run speed benchmark to measure timing here.',
      _ when !record!.available => record!.failureReason ?? 'Unavailable',
      _ when !record!.compatible => record!.failureReason ?? 'Incompatible',
      _ when aiRuntimeProfileUsesProxyTiming(record!) =>
        'Timing is approximate. Refine ${record!.promptMs} ms | action extract ${record!.realisticCaseMs} ms',
      _ when !record!.successful => record!.failureReason ?? 'Benchmark failed',
      _ when !_hasTokenTiming(record!) =>
        'Timing incomplete. This benchmark generated no timing tokens, so zero chat/decode values are ignored. Refine ${record!.promptMs} ms | action extract ${record!.realisticCaseMs} ms',
      _ =>
        'Backend score ${record!.score.toStringAsFixed(1)} | refine ${record!.promptMs} ms | chat starts ${record!.firstTokenMs} ms | short chat ~$estimatedShortChatMs ms | action extract ${record!.realisticCaseMs} ms',
    };
    final displaySubtitle = [
      subtitle,
      if (proxyTimingNote != null && proxyTimingNote.isNotEmpty)
        proxyTimingNote,
      if (benchmarkNote != null && benchmarkNote.isNotEmpty) benchmarkNote,
    ].join('\n');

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

class _LiteRtExecutorBenchmarkTile extends StatelessWidget {
  const _LiteRtExecutorBenchmarkTile({
    required this.label,
    required this.record,
    required this.isSelected,
    required this.isBest,
  });

  final String label;
  final AiRuntimeProfileRecord? record;
  final bool isSelected;
  final bool isBest;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final proxyTimingNote =
        record == null ? null : aiRuntimeProfileProxyTimingNote(record!);
    final subtitle = switch (record) {
      null =>
        'No saved timing row yet. Run the LiteRT quick benchmark to save CPU-vs-GPU timing here.',
      _ when !record!.available => record!.failureReason ?? 'Unavailable',
      _ when !record!.compatible => record!.failureReason ?? 'Incompatible',
      _ when aiRuntimeProfileUsesProxyTiming(record!) =>
        'Timing is approximate. Total ${record!.realisticCaseMs > 0 ? record!.realisticCaseMs : record!.promptMs} ms${_liteRtExecutorActualSuffix(record!)}',
      _ when !record!.successful => record!.failureReason ?? 'Benchmark failed',
      _ when !_hasTokenTiming(record!) =>
        'Timing incomplete. The executor finished without enough generated tokens to trust the numbers.',
      _ =>
        'Chat starts ${record!.firstTokenMs} ms | short chat ~${record!.firstTokenMs + (record!.decodeMsPerToken * 10).round()} ms | total ${record!.realisticCaseMs > 0 ? record!.realisticCaseMs : record!.promptMs} ms${_liteRtExecutorActualSuffix(record!)}',
    };

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: Text(label, style: theme.textTheme.titleSmall)),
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
                  label: 'Selected',
                  backgroundColor: theme.colorScheme.secondaryContainer,
                  foregroundColor: theme.colorScheme.onSecondaryContainer,
                ),
              ],
            ],
          ),
          const SizedBox(height: 4),
          Text(
            [
              subtitle,
              if (proxyTimingNote != null && proxyTimingNote.isNotEmpty)
                proxyTimingNote,
            ].join('\n'),
            style: theme.textTheme.bodySmall,
          ),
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

class _RuntimeChip extends StatelessWidget {
  const _RuntimeChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppTheme.softSurfaceColor(context),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: AppTheme.borderColorFor(context, opacity: 0.78),
        ),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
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

String _installLabel(
  BuildContext context,
  String installState, {
  String? installSource,
  AiManagedModel? model,
}) {
  switch (installState) {
    case AiModelInstallState.ready:
      return localizedText(
        context,
        en: 'Ready',
        ar: 'Ø¬Ø§Ù‡Ø²',
        de: 'Bereit',
        ru: 'Ð“Ð¾Ñ‚Ð¾Ð²Ð¾',
      );
    case AiModelInstallState.downloading:
      return localizedText(
        context,
        en: 'Downloading',
        ar: 'Ø¬Ø§Ø±Ù Ø§Ù„ØªÙ†Ø²ÙŠÙ„',
        de: 'Wird heruntergeladen',
        ru: 'Ð—Ð°Ð³Ñ€ÑƒÐ·ÐºÐ°',
      );
    case AiModelInstallState.downloaded:
      return localizedText(
        context,
        en: 'Downloaded',
        ar: 'ØªÙ… Ø§Ù„ØªÙ†Ø²ÙŠÙ„',
        de: 'Heruntergeladen',
        ru: 'Ð—Ð°Ð³Ñ€ÑƒÐ¶ÐµÐ½Ð¾',
      );
    case AiModelInstallState.verifying:
      return installSource == AiModelInstallSource.manualLocalFile
          ? localizedText(
              context,
              en: 'Verifying',
              ar: 'Ø¬Ø§Ø±Ù Ø§Ù„ØªØ­Ù‚Ù‚',
              de: 'Wird geprÃ¼ft',
              ru: 'ÐŸÑ€Ð¾Ð²ÐµÑ€ÐºÐ°',
            )
          : localizedText(
              context,
              en: 'Finishing',
              ar: 'Ø¬Ø§Ø±Ù Ø§Ù„ØªØ«Ø¨ÙŠØª',
              de: 'Wird installiert',
              ru: 'Ð£ÑÑ‚Ð°Ð½Ð¾Ð²ÐºÐ°',
            );
    case AiModelInstallState.failed:
      return installSource == AiModelInstallSource.manualLocalFile
          ? localizedText(
              context,
              en: 'Local file missing',
              ar: 'Ø§Ù„Ù…Ù„Ù Ø§Ù„Ù…Ø­Ù„ÙŠ Ù…ÙÙ‚ÙˆØ¯',
              de: 'Lokale Datei fehlt',
              ru: 'Ð›Ð¾ÐºÐ°Ð»ÑŒÐ½Ñ‹Ð¹ Ñ„Ð°Ð¹Ð» Ð¾Ñ‚ÑÑƒÑ‚ÑÑ‚Ð²ÑƒÐµÑ‚',
            )
          : localizedText(
              context,
              en: installSource == AiModelInstallSource.appManagedDownload
                  ? (!aiManagedModelHasConfiguredDownloadSource(model!)
                      ? 'Source unavailable'
                      : 'Download failed')
                  : 'Install failed',
              ar: 'ÙØ´Ù„ Ø§Ù„ØªØ«Ø¨ÙŠØª',
              de: 'Installation fehlgeschlagen',
              ru: 'Ð£ÑÑ‚Ð°Ð½Ð¾Ð²ÐºÐ° Ð½Ðµ ÑƒÐ´Ð°Ð»Ð°ÑÑŒ',
            );
    case AiModelInstallState.updateAvailable:
      return localizedText(
        context,
        en: 'Update available',
        ar: 'ÙŠÙˆØ¬Ø¯ ØªØ­Ø¯ÙŠØ« Ù…ØªØ§Ø­',
        de: 'Update verfÃ¼gbar',
        ru: 'Ð”Ð¾ÑÑ‚ÑƒÐ¿Ð½Ð¾ Ð¾Ð±Ð½Ð¾Ð²Ð»ÐµÐ½Ð¸Ðµ',
      );
    case AiModelInstallState.notDownloaded:
    default:
      return installSource == AiModelInstallSource.manualLocalFile
          ? localizedText(
              context,
              en: 'Waiting for local file',
              ar: 'Ø¨Ø§Ù†ØªØ¸Ø§Ø± Ø§Ù„Ù…Ù„Ù Ø§Ù„Ù…Ø­Ù„ÙŠ',
              de: 'Warte auf lokale Datei',
              ru: 'ÐžÐ¶Ð¸Ð´Ð°Ð½Ð¸Ðµ Ð»Ð¾ÐºÐ°Ð»ÑŒÐ½Ð¾Ð³Ð¾ Ñ„Ð°Ð¹Ð»Ð°',
            )
          : localizedText(
              context,
              en: installSource == AiModelInstallSource.appManagedDownload
                  ? (!aiManagedModelHasConfiguredDownloadSource(model!)
                      ? 'Source unavailable'
                      : 'Ready to download')
                  : 'Not installed',
              ar: 'ØºÙŠØ± Ù…Ø«Ø¨Øª',
              de: 'Nicht installiert',
              ru: 'ÐÐµ ÑƒÑÑ‚Ð°Ð½Ð¾Ð²Ð»ÐµÐ½Ð¾',
            );
  }
}

String _downloadProgressLabel(
  BuildContext context, {
  required int downloadedBytes,
  required int totalBytes,
  String? statusDetail,
}) {
  final percent = totalBytes > 0
      ? ((downloadedBytes / totalBytes).clamp(0.0, 1.0) * 100).floor()
      : 0;
  final stateLabel = switch (statusDetail) {
    'queued' => localizedText(
        context,
        en: 'Queued',
        ar: 'في الانتظار',
        de: 'In Warteschlange',
        ru: 'В очереди',
      ),
    'waiting_for_network' => localizedText(
        context,
        en: 'Waiting for network',
        ar: 'بانتظار الشبكة',
        de: 'Warten auf Netzwerk',
        ru: 'Ожидание сети',
      ),
    'waiting_to_retry' => localizedText(
        context,
        en: 'Waiting to retry',
        ar: 'بانتظار إعادة المحاولة',
        de: 'Warten auf neuen Versuch',
        ru: 'Ожидание повтора',
      ),
    'queued_for_wifi' => localizedText(
        context,
        en: 'Queued for Wi-Fi',
        ar: 'في الانتظار لشبكة Wi-Fi',
        de: 'Für WLAN vorgemerkt',
        ru: 'Ожидание Wi‑Fi',
      ),
    'paused_by_system' => localizedText(
        context,
        en: 'Paused by system',
        ar: 'موقوف بواسطة النظام',
        de: 'Vom System pausiert',
        ru: 'Приостановлено системой',
      ),
    _ => localizedText(
        context,
        en: 'Downloading',
        ar: 'جارٍ التنزيل',
        de: 'Wird heruntergeladen',
        ru: 'Загрузка',
      ),
  };
  return '$stateLabel • $percent% • ${_formatBytes(downloadedBytes)} of ${_formatBytes(totalBytes)}';
}

String _performanceModeLabel(BuildContext context, AiPerformanceMode mode) {
  switch (mode) {
    case AiPerformanceMode.balanced:
      return localizedText(
        context,
        en: 'Balanced',
        ar: 'Ù…ØªÙˆØ§Ø²Ù†',
        de: 'Ausgewogen',
        ru: 'Ð¡Ð±Ð°Ð»Ð°Ð½ÑÐ¸Ñ€Ð¾Ð²Ð°Ð½Ð½Ñ‹Ð¹',
      );
    case AiPerformanceMode.fastestResponse:
      return localizedText(
        context,
        en: 'Fastest response',
        ar: 'Ø£Ø³Ø±Ø¹ Ø§Ø³ØªØ¬Ø§Ø¨Ø©',
        de: 'Schnellste Antwort',
        ru: 'Ð¡Ð°Ð¼Ñ‹Ð¹ Ð±Ñ‹ÑÑ‚Ñ€Ñ‹Ð¹ Ð¾Ñ‚ÐºÐ»Ð¸Ðº',
      );
    case AiPerformanceMode.batterySaver:
      return localizedText(
        context,
        en: 'Battery saver',
        ar: 'ØªÙˆÙÙŠØ± Ø§Ù„Ø¨Ø·Ø§Ø±ÙŠØ©',
        de: 'Batteriesparen',
        ru: 'Ð­ÐºÐ¾Ð½Ð¾Ð¼Ð¸Ñ Ð±Ð°Ñ‚Ð°Ñ€ÐµÐ¸',
      );
    case AiPerformanceMode.stable:
      return localizedText(
        context,
        en: 'Stable',
        ar: 'Ù…Ø³ØªÙ‚Ø±',
        de: 'Stabil',
        ru: 'Ð¡Ñ‚Ð°Ð±Ð¸Ð»ÑŒÐ½Ñ‹Ð¹',
      );
  }
}

String _formatBytes(int bytes) {
  return formatManagedModelSizeGb(bytes);
}

String _runtimeInstallSourceLabel(String installSource) {
  return switch (installSource) {
    AiModelInstallSource.appManagedDownload => 'App-managed download',
    AiModelInstallSource.manualLocalFile => 'Manual local file',
    AiModelInstallSource.bundledAsset => 'Bundled app asset',
    _ => installSource,
  };
}

bool _hasTokenTiming(AiRuntimeProfileRecord record) {
  return aiRuntimeProfileHasTokenTiming(record);
}

bool _isCompatibleWithoutBenchmark(AiRuntimeProfileRecord record) {
  return aiRuntimeProfileIsCompatibleWithoutBenchmark(record);
}

String _liteRtExecutorDisplayLabel(String? executor) {
  return switch (normalizeLiteRtRuntimeExecutor(executor)) {
    'cpu' => 'CPU',
    'gpu' => 'GPU',
    _ => 'Auto',
  };
}

String _liteRtExecutorProfileLine(AiRuntimeProfileRecord record) {
  final requested =
      normalizeLiteRtRuntimeExecutor(record.requestedRuntimeExecutor) ??
          normalizeLiteRtRuntimeExecutor(record.runtimeExecutor);
  final actual = normalizeLiteRtRuntimeExecutor(record.actualRuntimeExecutor);
  final baseLabel = _liteRtExecutorDisplayLabel(requested);
  final actualSuffix = actual == null || actual == requested
      ? ''
      : ' -> actual ${_liteRtExecutorDisplayLabel(actual)}';
  final status = aiRuntimeProfileTimingStatusLabel(record);
  if (!aiRuntimeProfileHasBenchmarkResult(record)) {
    return '$baseLabel$actualSuffix: $status';
  }
  final chatSummary = record.firstTokenMs > 0 || record.decodeMsPerToken > 0
      ? 'chat ${record.firstTokenMs} ms / ${record.decodeMsPerToken.toStringAsFixed(1)} ms-token'
      : 'chat timing unavailable';
  return '$baseLabel$actualSuffix: $status | refine ${record.promptMs} ms | $chatSummary';
}

String _liteRtBenchmarkHeadline({
  required List<AiRuntimeProfileRecord> profiles,
  required String? selectedExecutor,
  required AiRuntimeProfileRecord? bestProfile,
}) {
  AiRuntimeProfileRecord? cpu;
  AiRuntimeProfileRecord? gpu;
  for (final profile in profiles) {
    final executor = normalizeLiteRtRuntimeExecutor(profile.runtimeExecutor) ??
        normalizeLiteRtRuntimeExecutor(profile.requestedRuntimeExecutor);
    if (executor == 'cpu' && cpu == null) {
      cpu = profile;
    } else if (executor == 'gpu' && gpu == null) {
      gpu = profile;
    }
  }
  final parts = <String>[];
  if (cpu != null) {
    parts.add('CPU ${_liteRtExecutorTimingSummary(cpu)}');
  }
  if (gpu != null) {
    parts.add('GPU ${_liteRtExecutorTimingSummary(gpu)}');
  }
  final winnerExecutor = bestProfile == null
      ? null
      : normalizeLiteRtRuntimeExecutor(bestProfile.runtimeExecutor) ??
          normalizeLiteRtRuntimeExecutor(bestProfile.actualRuntimeExecutor);
  if (winnerExecutor != null) {
    parts.add('winner ${_liteRtExecutorDisplayLabel(winnerExecutor)}');
  }
  if (selectedExecutor != null && selectedExecutor.isNotEmpty) {
    parts.add('selected ${_liteRtExecutorDisplayLabel(selectedExecutor)}');
  }
  return parts.isEmpty
      ? 'Run the LiteRT quick benchmark to compare CPU and GPU on this device.'
      : 'LiteRT benchmark: ${parts.join(' | ')}';
}

String _liteRtExecutorTimingSummary(AiRuntimeProfileRecord record) {
  if (!record.available) {
    return 'unavailable';
  }
  if (!record.compatible) {
    return 'incompatible';
  }
  if (!record.successful) {
    return record.failureReason ?? 'failed';
  }
  if (!_hasTokenTiming(record)) {
    return 'timing incomplete';
  }
  final shortChatMs =
      record.firstTokenMs + (record.decodeMsPerToken * 10).round();
  final actual = normalizeLiteRtRuntimeExecutor(record.actualRuntimeExecutor);
  final requested =
      normalizeLiteRtRuntimeExecutor(record.requestedRuntimeExecutor) ??
          normalizeLiteRtRuntimeExecutor(record.runtimeExecutor);
  final actualSuffix = actual == null || requested == actual
      ? ''
      : ' actual ${_liteRtExecutorDisplayLabel(actual)}';
  return '~$shortChatMs ms short chat$actualSuffix';
}

String _liteRtExecutorActualSuffix(AiRuntimeProfileRecord record) {
  final actual = normalizeLiteRtRuntimeExecutor(record.actualRuntimeExecutor);
  final requested =
      normalizeLiteRtRuntimeExecutor(record.requestedRuntimeExecutor) ??
          normalizeLiteRtRuntimeExecutor(record.runtimeExecutor);
  if (actual == null || requested == null || actual == requested) {
    return '';
  }
  return ' | actual ${_liteRtExecutorDisplayLabel(actual)} fallback';
}

// ignore: unused_element
String _thermalSummaryLine(
  BuildContext context,
  AiThermalGuardState state, {
  AiCoolingStatus? coolingStatus,
}) {
  final snapshot = state.snapshot;
  final level = switch (snapshot.level) {
    DeviceThermalLevel.normal => localizedText(
        context,
        en: 'Normal',
        ar: 'Ø·Ø¨ÙŠØ¹ÙŠ',
        de: 'Normal',
        ru: 'ÐÐ¾Ñ€Ð¼Ð°Ð»ÑŒÐ½Ð¾',
      ),
    DeviceThermalLevel.warm => localizedText(
        context,
        en: 'Warm',
        ar: 'Ø¯Ø§ÙØ¦',
        de: 'Warm',
        ru: 'Ð¢Ñ‘Ð¿Ð»Ñ‹Ð¹',
      ),
    DeviceThermalLevel.hot => localizedText(
        context,
        en: 'Hot',
        ar: 'Ø­Ø§Ø±',
        de: 'HeiÃŸ',
        ru: 'Ð“Ð¾Ñ€ÑÑ‡Ð¸Ð¹',
      ),
    DeviceThermalLevel.critical => localizedText(
        context,
        en: 'Critical',
        ar: 'Ø­Ø±Ø¬',
        de: 'Kritisch',
        ru: 'ÐšÑ€Ð¸Ñ‚Ð¸Ñ‡Ð½Ð¾',
      ),
    DeviceThermalLevel.shutdown => localizedText(
        context,
        en: 'Shutdown',
        ar: 'Ø¥ÙŠÙ‚Ø§Ù',
        de: 'Abschaltung',
        ru: 'ÐžÑ‚ÐºÐ»ÑŽÑ‡ÐµÐ½Ð¸Ðµ',
      ),
    DeviceThermalLevel.unknown => localizedText(
        context,
        en: 'Unknown',
        ar: 'ØºÙŠØ± Ù…Ø¹Ø±ÙˆÙ',
        de: 'Unbekannt',
        ru: 'ÐÐµÐ¸Ð·Ð²ÐµÑÑ‚Ð½Ð¾',
      ),
  };
  final statusName = snapshot.thermalStatusName == 'unknown'
      ? ''
      : ' (${snapshot.thermalStatusName})';
  if (coolingStatus?.kind == AiCoolingStatusKind.warm) {
    return localizedText(
      context,
      en: 'Current guard level: $level$statusName. QtO is in safer AI mode.',
      ar: 'Ù…Ø³ØªÙˆÙ‰ Ø§Ù„Ø­Ù…Ø§ÙŠØ© Ø§Ù„Ø­Ø§Ù„ÙŠ: $level$statusName. QtO ÙÙŠ ÙˆØ¶Ø¹ Ø°ÙƒØ§Ø¡ Ø£ÙƒØ«Ø± Ø£Ù…Ø§Ù†Ù‹Ø§.',
      de: 'Aktuelle Schutzstufe: $level$statusName. QtO ist im sichereren KI-Modus.',
      ru: 'Ð¢ÐµÐºÑƒÑ‰Ð¸Ð¹ ÑƒÑ€Ð¾Ð²ÐµÐ½ÑŒ Ð·Ð°Ñ‰Ð¸Ñ‚Ñ‹: $level$statusName. QtO Ñ€Ð°Ð±Ð¾Ñ‚Ð°ÐµÑ‚ Ð² Ð±Ð¾Ð»ÐµÐµ Ð±ÐµÐ·Ð¾Ð¿Ð°ÑÐ½Ð¾Ð¼ Ñ€ÐµÐ¶Ð¸Ð¼Ðµ Ð˜Ð˜.',
    );
  }
  if (coolingStatus?.kind == AiCoolingStatusKind.hot) {
    return localizedText(
      context,
      en: 'Current guard level: $level$statusName. QtO is cooling down.',
      ar: 'Ù…Ø³ØªÙˆÙ‰ Ø§Ù„Ø­Ù…Ø§ÙŠØ© Ø§Ù„Ø­Ø§Ù„ÙŠ: $level$statusName. QtO ÙŠØ¯Ø®Ù„ ÙÙŠ ÙØªØ±Ø© ØªØ¨Ø±ÙŠØ¯.',
      de: 'Aktuelle Schutzstufe: $level$statusName. QtO kÃ¼hlt ab.',
      ru: 'Ð¢ÐµÐºÑƒÑ‰Ð¸Ð¹ ÑƒÑ€Ð¾Ð²ÐµÐ½ÑŒ Ð·Ð°Ñ‰Ð¸Ñ‚Ñ‹: $level$statusName. QtO Ð¾Ñ…Ð»Ð°Ð¶Ð´Ð°ÐµÑ‚ÑÑ.',
    );
  }
  if (coolingStatus?.kind == AiCoolingStatusKind.critical) {
    return localizedText(
      context,
      en: 'Current guard level: $level$statusName. AI is paused for safety.',
      ar: 'Ù…Ø³ØªÙˆÙ‰ Ø§Ù„Ø­Ù…Ø§ÙŠØ© Ø§Ù„Ø­Ø§Ù„ÙŠ: $level$statusName. ØªÙ… Ø¥ÙŠÙ‚Ø§Ù Ø§Ù„Ø°ÙƒØ§Ø¡ Ù…Ø¤Ù‚ØªÙ‹Ø§ Ù„Ù„Ø³Ù„Ø§Ù…Ø©.',
      de: 'Aktuelle Schutzstufe: $level$statusName. Die KI ist aus SicherheitsgrÃ¼nden pausiert.',
      ru: 'Ð¢ÐµÐºÑƒÑ‰Ð¸Ð¹ ÑƒÑ€Ð¾Ð²ÐµÐ½ÑŒ Ð·Ð°Ñ‰Ð¸Ñ‚Ñ‹: $level$statusName. Ð˜Ð˜ Ð¿Ñ€Ð¸Ð¾ÑÑ‚Ð°Ð½Ð¾Ð²Ð»ÐµÐ½ Ð´Ð»Ñ Ð±ÐµÐ·Ð¾Ð¿Ð°ÑÐ½Ð¾ÑÑ‚Ð¸.',
    );
  }
  return localizedText(
    context,
    en: 'Current guard level: $level$statusName',
    ar: 'Ù…Ø³ØªÙˆÙ‰ Ø§Ù„Ø­Ù…Ø§ÙŠØ© Ø§Ù„Ø­Ø§Ù„ÙŠ: $level$statusName',
    de: 'Aktuelle Schutzstufe: $level$statusName',
    ru: 'Ð¢ÐµÐºÑƒÑ‰Ð¸Ð¹ ÑƒÑ€Ð¾Ð²ÐµÐ½ÑŒ Ð·Ð°Ñ‰Ð¸Ñ‚Ñ‹: $level$statusName',
  );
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
