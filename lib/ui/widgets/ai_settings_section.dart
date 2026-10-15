import 'dart:convert';
import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mind_flow/ai/ai_model_download_manager.dart';
import 'package:mind_flow/ai/application/ai_cooling_status.dart';
import 'package:mind_flow/ai/application/ai_chat_service.dart';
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
import 'package:mind_flow/platform/android_managed_model_download_bridge.dart';
import 'package:mind_flow/platform/thermal_guard_service.dart';
import 'package:mind_flow/theme/app_theme.dart';
import 'package:mind_flow/ui/components/app_dialog_shell.dart';
import 'package:mind_flow/ui/components/ai_runtime_control_confirmation_dialog.dart';
import 'package:mind_flow/ui/components/app_top_notification.dart';
import 'package:mind_flow/ui/components/metered_model_download_confirmation.dart';
import 'package:mind_flow/ui/state/ai_runtime_action_feedback.dart';
import 'package:mind_flow/ui/state/ai_runtime_localizations.dart';

class AiSettingsSection extends ConsumerStatefulWidget {
  const AiSettingsSection({super.key});

  @override
  ConsumerState<AiSettingsSection> createState() => _AiSettingsSectionState();
}

class _AiSettingsSectionState extends ConsumerState<AiSettingsSection>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      unawaited(
        ref.read(aiRuntimeManagerProvider).refreshInstalledModelStates(),
      );
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || !mounted) {
      return;
    }
    unawaited(
      ref.read(aiRuntimeManagerProvider).refreshInstalledModelStates(),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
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
    final runtimeCapabilities = ref.watch(aiRuntimeCapabilitiesProvider);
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
              runtimeCapabilities: runtimeCapabilities,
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
                  ar: 'تسريع الجهاز',
                  de: 'Gerätebeschleunigung',
                  ru: 'Ускорение устройства',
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
                            ar: 'عرض تفاصيل التسريع',
                            de: 'Beschleunigungsdetails anzeigen',
                            ru: 'Показать детали ускорения',
                          ),
                        ),
                        children: [
                          const SizedBox(height: 4),
                          Text(
                            localizedText(
                              context,
                              en: 'Detected GPU family: ${androidGpuFamilyLabel(androidBackendPlan.gpuFamily)}',
                              ar: 'فئة المعالج الرسومي المكتشفة: ${androidGpuFamilyLabel(androidBackendPlan.gpuFamily)}',
                              de: 'Erkannte GPU-Familie: ${androidGpuFamilyLabel(androidBackendPlan.gpuFamily)}',
                              ru: 'Обнаруженное семейство GPU: ${androidGpuFamilyLabel(androidBackendPlan.gpuFamily)}',
                            ),
                            style: theme.textTheme.bodySmall,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            localizedText(
                              context,
                              en: 'Recommended backend: ${androidBackendPlan.preferredBackend.label}',
                              ar: 'الواجهة الموصى بها: ${androidBackendPlan.preferredBackend.label}',
                              de: 'Empfohlenes Backend: ${androidBackendPlan.preferredBackend.label}',
                              ru: 'Рекомендуемый бэкенд: ${androidBackendPlan.preferredBackend.label}',
                            ),
                            style: theme.textTheme.bodySmall,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            localizedText(
                              context,
                              en: 'Driver / API: ${androidBackendPlan.driverApiLabel}',
                              ar: 'برنامج التشغيل / الواجهة: ${androidBackendPlan.driverApiLabel}',
                              de: 'Treiber / API: ${androidBackendPlan.driverApiLabel}',
                              ru: 'Драйвер / API: ${androidBackendPlan.driverApiLabel}',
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
                              ar: 'مسار المعالج الرسومي: ${androidBackendPlan.vulkanStatus}',
                              de: 'GPU-Pfad: ${androidBackendPlan.vulkanStatus}',
                              ru: 'Путь GPU: ${androidBackendPlan.vulkanStatus}',
                            ),
                            style: theme.textTheme.bodySmall,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            localizedText(
                              context,
                              en: 'NPU path: ${androidBackendPlan.qnnStatus}',
                              ar: 'مسار وحدة المعالجة العصبية: ${androidBackendPlan.qnnStatus}',
                              de: 'NPU-Pfad: ${androidBackendPlan.qnnStatus}',
                              ru: 'Путь NPU: ${androidBackendPlan.qnnStatus}',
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
                ar: 'النماذج',
                de: 'Modelle',
                ru: 'Модели',
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    localizedText(
                      context,
                      en: 'The active local model depends on what this phone can verify. Faster backends stay active only after runtime checks pass.',
                      ar: 'يعتمد النموذج المحلي النشط على ما يستطيع هذا الهاتف التحقق منه. تبقى المسارات الأسرع نشطة فقط بعد نجاح فحوصات وقت التشغيل.',
                      de: 'Das aktive lokale Modell hängt davon ab, was dieses Telefon verifizieren kann. Schnellere Backends bleiben erst aktiv, wenn die Laufzeitprüfungen erfolgreich sind.',
                      ru: 'Активная локальная модель зависит от того, что этот телефон может проверить. Более быстрые пути остаются активными только после успешной проверки среды выполнения.',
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
                            ? () => _installModel(context, model)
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
                            ? () async {
                                final confirmed =
                                    await showManagedModelRemovalConfirmationDialog(
                                  context,
                                  model.displayName,
                                  isActive: model.isActive,
                                  isFinishingSetup: model.installState ==
                                      AiModelInstallState.verifying,
                                );
                                if (!confirmed || !context.mounted) {
                                  return;
                                }
                                await _runAction(
                                  context,
                                  () => ref
                                      .read(aiRuntimeManagerProvider)
                                      .removeModel(model.modelId),
                                  pendingMessage: localizedText(
                                    context,
                                    en: 'Removing ${model.displayName} from app storage...',
                                    ar: 'جارٍ إزالة ${model.displayName} من مساحة تخزين التطبيق...',
                                    de: '${model.displayName} wird aus dem App-Speicher entfernt...',
                                    ru: 'Удаляется ${model.displayName} из хранилища приложения...',
                                  ),
                                  successMessage: localizedText(
                                    context,
                                    en: '${model.displayName} removed.',
                                    ar: 'تمت إزالة ${model.displayName}.',
                                    de: '${model.displayName} wurde entfernt.',
                                    ru: '${model.displayName} удалена.',
                                  ),
                                );
                              }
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
                ar: 'وضع الأداء',
                de: 'Leistungsmodus',
                ru: 'Режим производительности',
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
                            ar: 'جارٍ تطبيق وضع ${_performanceModeLabel(context, mode)}...',
                            de: 'Modus ${_performanceModeLabel(context, mode)} wird angewendet...',
                            ru: 'Применяется режим ${_performanceModeLabel(context, mode)}...',
                          ),
                          successMessage: localizedText(
                            context,
                            en: '${_performanceModeLabel(context, mode)} selected.',
                            ar: 'تم اختيار ${_performanceModeLabel(context, mode)}.',
                            de: '${_performanceModeLabel(context, mode)} ausgewählt.',
                            ru: 'Выбран режим ${_performanceModeLabel(context, mode)}.',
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
                title: localizedText(
                  context,
                  en: 'LiteRT Executor',
                  ar: 'منفذ LiteRT',
                  de: 'LiteRT-Ausführung',
                  ru: 'Исполнитель LiteRT',
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      activeModel?.modelId == 'gemma-3-1b-it-litert-lm'
                          ? localizedText(
                              context,
                              en: 'Choose the preferred LiteRT path here. Gemma 3 starts on CPU by default.',
                              ar: 'اختر مسار LiteRT المفضل هنا. يبدأ Gemma 3 على المعالج المركزي افتراضيًا.',
                              de: 'Wähle hier den bevorzugten LiteRT-Pfad. Gemma 3 startet standardmäßig auf der CPU.',
                              ru: 'Выберите здесь предпочтительный путь LiteRT. Gemma 3 по умолчанию запускается на CPU.',
                            )
                          : localizedText(
                              context,
                              en: 'Choose the preferred LiteRT path here. Auto keeps GPU first with CPU fallback.',
                              ar: 'اختر مسار LiteRT المفضل هنا. يبقي الوضع التلقائي المعالج الرسومي أولًا مع الرجوع إلى المعالج المركزي.',
                              de: 'Wähle hier den bevorzugten LiteRT-Pfad. Auto hält die GPU zuerst mit CPU-Fallback.',
                              ru: 'Выберите здесь предпочтительный путь LiteRT. В режиме Auto сначала используется GPU с откатом на CPU.',
                            ),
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
                                pendingMessage: localizedText(
                                  context,
                                  en: 'Applying LiteRT executor ${preference.value.toUpperCase()}...',
                                  ar: 'جارٍ تطبيق منفذ LiteRT ${preference.value.toUpperCase()}...',
                                  de: 'LiteRT-Ausführung ${preference.value.toUpperCase()} wird angewendet...',
                                  ru: 'Применяется исполнитель LiteRT ${preference.value.toUpperCase()}...',
                                ),
                                successMessage: localizedText(
                                  context,
                                  en: 'LiteRT executor set to ${preference.value.toUpperCase()}.',
                                  ar: 'تم ضبط منفذ LiteRT على ${preference.value.toUpperCase()}.',
                                  de: 'LiteRT-Ausführung auf ${preference.value.toUpperCase()} gesetzt.',
                                  ru: 'Исполнитель LiteRT установлен на ${preference.value.toUpperCase()}.',
                                ),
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
              title: localizedText(
                context,
                en: 'Backend',
                ar: 'الواجهة',
                de: 'Backend',
                ru: 'Бэкенд',
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    manualOverride == null
                        ? localizedText(
                            context,
                            en: 'Current override: Auto',
                            ar: 'التجاوز الحالي: تلقائي',
                            de: 'Aktuelle Vorgabe: Auto',
                            ru: 'Текущее переопределение: Авто',
                          )
                        : localizedText(
                            context,
                            en: 'Current override: ${manualOverride.label}',
                            ar: 'التجاوز الحالي: ${manualOverride.label}',
                            de: 'Aktuelle Vorgabe: ${manualOverride.label}',
                            ru: 'Текущее переопределение: ${manualOverride.label}',
                          ),
                    style: theme.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    Platform.isIOS
                        ? localizedText(
                            context,
                            en: 'iPhone backends only.',
                            ar: 'واجهات iPhone فقط.',
                            de: 'Nur iPhone-Backends.',
                            ru: 'Только бэкенды iPhone.',
                          )
                        : localizedText(
                            context,
                            en: 'Android backends only.',
                            ar: 'واجهات Android فقط.',
                            de: 'Nur Android-Backends.',
                            ru: 'Только Android-бэкенды.',
                          ),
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
                        child: Text(
                          localizedText(
                            context,
                            en: 'Choose backend',
                            ar: 'اختر الواجهة',
                            de: 'Backend wählen',
                            ru: 'Выбрать бэкенд',
                          ),
                        ),
                      ),
                      OutlinedButton(
                        onPressed: selection?.manualOverrideBackend == null
                            ? null
                            : () => _runAction(
                                  context,
                                  () => ref
                                      .read(aiRuntimeManagerProvider)
                                      .resetToAuto(),
                                  pendingMessage: localizedText(
                                    context,
                                    en: 'Resetting backend override to Auto...',
                                    ar: 'جارٍ إعادة تجاوز الواجهة إلى الوضع التلقائي...',
                                    de: 'Backend-Vorgabe wird auf Auto zurückgesetzt...',
                                    ru: 'Переопределение бэкенда сбрасывается на Авто...',
                                  ),
                                  successMessage: localizedText(
                                    context,
                                    en: 'AI backend reset to Auto.',
                                    ar: 'تمت إعادة واجهة الذكاء إلى الوضع التلقائي.',
                                    de: 'KI-Backend auf Auto zurückgesetzt.',
                                    ru: 'Бэкенд ИИ сброшен на Авто.',
                                  ),
                                ),
                        child: Text(
                          localizedText(
                            context,
                            en: 'Reset to auto',
                            ar: 'إعادة إلى التلقائي',
                            de: 'Auf Auto zurücksetzen',
                            ru: 'Сбросить на Авто',
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            _SectionCard(
              title: localizedText(
                context,
                en: 'Actions',
                ar: 'الإجراءات',
                de: 'Aktionen',
                ru: 'Действия',
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    liteRtDeepBenchmarkDisabled
                        ? localizedText(
                            context,
                            en: 'Run backend check for safe compatibility. Use speed benchmark for practical LiteRT timing.',
                            ar: 'شغّل فحص الواجهة للتحقق من التوافق الآمن. استخدم قياس السرعة للحصول على توقيت LiteRT العملي.',
                            de: 'Führe die Backend-Prüfung für sichere Kompatibilität aus. Nutze den Geschwindigkeitsbenchmark für praktische LiteRT-Zeitwerte.',
                            ru: 'Запустите проверку бэкенда для безопасной совместимости. Используйте скоростной бенчмарк для практических замеров LiteRT.',
                          )
                        : localizedText(
                            context,
                            en: 'Run backend check for safe compatibility. Use speed benchmark for practical timing numbers.',
                            ar: 'شغّل فحص الواجهة للتحقق من التوافق الآمن. استخدم قياس السرعة للحصول على أرقام توقيت عملية.',
                            de: 'Führe die Backend-Prüfung für sichere Kompatibilität aus. Nutze den Geschwindigkeitsbenchmark für praktische Zeitwerte.',
                            ru: 'Запустите проверку бэкенда для безопасной совместимости. Используйте скоростной бенчмарк для практических замеров времени.',
                          ),
                    style: theme.textTheme.bodySmall,
                  ),
                  if (Platform.isAndroid) ...[
                    const SizedBox(height: 8),
                    Text(
                      localizedText(
                        context,
                        en: 'Clear accelerator lock removes saved safety blocks without deleting the local model file.',
                        ar: 'يؤدي مسح قفل المسرّع إلى إزالة قيود الأمان المحفوظة من دون حذف ملف النموذج المحلي.',
                        de: '„Beschleuniger-Sperre löschen“ entfernt gespeicherte Sicherheitsblöcke, ohne die lokale Modelldatei zu löschen.',
                        ru: 'Очистка блокировки ускорителя снимает сохранённые защитные блокировки без удаления локального файла модели.',
                      ),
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
                          pendingMessage: localizedText(
                            context,
                            en: 'Checking CPU and available accelerators safely...',
                            ar: 'جارٍ فحص المعالج المركزي والمسرّعات المتاحة بشكل آمن...',
                            de: 'CPU und verfügbare Beschleuniger werden sicher geprüft...',
                            ru: 'Безопасно проверяются CPU и доступные ускорители...',
                          ),
                          successMessage: localizedText(
                            context,
                            en: 'Backend check finished. Compatibility status was refreshed below.',
                            ar: 'اكتمل فحص الواجهة. تم تحديث حالة التوافق أدناه.',
                            de: 'Backend-Prüfung abgeschlossen. Der Kompatibilitätsstatus unten wurde aktualisiert.',
                            ru: 'Проверка бэкенда завершена. Статус совместимости ниже обновлён.',
                          ),
                          allowDismissWhileRunning: true,
                        ),
                        child: Text(
                          localizedText(
                            context,
                            en: 'Run backend check',
                            ar: 'تشغيل فحص الواجهة',
                            de: 'Backend-Prüfung ausführen',
                            ru: 'Запустить проверку бэкенда',
                          ),
                        ),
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
                          pendingMessage: localizedText(
                            context,
                            en: 'Running the quick speed benchmark with the shortened practical chat/note cases...',
                            ar: 'جارٍ تشغيل قياس السرعة السريع بحالات الدردشة والملاحظات المختصرة العملية...',
                            de: 'Der schnelle Geschwindigkeitsbenchmark mit verkürzten praxisnahen Chat-/Notizfällen läuft...',
                            ru: 'Выполняется быстрый скоростной бенчмарк с сокращёнными практическими сценариями чата и заметок...',
                          ),
                          successMessage: localizedText(
                            context,
                            en: 'Quick speed benchmark finished. Shortened timing rows were refreshed below when available.',
                            ar: 'اكتمل قياس السرعة السريع. تم تحديث صفوف التوقيت المختصرة أدناه عند التوفر.',
                            de: 'Schneller Geschwindigkeitsbenchmark abgeschlossen. Die verkürzten Zeitzeilen unten wurden aktualisiert, wenn verfügbar.',
                            ru: 'Быстрый скоростной бенчмарк завершён. Сокращённые строки времени ниже обновлены, если доступны.',
                          ),
                          allowDismissWhileRunning: true,
                        ),
                        icon: const Icon(Icons.speed_rounded),
                        label: Text(
                          localizedText(
                            context,
                            en: 'Run speed benchmark',
                            ar: 'تشغيل قياس السرعة',
                            de: 'Geschwindigkeitsbenchmark ausführen',
                            ru: 'Запустить скоростной бенчмарк',
                          ),
                        ),
                      ),
                      if (activeRuntimeFamily == aiRuntimeFamilyLiteRtLm)
                        OutlinedButton.icon(
                          onPressed: () => _runAction(
                            context,
                            () async {
                              await ref
                                  .read(aiRuntimeManagerProvider)
                                  .runVisionProbeForActiveModel();
                              ref.invalidate(aiRuntimeVisionProbeProvider);
                              ref.invalidate(aiRuntimeCapabilitiesProvider);
                              ref.invalidate(aiChatServiceProvider);
                            },
                            pendingMessage: localizedText(
                              context,
                              en: 'Running the vision check on the active LiteRT model...',
                              ar: 'جارٍ تشغيل فحص الرؤية على نموذج LiteRT النشط...',
                              de: 'Die Sichtprüfung wird mit dem aktiven LiteRT-Modell ausgeführt...',
                              ru: 'Проверка зрения выполняется на активной модели LiteRT...',
                            ),
                            successMessage: localizedText(
                              context,
                              en: 'Vision check finished. Image-chat capability was refreshed below.',
                              ar: 'اكتمل فحص الرؤية. تم تحديث حالة فهم الصور أدناه.',
                              de: 'Sichtprüfung abgeschlossen. Die Bild-Chat-Fähigkeit unten wurde aktualisiert.',
                              ru: 'Проверка зрения завершена. Возможность работы с изображениями ниже обновлена.',
                            ),
                            allowDismissWhileRunning: true,
                          ),
                          icon: const Icon(Icons.image_search_rounded),
                          label: Text(
                            localizedText(
                              context,
                              en: 'Run vision check',
                              ar: 'تشغيل فحص الرؤية',
                              de: 'Sichtprüfung ausführen',
                              ru: 'Запустить проверку зрения',
                            ),
                          ),
                        ),
                      if (activeRuntimeFamily == aiRuntimeFamilyLiteRtLm)
                        OutlinedButton.icon(
                          onPressed: () => _runAction(
                            context,
                            () async {
                              await ref
                                  .read(aiRuntimeManagerProvider)
                                  .runNoteVisionProbeForActiveModel();
                              ref.invalidate(aiRuntimeNoteVisionProbeProvider);
                              ref.invalidate(aiRuntimeCapabilitiesProvider);
                            },
                            pendingMessage: localizedText(
                              context,
                              en: 'Running the note image check on the active LiteRT model...',
                              ar: 'جارٍ تشغيل فحص صور الملاحظات على نموذج LiteRT النشط...',
                              de: 'Die Notizbild-Prüfung wird mit dem aktiven LiteRT-Modell ausgeführt...',
                              ru: 'Проверка изображений заметок выполняется на активной модели LiteRT...',
                            ),
                            successMessage: localizedText(
                              context,
                              en: 'Note image check finished. Note-image capability was refreshed below.',
                              ar: 'اكتمل فحص صور الملاحظات. تم تحديث حالة فهم صور الملاحظات أدناه.',
                              de: 'Notizbild-Prüfung abgeschlossen. Die Notizbild-Fähigkeit unten wurde aktualisiert.',
                              ru: 'Проверка изображений заметок завершена. Возможность работы с изображениями заметок ниже обновлена.',
                            ),
                            allowDismissWhileRunning: true,
                          ),
                          icon: const Icon(Icons.note_alt_outlined),
                          label: Text(
                            localizedText(
                              context,
                              en: 'Run note image check',
                              ar: 'تشغيل فحص صور الملاحظات',
                              de: 'Notizbild-Prüfung ausführen',
                              ru: 'Запустить проверку изображений заметок',
                            ),
                          ),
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
                                  pendingMessage: localizedText(
                                    context,
                                    en: 'Running the deep benchmark with the extended note/chat cases for investigation...',
                                    ar: 'جارٍ تشغيل القياس العميق بحالات الملاحظات والدردشة الموسّعة لأغراض الفحص...',
                                    de: 'Der tiefe Benchmark mit erweiterten Notiz-/Chatfällen zur Untersuchung läuft...',
                                    ru: 'Выполняется глубокий бенчмарк с расширенными сценариями заметок и чата для анализа...',
                                  ),
                                  successMessage: localizedText(
                                    context,
                                    en: 'Deep benchmark finished. Extended timing rows were refreshed below when available.',
                                    ar: 'اكتمل القياس العميق. تم تحديث صفوف التوقيت الموسّعة أدناه عند التوفر.',
                                    de: 'Tiefer Benchmark abgeschlossen. Die erweiterten Zeitzeilen unten wurden aktualisiert, wenn verfügbar.',
                                    ru: 'Глубокий бенчмарк завершён. Расширенные строки времени ниже обновлены, если доступны.',
                                  ),
                                  allowDismissWhileRunning: true,
                                ),
                        icon: const Icon(Icons.science_rounded),
                        label: Text(
                          localizedText(
                            context,
                            en: 'Run deep benchmark',
                            ar: 'تشغيل القياس العميق',
                            de: 'Tiefenbenchmark ausführen',
                            ru: 'Запустить глубокий бенчмарк',
                          ),
                        ),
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
                          pendingMessage: localizedText(
                            context,
                            en: 'Rechecking backend compatibility...',
                            ar: 'جارٍ إعادة فحص توافق الواجهة...',
                            de: 'Backend-Kompatibilität wird erneut geprüft...',
                            ru: 'Повторная проверка совместимости бэкенда...',
                          ),
                          successMessage: localizedText(
                            context,
                            en: 'Compatibility recheck finished.',
                            ar: 'اكتملت إعادة فحص التوافق.',
                            de: 'Kompatibilitätsprüfung abgeschlossen.',
                            ru: 'Повторная проверка совместимости завершена.',
                          ),
                        ),
                        child: Text(
                          localizedText(
                            context,
                            en: 'Recheck compatibility',
                            ar: 'إعادة فحص التوافق',
                            de: 'Kompatibilität erneut prüfen',
                            ru: 'Повторно проверить совместимость',
                          ),
                        ),
                      ),
                      OutlinedButton(
                        onPressed: events.isEmpty
                            ? null
                            : () => _showFallbackHistory(context, events),
                        child: Text(
                          localizedText(
                            context,
                            en: 'History',
                            ar: 'السجل',
                            de: 'Verlauf',
                            ru: 'История',
                          ),
                        ),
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
                            pendingMessage: localizedText(
                              context,
                              en: 'Clearing the saved accelerator lock and stale benchmark results...',
                              ar: 'جارٍ مسح قفل المسرّع المحفوظ ونتائج القياس القديمة...',
                              de: 'Gespeicherte Beschleuniger-Sperre und veraltete Benchmark-Ergebnisse werden gelöscht...',
                              ru: 'Очищается сохранённая блокировка ускорителя и устаревшие результаты бенчмарка...',
                            ),
                            successMessage: localizedText(
                              context,
                              en: 'Accelerator lock cleared. The local model file was kept. Run the backend check again.',
                              ar: 'تم مسح قفل المسرّع. تم الاحتفاظ بملف النموذج المحلي. شغّل فحص الواجهة مرة أخرى.',
                              de: 'Beschleuniger-Sperre gelöscht. Die lokale Modelldatei wurde beibehalten. Führe die Backend-Prüfung erneut aus.',
                              ru: 'Блокировка ускорителя очищена. Локальный файл модели сохранён. Запустите проверку бэкенда снова.',
                            ),
                          ),
                          child: Text(
                            localizedText(
                              context,
                              en: 'Clear accelerator lock',
                              ar: 'مسح قفل المسرّع',
                              de: 'Beschleuniger-Sperre löschen',
                              ru: 'Очистить блокировку ускорителя',
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            _SectionCard(
              title: localizedText(
                context,
                en: 'Backend check details',
                ar: 'تفاصيل فحص الواجهة',
                de: 'Details der Backend-Prüfung',
                ru: 'Детали проверки бэкенда',
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    localizedText(
                      context,
                      en: 'Open this only when you want raw backend details.',
                      ar: 'افتح هذا فقط عندما تريد تفاصيل الواجهة الخام.',
                      de: 'Öffne dies nur, wenn du die rohen Backend-Details sehen willst.',
                      ru: 'Открывайте это только если нужны подробные технические детали бэкенда.',
                    ),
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
                      title: Text(
                        localizedText(
                          context,
                          en: 'View backend details',
                          ar: 'عرض تفاصيل الواجهة',
                          de: 'Backend-Details anzeigen',
                          ru: 'Показать детали бэкенда',
                        ),
                      ),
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
            ar: 'إعدادات الذكاء ما زالت قيد التجهيز. افتح هذه الصفحة مرة أخرى بعد لحظة إذا كان المحرك ما يزال يبدأ.\n\n$error',
            de: 'Die KI-Einstellungen werden noch vorbereitet. Öffne diese Seite in einem Moment erneut, falls die Laufzeit noch startet.\n\n$error',
            ru: 'Настройки ИИ ещё подготавливаются. Откройте эту страницу чуть позже, если среда выполнения всё ещё запускается.\n\n$error',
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
          title: localizedText(
            dialogContext,
            en: 'Select Backend',
            ar: 'اختر الواجهة',
            de: 'Backend auswählen',
            ru: 'Выбрать бэкенд',
          ),
          icon: Icons.tune_rounded,
          maxWidth: 560,
          maxHeight: 560,
          bodyPadding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
          child: ListView(
            shrinkWrap: true,
            children: [
              ListTile(
                title: Text(
                  localizedText(
                    dialogContext,
                    en: 'Auto',
                    ar: 'تلقائي',
                    de: 'Auto',
                    ru: 'Авто',
                  ),
                ),
                subtitle: Text(
                  localizedText(
                    dialogContext,
                    en: 'Use the ranked backend winner',
                    ar: 'استخدم الواجهة الفائزة حسب الترتيب',
                    de: 'Verwende das bestplatzierte Backend',
                    ru: 'Использовать лучший бэкенд по рангу',
                  ),
                ),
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
                    pendingMessage: localizedText(
                      parentContext,
                      en: 'Resetting backend override to Auto...',
                      ar: 'جارٍ إعادة تجاوز الواجهة إلى الوضع التلقائي...',
                      de: 'Backend-Vorgabe wird auf Auto zurückgesetzt...',
                      ru: 'Переопределение бэкенда сбрасывается на Авто...',
                    ),
                    successMessage: localizedText(
                      parentContext,
                      en: 'AI backend reset to Auto.',
                      ar: 'تمت إعادة واجهة الذكاء إلى الوضع التلقائي.',
                      de: 'KI-Backend auf Auto zurückgesetzt.',
                      ru: 'Бэкенд ИИ сброшен на Авто.',
                    ),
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
                            pendingMessage: localizedText(
                              parentContext,
                              en: 'Switching backend to ${backend.label}...',
                              ar: 'جارٍ التبديل إلى واجهة ${backend.label}...',
                              de: 'Wechsel zum Backend ${backend.label}...',
                              ru: 'Переключение на бэкенд ${backend.label}...',
                            ),
                            successMessage: localizedText(
                              parentContext,
                              en: '${backend.label} selected.',
                              ar: 'تم اختيار ${backend.label}.',
                              de: '${backend.label} ausgewählt.',
                              ru: 'Выбран ${backend.label}.',
                            ),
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
        title: localizedText(
          dialogContext,
          en: 'AI Runtime History',
          ar: 'سجل محرك الذكاء',
          de: 'Verlauf der KI-Laufzeit',
          ru: 'История среды ИИ',
        ),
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
                child: Text(
                  localizedText(
                    dialogContext,
                    en: 'Close',
                    ar: 'إغلاق',
                    de: 'Schließen',
                    ru: 'Закрыть',
                  ),
                ),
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

  Future<void> _installModel(
    BuildContext context,
    AiManagedModel model,
  ) async {
    var allowMetered = false;
    if (model.installSource == AiModelInstallSource.appManagedDownload) {
      final decision = await confirmManagedModelDownloadNetwork(
        context,
        bridge: ref.read(androidManagedModelDownloadBridgeProvider),
        modelDisplayName: model.displayName,
        expectedSizeBytes: model.expectedSizeBytes,
      );
      if (!decision.proceed || !context.mounted) {
        return;
      }
      allowMetered = decision.allowMetered;
    }

    await _runAction(
      context,
      () => ref.read(aiRuntimeManagerProvider).installModel(
            model.modelId,
            allowMetered: allowMetered,
          ),
      pendingMessage: model.installSource ==
              AiModelInstallSource.manualLocalFile
          ? 'Verifying ${model.displayName} in local app storage...'
          : model.installSource == AiModelInstallSource.appManagedDownload
              ? null
              : 'Installing ${model.displayName} from the local app package...',
      successMessage:
          model.installSource == AiModelInstallSource.manualLocalFile
              ? '${model.displayName} is ready.'
              : model.installSource == AiModelInstallSource.appManagedDownload
                  ? null
                  : '${model.displayName} installed.',
    );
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
        ar: 'تحميل محرك الذكاء',
        de: 'KI-Laufzeit laden',
        ru: 'Загрузить среду ИИ',
      ),
    AiRuntimeControlAction.unload => localizedText(
        context,
        en: 'Unload AI runtime',
        ar: 'إخراج محرك الذكاء',
        de: 'KI-Laufzeit entladen',
        ru: 'Выгрузить среду ИИ',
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
        ar: 'جارٍ تحميل محرك الذكاء الحالي...',
        de: 'Aktuelle KI-Laufzeit wird geladen...',
        ru: 'Загрузка текущей среды ИИ...',
      ),
    AiRuntimeControlAction.unload => localizedText(
        context,
        en: 'Unloading the current AI runtime...',
        ar: 'جارٍ إخراج محرك الذكاء الحالي...',
        de: 'Aktuelle KI-Laufzeit wird entladen...',
        ru: 'Выгрузка текущей среды ИИ...',
      ),
    AiRuntimeControlAction.pauseQueue => localizedText(
        context,
        en: 'Pausing background AI after the current note finishes...',
        ar: 'سيتم إيقاف الذكاء الخلفي بعد انتهاء الملاحظة الحالية...',
        de: 'Hintergrund-KI wird nach der aktuellen Notiz pausiert...',
        ru: 'Фоновый ИИ будет приостановлен после текущей заметки...',
      ),
    AiRuntimeControlAction.resumeQueue => localizedText(
        context,
        en: 'Resuming the background AI queue...',
        ar: 'جارٍ استئناف قائمة الذكاء الخلفية...',
        de: 'Hintergrund-KI-Warteschlange wird fortgesetzt...',
        ru: 'Возобновление фоновой очереди ИИ...',
      ),
    AiRuntimeControlAction.none => localizedText(
        context,
        en: 'Updating AI runtime control...',
        ar: 'جارٍ تحديث التحكم في محرك الذكاء...',
        de: 'KI-Laufzeitsteuerung wird aktualisiert...',
        ru: 'Обновление управления средой ИИ...',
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
        ar: 'تم تحميل محرك الذكاء.',
        de: 'KI-Laufzeit geladen.',
        ru: 'Среда ИИ загружена.',
      ),
    AiRuntimeControlAction.unload => localizedText(
        context,
        en: 'AI runtime unloaded.',
        ar: 'تم إخراج محرك الذكاء.',
        de: 'KI-Laufzeit entladen.',
        ru: 'Среда ИИ выгружена.',
      ),
    AiRuntimeControlAction.pauseQueue => localizedText(
        context,
        en: 'Background AI will pause after the current note.',
        ar: 'سيتوقف الذكاء الخلفي بعد الملاحظة الحالية.',
        de: 'Hintergrund-KI pausiert nach der aktuellen Notiz.',
        ru: 'Фоновый ИИ будет остановлен после текущей заметки.',
      ),
    AiRuntimeControlAction.resumeQueue => localizedText(
        context,
        en: 'Background AI queue resumed.',
        ar: 'تم استئناف قائمة الذكاء الخلفية.',
        de: 'Hintergrund-KI-Warteschlange fortgesetzt.',
        ru: 'Фоновая очередь ИИ возобновлена.',
      ),
    AiRuntimeControlAction.none => localizedText(
        context,
        en: 'AI runtime control updated.',
        ar: 'تم تحديث التحكم في محرك الذكاء.',
        de: 'KI-Laufzeitsteuerung aktualisiert.',
        ru: 'Управление средой ИИ обновлено.',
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
    required this.runtimeCapabilities,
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
  final AiRuntimeCapabilities runtimeCapabilities;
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
            ar: 'لا توجد معايرة بعد',
            de: 'Noch keine Kalibrierung',
            ru: 'Калибровка ещё не выполнялась',
          )
        : DateFormat('yyyy-MM-dd HH:mm').format(selection!.lastBenchAt!);
    final laneLabel = workStatus?.parallelSupported == true
        ? localizedText(
            context,
            en: 'Parallel lane',
            ar: 'مسار متوازٍ',
            de: 'Parallele Spur',
            ru: 'Параллельная линия',
          )
        : localizedText(
            context,
            en: 'Single lane',
            ar: 'مسار واحد',
            de: 'Einzelspur',
            ru: 'Одиночная линия',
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
            ar: 'جارٍ تجهيز الذكاء المحلي',
            de: 'Lokale KI wird vorbereitet',
            ru: 'Подготавливается локальный ИИ',
          )
        : localizedText(
            context,
            en: 'Local AI is ready',
            ar: 'الذكاء المحلي جاهز',
            de: 'Lokale KI ist bereit',
            ru: 'Локальный ИИ готов',
          );
    final runtimeSummary = isPreparingRuntime
        ? localizedText(
            context,
            en: 'QtO is still checking the local model and the safest backend for this device.',
            ar: 'ما يزال QtO يتحقق من النموذج المحلي ومن أكثر الواجهات أمانًا لهذا الجهاز.',
            de: 'QtO prüft noch das lokale Modell und das sicherste Backend für dieses Gerät.',
            ru: 'QtO всё ещё проверяет локальную модель и самый безопасный бэкенд для этого устройства.',
          )
        : effectiveBackend == noteBackend || noteBackend == null
            ? localizedText(
                context,
                en: 'Chat and notes are using the same local AI route.',
                ar: 'تستخدم الدردشة والملاحظات نفس مسار الذكاء المحلي.',
                de: 'Chat und Notizen verwenden denselben lokalen KI-Pfad.',
                ru: 'Чат и заметки используют один и тот же локальный путь ИИ.',
              )
            : localizedText(
                context,
                en: 'Chat stays on $effectiveBackendLabel while notes use ${noteBackend.label} for safer background work.',
                ar: 'تبقى الدردشة على $effectiveBackendLabel بينما تستخدم الملاحظات ${noteBackend.label} لعمل الخلفية بشكل أكثر أمانًا.',
                de: 'Der Chat bleibt auf $effectiveBackendLabel, während Notizen ${noteBackend.label} für sicherere Hintergrundarbeit verwenden.',
                ru: 'Чат остаётся на $effectiveBackendLabel, а заметки используют ${noteBackend.label} для более безопасной фоновой работы.',
              );

    return _SectionCard(
      title: localizedText(
        context,
        en: 'AI Runtime',
        ar: 'محرك الذكاء',
        de: 'KI-Laufzeit',
        ru: 'Среда ИИ',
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
                  ar: 'الواجهة المختارة: $selectedBackendLabel',
                  de: 'Gewähltes Backend: $selectedBackendLabel',
                  ru: 'Выбранный бэкенд: $selectedBackendLabel',
                ),
              ),
              _RuntimeChip(
                label: localizedText(
                  context,
                  en: 'Effective chat backend: $effectiveBackendLabel',
                  ar: 'واجهة الدردشة الفعلية: $effectiveBackendLabel',
                  de: 'Effektives Chat-Backend: $effectiveBackendLabel',
                  ru: 'Фактический бэкенд чата: $effectiveBackendLabel',
                ),
              ),
              _RuntimeChip(
                label: localizedText(
                  context,
                  en: 'Mode: ${_performanceModeLabel(context, performanceMode)}',
                  ar: 'الوضع: ${_performanceModeLabel(context, performanceMode)}',
                  de: 'Modus: ${_performanceModeLabel(context, performanceMode)}',
                  ru: 'Режим: ${_performanceModeLabel(context, performanceMode)}',
                ),
              ),
              _RuntimeChip(
                label: localizedText(
                  context,
                  en: 'Last check: $lastBenchText',
                  ar: 'آخر فحص: $lastBenchText',
                  de: 'Letzte Prüfung: $lastBenchText',
                  ru: 'Последняя проверка: $lastBenchText',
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
                ar: 'العمل النشط: $activeWorkLabel',
                de: 'Aktive Arbeit: $activeWorkLabel',
                ru: 'Активная работа: $activeWorkLabel',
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
                      ar: 'الفائز بالقياس: ${benchmarkWinnerBackend.label}',
                      de: 'Benchmark-Sieger: ${benchmarkWinnerBackend.label}',
                      ru: 'Победитель измерения: ${benchmarkWinnerBackend.label}',
                    )
                  : localizedText(
                      context,
                      en: 'Benchmark winner: ${benchmarkWinnerBackend.label} (current backend: $effectiveBackendLabel)',
                      ar: 'الفائز بالقياس: ${benchmarkWinnerBackend.label} (الواجهة الحالية: $effectiveBackendLabel)',
                      de: 'Benchmark-Sieger: ${benchmarkWinnerBackend.label} (aktuelles Backend: $effectiveBackendLabel)',
                      ru: 'Победитель измерения: ${benchmarkWinnerBackend.label} (текущий бэкенд: $effectiveBackendLabel)',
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
                      ar: 'تم التحقق من التوافق لبعض الواجهات. يمكن للوضع التلقائي استخدامها الآن، ويحفظ قياس السرعة نتائج التوقيت.',
                      de: 'Die Kompatibilität ist für einige Backends bestätigt. Der Automatikmodus kann sie jetzt verwenden, und der Geschwindigkeitsbenchmark speichert Zeitwerte.',
                      ru: 'Для некоторых бэкендов совместимость подтверждена. Авто-режим уже может их использовать, а скоростной бенчмарк сохраняет результаты времени.',
                    )
                  : localizedText(
                      context,
                      en: 'Benchmark data is available, but no backend finished successfully yet. Check the backend rows below for the exact reason on each backend.',
                      ar: 'بيانات القياس متاحة، لكن لم يكتمل أي بُعد واجهة بنجاح بعد. راجع صفوف الواجهات أدناه لمعرفة السبب الدقيق لكل واجهة.',
                      de: 'Benchmark-Daten sind verfügbar, aber noch kein Backend wurde erfolgreich abgeschlossen. Prüfe die Backend-Zeilen unten für den genauen Grund je Backend.',
                      ru: 'Данные измерений доступны, но ни один бэкенд ещё не завершился успешно. Проверьте строки бэкендов ниже, чтобы увидеть точную причину для каждого.',
                    ),
              style: theme.textTheme.bodySmall,
            ),
          ] else if (selection?.lastBenchAt != null) ...[
            const SizedBox(height: 8),
            Text(
              localizedText(
                context,
                en: 'A backend-check timestamp exists, but no backend rows are visible for the current runtime profile yet. Run the backend check again to refresh the details here.',
                ar: 'يوجد طابع زمني لفحص الواجهة، لكن لا توجد صفوف واجهات ظاهرة بعد لملف التشغيل الحالي. شغّل فحص الواجهة مرة أخرى لتحديث التفاصيل هنا.',
                de: 'Es gibt einen Zeitstempel für die Backend-Prüfung, aber noch keine sichtbaren Backend-Zeilen für das aktuelle Laufzeitprofil. Führe die Backend-Prüfung erneut aus, um die Details hier zu aktualisieren.',
                ru: 'Есть отметка времени проверки бэкенда, но строки бэкендов для текущего профиля выполнения ещё не видны. Запустите проверку бэкенда снова, чтобы обновить детали здесь.',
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
                  ar: 'تفاصيل المحرك',
                  de: 'Laufzeitdetails',
                  ru: 'Детали среды',
                ),
              ),
              children: [
                if (chatBackend != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    localizedText(
                      context,
                      en: 'Selected backend: $selectedBackendLabel',
                      ar: 'الواجهة المختارة: $selectedBackendLabel',
                      de: 'Gewähltes Backend: $selectedBackendLabel',
                      ru: 'Выбранный бэкенд: $selectedBackendLabel',
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    localizedText(
                      context,
                      en: 'Effective chat backend: ${chatBackend.label}',
                      ar: 'واجهة الدردشة الفعلية: ${chatBackend.label}',
                      de: 'Effektives Chat-Backend: ${chatBackend.label}',
                      ru: 'Фактический бэкенд чата: ${chatBackend.label}',
                    ),
                  ),
                ],
                if (noteBackend != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    localizedText(
                      context,
                      en: 'Effective note backend: ${noteBackend.label}',
                      ar: 'واجهة الملاحظات الفعلية: ${noteBackend.label}',
                      de: 'Effektives Notiz-Backend: ${noteBackend.label}',
                      ru: 'Фактический бэкенд заметок: ${noteBackend.label}',
                    ),
                  ),
                ],
                const SizedBox(height: 4),
                Text(
                  localizedText(
                    context,
                    en: 'Execution: $laneLabel',
                    ar: 'التنفيذ: $laneLabel',
                    de: 'Ausführung: $laneLabel',
                    ru: 'Выполнение: $laneLabel',
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                    'App build: $mindFlowAppVersion ($mindFlowBuildStamp)'),
                const SizedBox(height: 4),
                Text('App runtime contract: $currentRuntimeVersion'),
                const SizedBox(height: 4),
                const Text('Prompt contract: $aiPromptVersion'),
                const SizedBox(height: 4),
                Text(
                  'Chat image understanding: ${runtimeCapabilities.supportsImageChat ? 'Vision enabled' : 'OCR only until vision probe passes'}',
                ),
                const SizedBox(height: 4),
                Text(
                  'Note image understanding: ${runtimeCapabilities.supportsImageNoteRefine ? 'Vision enabled' : 'OCR only until note image check passes'}',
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
          ar: 'دردشة',
          de: 'Chat',
          ru: 'Чат',
        );
      case AiWorkType.noteRefine:
        return localizedText(
          context,
          en: 'Note refine',
          ar: 'تنقيح ملاحظة',
          de: 'Notiz verfeinern',
          ru: 'Уточнение заметки',
        );
      case AiWorkType.noteRetry:
        return localizedText(
          context,
          en: 'Note retry',
          ar: 'إعادة محاولة الملاحظة',
          de: 'Notiz erneut versuchen',
          ru: 'Повтор заметки',
        );
      case AiWorkType.benchmark:
        return localizedText(
          context,
          en: 'Benchmark',
          ar: 'قياس',
          de: 'Benchmark',
          ru: 'Измерение',
        );
      case AiWorkType.warmup:
        return localizedText(
          context,
          en: 'Warmup',
          ar: 'تهيئة',
          de: 'Aufwärmen',
          ru: 'Прогрев',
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
          ar: modelReady ? 'نشط' : 'محدد',
          de: modelReady ? 'Aktiv' : 'Ausgewählt',
          ru: modelReady ? 'Активна' : 'Выбрана',
        ),
      if (unsupportedReason != null)
        localizedText(
          context,
          en: 'Unsupported in current engine',
          ar: 'غير مدعوم في المحرك الحالي',
          de: 'In der aktuellen Engine nicht unterstützt',
          ru: 'Не поддерживается текущим движком',
        ),
      if (model.installSource == AiModelInstallSource.bundledAsset)
        localizedText(
          context,
          en: 'Bundled local package',
          ar: 'حزمة محلية مدمجة',
          de: 'Gebündeltes lokales Paket',
          ru: 'Встроенный локальный пакет',
        ),
      if (model.installSource == AiModelInstallSource.manualLocalFile)
        localizedText(
          context,
          en: isGemma3Experimental
              ? 'Experimental manual file'
              : 'Managed local model',
          ar: isGemma3Experimental ? 'ملف يدوي تجريبي' : 'نموذج محلي مُدار',
          de: 'Verwaltetes lokales Modell',
          ru: 'Управляемая локальная модель',
        ),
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
                    model.installSource == AiModelInstallSource.manualLocalFile
                        ? localizedText(
                            context,
                            en: 'Verify',
                            ar: 'تحقق',
                            de: 'Prüfen',
                            ru: 'Проверить',
                          )
                        : model.installSource ==
                                AiModelInstallSource.appManagedDownload
                            ? localizedText(
                                context,
                                en: 'Download',
                                ar: 'تنزيل',
                                de: 'Herunterladen',
                                ru: 'Скачать',
                              )
                            : localizedText(
                                context,
                                en: 'Install',
                                ar: 'تثبيت',
                                de: 'Installieren',
                                ru: 'Установить',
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
                      ar: modelReady ? 'قيد الاستخدام' : 'محدد',
                      de: modelReady ? 'In Verwendung' : 'Ausgewählt',
                      ru: modelReady ? 'Используется' : 'Выбрана',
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
                      ar: 'استخدام',
                      de: 'Verwenden',
                      ru: 'Использовать',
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
                      ar: 'استخدام',
                      de: 'Verwenden',
                      ru: 'Использовать',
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
                    _modelSupportDescription(
                      context,
                      model: model,
                      isReady: model.installSource ==
                              AiModelInstallSource.manualLocalFile
                          ? manualLocalReady
                          : AiModelInstallState.isReady(model.installState),
                      hasConfiguredAppManagedSource:
                          hasConfiguredAppManagedSource,
                      isGemma3Experimental: isGemma3Experimental,
                    ),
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
                  en: 'Download complete • Checking the model and moving it into private app storage. Large models can take several minutes. Keep QtO open and do not restart it.',
                  ar: 'اكتمل التنزيل • يتم التحقق من النموذج ونقله إلى مساحة التخزين الخاصة بالتطبيق. قد تستغرق النماذج الكبيرة عدة دقائق. أبقِ QtO مفتوحًا ولا تعد تشغيله.',
                  de: 'Download abgeschlossen • Das Modell wird geprüft und in den privaten App-Speicher verschoben. Bei großen Modellen kann das mehrere Minuten dauern. Lass QtO geöffnet und starte es nicht neu.',
                  ru: 'Загрузка завершена • Модель проверяется и перемещается в закрытое хранилище приложения. Для больших моделей это может занять несколько минут. Не закрывайте и не перезапускайте QtO.',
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
                        ar: 'وصل آخر تنزيل إلى ${(downloadFraction * 100).floor()}% • ${_formatBytes(downloadBytes)} من ${_formatBytes(downloadTotalBytes)}',
                        de: 'Der letzte Download erreichte ${(downloadFraction * 100).floor()} % • ${_formatBytes(downloadBytes)} von ${_formatBytes(downloadTotalBytes)}',
                        ru: 'Последняя загрузка дошла до ${(downloadFraction * 100).floor()}% • ${_formatBytes(downloadBytes)} из ${_formatBytes(downloadTotalBytes)}',
                      ),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          ),
        if (model.installSource == AiModelInstallSource.appManagedDownload &&
            installBusy)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                _managedDownloadHint(
                  context,
                  statusDetail: model.downloadStatusDetail,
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
                          ? null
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
        title: localizedText(
          context,
          en: '$modelDisplayName is not available here',
          ar: '$modelDisplayName غير متاح هنا',
          de: '$modelDisplayName ist hier nicht verfügbar',
          ru: '$modelDisplayName недоступна здесь',
        ),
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
                  child: Text(
                    localizedText(
                      context,
                      en: 'Close',
                      ar: 'إغلاق',
                      de: 'Schließen',
                      ru: 'Закрыть',
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

String _managedModelRemovalWarning(
  BuildContext context, {
  required bool isActive,
  required bool isFinishingSetup,
}) {
  if (isFinishingSetup) {
    return localizedText(
      context,
      en: 'Setup is still checking and moving the completed download. Removing it now cancels setup and deletes the downloaded model, so you will need to download the full model again.',
      ar: 'لا يزال الإعداد يتحقق من التنزيل المكتمل وينقله. ستؤدي الإزالة الآن إلى إلغاء الإعداد وحذف النموذج، وستحتاج إلى تنزيل النموذج كاملاً مرة أخرى.',
      de: 'Die Einrichtung prüft und verschiebt den abgeschlossenen Download noch. Wenn du das Modell jetzt entfernst, wird die Einrichtung abgebrochen und der Download gelöscht. Du musst das vollständige Modell dann erneut herunterladen.',
      ru: 'Установка ещё проверяет и перемещает завершённую загрузку. Удаление сейчас отменит установку и удалит модель, поэтому полную модель придётся скачать заново.',
    );
  }
  return localizedText(
    context,
    en: isActive
        ? 'This removes the active downloaded model from app storage. QtO will switch to the best remaining ready model, or local AI will have no active model if none remain.'
        : 'This removes the downloaded model from app storage. You can download it again later.',
    ar: isActive
        ? 'سيؤدي هذا إلى إزالة النموذج النشط الذي تم تنزيله من مساحة تخزين التطبيق. سيحوّل QtO إلى أفضل نموذج جاهز متبقٍ، أو سيترك الذكاء المحلي من دون نموذج نشط إذا لم يبق أي نموذج جاهز.'
        : 'سيؤدي هذا إلى إزالة النموذج الذي تم تنزيله من مساحة تخزين التطبيق. يمكنك تنزيله مرة أخرى لاحقًا.',
    de: isActive
        ? 'Dadurch wird das aktive heruntergeladene Modell aus dem App-Speicher entfernt. QtO wechselt dann zum besten verbleibenden bereiten Modell oder lässt die lokale KI ohne aktives Modell, wenn keines mehr bereit ist.'
        : 'Dadurch wird das heruntergeladene Modell aus dem App-Speicher entfernt. Du kannst es später erneut herunterladen.',
    ru: isActive
        ? 'Это удалит активную загруженную модель из хранилища приложения. Затем QtO переключится на лучшую оставшуюся готовую модель или оставит локальный ИИ без активной модели, если готовых моделей не останется.'
        : 'Это удалит загруженную модель из хранилища приложения. Позже её можно скачать снова.',
  );
}

Future<bool> showManagedModelRemovalConfirmationDialog(
    BuildContext context, String modelDisplayName,
    {required bool isActive, bool isFinishingSetup = false}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) {
      return AppDialogShell(
        title: localizedText(
          context,
          en: 'Remove $modelDisplayName?',
          ar: 'هل تريد إزالة $modelDisplayName؟',
          de: '$modelDisplayName entfernen?',
          ru: 'Удалить $modelDisplayName?',
        ),
        icon: Icons.delete_outline,
        maxWidth: 460,
        maxHeight: 340,
        bodyPadding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
        child: SizedBox(
          height: 280,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: SingleChildScrollView(
                  child: Text(
                    _managedModelRemovalWarning(
                      context,
                      isActive: isActive,
                      isFinishingSetup: isFinishingSetup,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(false),
                    child: Text(
                      localizedText(
                        context,
                        en: 'Cancel',
                        ar: 'إلغاء',
                        de: 'Abbrechen',
                        ru: 'Отмена',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.tonal(
                    onPressed: () => Navigator.of(context).pop(true),
                    child: Text(
                      localizedText(
                        context,
                        en: 'Remove model',
                        ar: 'إزالة النموذج',
                        de: 'Modell entfernen',
                        ru: 'Удалить модель',
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    },
  );
  return result ?? false;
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
        ar: 'جاهز',
        de: 'Bereit',
        ru: 'Готово',
      );
    case AiModelInstallState.downloading:
      return localizedText(
        context,
        en: 'Downloading',
        ar: 'جارٍ التنزيل',
        de: 'Wird heruntergeladen',
        ru: 'Загрузка',
      );
    case AiModelInstallState.downloaded:
      return localizedText(
        context,
        en: 'Downloaded',
        ar: 'تم التنزيل',
        de: 'Heruntergeladen',
        ru: 'Загружено',
      );
    case AiModelInstallState.verifying:
      return installSource == AiModelInstallSource.manualLocalFile
          ? localizedText(
              context,
              en: 'Verifying',
              ar: 'جارٍ التحقق',
              de: 'Wird geprüft',
              ru: 'Проверка',
            )
          : localizedText(
              context,
              en: 'Finishing',
              ar: 'جارٍ الإنهاء',
              de: 'Wird abgeschlossen',
              ru: 'Завершение',
            );
    case AiModelInstallState.failed:
      return installSource == AiModelInstallSource.manualLocalFile
          ? localizedText(
              context,
              en: 'Local file missing',
              ar: 'الملف المحلي مفقود',
              de: 'Lokale Datei fehlt',
              ru: 'Локальный файл отсутствует',
            )
          : localizedText(
              context,
              en: installSource == AiModelInstallSource.appManagedDownload
                  ? (!aiManagedModelHasConfiguredDownloadSource(model!)
                      ? 'Source unavailable'
                      : 'Download failed')
                  : 'Install failed',
              ar: installSource == AiModelInstallSource.appManagedDownload
                  ? (!aiManagedModelHasConfiguredDownloadSource(model!)
                      ? 'المصدر غير متاح'
                      : 'فشل التنزيل')
                  : 'فشل التثبيت',
              de: installSource == AiModelInstallSource.appManagedDownload
                  ? (!aiManagedModelHasConfiguredDownloadSource(model!)
                      ? 'Quelle nicht verfügbar'
                      : 'Download fehlgeschlagen')
                  : 'Installation fehlgeschlagen',
              ru: installSource == AiModelInstallSource.appManagedDownload
                  ? (!aiManagedModelHasConfiguredDownloadSource(model!)
                      ? 'Источник недоступен'
                      : 'Загрузка не удалась')
                  : 'Установка не удалась',
            );
    case AiModelInstallState.updateAvailable:
      return localizedText(
        context,
        en: 'Update available',
        ar: 'يتوفر تحديث',
        de: 'Update verfügbar',
        ru: 'Доступно обновление',
      );
    case AiModelInstallState.notDownloaded:
    default:
      return installSource == AiModelInstallSource.manualLocalFile
          ? localizedText(
              context,
              en: 'Waiting for local file',
              ar: 'بانتظار الملف المحلي',
              de: 'Warte auf lokale Datei',
              ru: 'Ожидание локального файла',
            )
          : localizedText(
              context,
              en: installSource == AiModelInstallSource.appManagedDownload
                  ? (!aiManagedModelHasConfiguredDownloadSource(model!)
                      ? 'Source unavailable'
                      : 'Ready to download')
                  : 'Not installed',
              ar: installSource == AiModelInstallSource.appManagedDownload
                  ? (!aiManagedModelHasConfiguredDownloadSource(model!)
                      ? 'المصدر غير متاح'
                      : 'جاهز للتنزيل')
                  : 'غير مثبت',
              de: installSource == AiModelInstallSource.appManagedDownload
                  ? (!aiManagedModelHasConfiguredDownloadSource(model!)
                      ? 'Quelle nicht verfügbar'
                      : 'Bereit zum Download')
                  : 'Nicht installiert',
              ru: installSource == AiModelInstallSource.appManagedDownload
                  ? (!aiManagedModelHasConfiguredDownloadSource(model!)
                      ? 'Источник недоступен'
                      : 'Готово к загрузке')
                  : 'Не установлено',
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
        en: 'Queued for Wi‑Fi',
        ar: 'في الانتظار لشبكة Wi‑Fi',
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
  return localizedText(
    context,
    en: '$stateLabel • $percent% • ${_formatBytes(downloadedBytes)} of ${_formatBytes(totalBytes)}',
    ar: '$stateLabel • $percent% • ${_formatBytes(downloadedBytes)} من ${_formatBytes(totalBytes)}',
    de: '$stateLabel • $percent% • ${_formatBytes(downloadedBytes)} von ${_formatBytes(totalBytes)}',
    ru: '$stateLabel • $percent% • ${_formatBytes(downloadedBytes)} из ${_formatBytes(totalBytes)}',
  );
}

String _managedDownloadHint(
  BuildContext context, {
  String? statusDetail,
}) {
  return switch (statusDetail) {
    'waiting_for_network' => localizedText(
        context,
        en: 'QtO is waiting for network access before the download can continue.',
        ar: 'ينتظر QtO وصول الشبكة قبل أن يتمكن من متابعة التنزيل.',
        de: 'QtO wartet auf Netzwerkzugriff, bevor der Download fortgesetzt werden kann.',
        ru: 'QtO ждёт доступа к сети, прежде чем сможет продолжить загрузку.',
      ),
    'queued_for_wifi' => localizedText(
        context,
        en: 'Android is holding this download for Wi-Fi right now.',
        ar: 'يؤجل Android هذا التنزيل حالياً حتى يتوفر اتصال Wi‑Fi.',
        de: 'Android hält diesen Download derzeit für WLAN zurück.',
        ru: 'Android сейчас удерживает эту загрузку до подключения к Wi‑Fi.',
      ),
    'waiting_to_retry' => localizedText(
        context,
        en: 'Android is preparing another download attempt.',
        ar: 'يحضّر Android محاولة تنزيل أخرى.',
        de: 'Android bereitet einen weiteren Download-Versuch vor.',
        ru: 'Android подготавливает ещё одну попытку загрузки.',
      ),
    'paused_by_system' => localizedText(
        context,
        en: 'Android paused this download in the background. Keeping QtO open is usually fastest for large models.',
        ar: 'أوقف Android هذا التنزيل في الخلفية. إبقاء QtO مفتوحاً يكون عادةً الأسرع مع النماذج الكبيرة.',
        de: 'Android hat diesen Download im Hintergrund pausiert. Für große Modelle ist es meist am schnellsten, QtO geöffnet zu lassen.',
        ru: 'Android приостановил эту загрузку в фоне. Для больших моделей обычно быстрее держать QtO открытым.',
      ),
    'verifying_download' => localizedText(
        context,
        en: 'QtO is checking the downloaded model. Large models can take several minutes.',
        ar: 'يتحقق QtO من النموذج الذي تم تنزيله. قد تستغرق النماذج الكبيرة عدة دقائق.',
        de: 'QtO prüft das heruntergeladene Modell. Große Modelle können mehrere Minuten benötigen.',
        ru: 'QtO проверяет загруженную модель. Для больших моделей это может занять несколько минут.',
      ),
    'copying_model' => localizedText(
        context,
        en: 'QtO is copying the completed download into private app storage.',
        ar: 'ينسخ QtO التنزيل المكتمل إلى مساحة التخزين الخاصة بالتطبيق.',
        de: 'QtO kopiert den abgeschlossenen Download in den privaten App-Speicher.',
        ru: 'QtO копирует завершённую загрузку в закрытое хранилище приложения.',
      ),
    'verifying_copy' => localizedText(
        context,
        en: 'QtO is checking the installed copy before making the model ready.',
        ar: 'يتحقق QtO من النسخة المثبتة قبل تجهيز النموذج للاستخدام.',
        de: 'QtO prüft die installierte Kopie, bevor das Modell bereitgestellt wird.',
        ru: 'QtO проверяет установленную копию перед подготовкой модели к использованию.',
      ),
    'finishing_setup' => localizedText(
        context,
        en: 'QtO is verifying and moving the model into app storage now.',
        ar: 'يقوم QtO الآن بالتحقق من النموذج ونقله إلى مساحة تخزين التطبيق.',
        de: 'QtO prüft das Modell jetzt und verschiebt es in den App-Speicher.',
        ru: 'QtO сейчас проверяет модель и переносит её в хранилище приложения.',
      ),
    _ => localizedText(
        context,
        en: 'Background downloads can be much slower on this phone. Keeping QtO open is usually fastest for large models.',
        ar: 'قد تكون التنزيلات في الخلفية أبطأ بكثير على هذا الهاتف. إبقاء QtO مفتوحاً يكون عادةً الأسرع مع النماذج الكبيرة.',
        de: 'Hintergrund-Downloads können auf diesem Telefon deutlich langsamer sein. Für große Modelle ist es meist am schnellsten, QtO geöffnet zu lassen.',
        ru: 'Фоновые загрузки на этом телефоне могут идти заметно медленнее. Для больших моделей обычно быстрее держать QtO открытым.',
      ),
  };
}

String _modelSupportDescription(
  BuildContext context, {
  required AiManagedModel model,
  required bool isReady,
  required bool hasConfiguredAppManagedSource,
  required bool isGemma3Experimental,
}) {
  if (model.installSource == AiModelInstallSource.appManagedDownload &&
      model.installState == AiModelInstallState.verifying) {
    return localizedText(
      context,
      en: 'The model download is complete. QtO is checking and installing it.',
      ar: 'اكتمل تنزيل النموذج. يتحقق QtO منه ويثبته الآن.',
      de: 'Der Modell-Download ist abgeschlossen. QtO prüft und installiert das Modell.',
      ru: 'Загрузка модели завершена. QtO проверяет и устанавливает её.',
    );
  }
  if (isReady) {
    return localizedText(
      context,
      en: isGemma3Experimental
          ? 'The experimental LiteRT-LM file is ready in app storage. You can switch to it now.'
          : 'Gemma is ready in app storage. You can switch to it now.',
      ar: isGemma3Experimental
          ? 'ملف LiteRT-LM التجريبي جاهز داخل مساحة تخزين التطبيق. يمكنك التبديل إليه الآن.'
          : 'Gemma جاهز داخل مساحة تخزين التطبيق. يمكنك التبديل إليه الآن.',
      de: isGemma3Experimental
          ? 'Die experimentelle LiteRT-LM-Datei ist im App-Speicher bereit. Du kannst jetzt zu ihr wechseln.'
          : 'Gemma ist im App-Speicher bereit. Du kannst jetzt zu ihr wechseln.',
      ru: isGemma3Experimental
          ? 'Экспериментальный файл LiteRT-LM готов в хранилище приложения. Можно переключиться на него сейчас.'
          : 'Gemma готова в хранилище приложения. Можно переключиться на неё сейчас.',
    );
  }
  if (model.installSource == AiModelInstallSource.appManagedDownload) {
    if (!hasConfiguredAppManagedSource) {
      return localizedText(
        context,
        en: 'A hosted download source is not configured for this build yet. Add a Gemma 1B download URL before enabling Base AI downloads.',
        ar: 'لم يتم إعداد مصدر تنزيل مستضاف لهذا الإصدار بعد. أضف رابط تنزيل Gemma 1B قبل تفعيل تنزيلات Base AI.',
        de: 'Für diesen Build ist noch keine gehostete Download-Quelle konfiguriert. Füge eine Gemma-1B-Download-URL hinzu, bevor Base-AI-Downloads aktiviert werden.',
        ru: 'Для этой сборки пока не настроен внешний источник загрузки. Добавьте URL загрузки Gemma 1B перед включением загрузок Base AI.',
      );
    }
    return localizedText(
      context,
      en: 'Gemma is not downloaded yet. Tap Download to place it in app storage.',
      ar: 'لم يتم تنزيل Gemma بعد. اضغط على تنزيل لوضعه في مساحة تخزين التطبيق.',
      de: 'Gemma wurde noch nicht heruntergeladen. Tippe auf Herunterladen, um es im App-Speicher abzulegen.',
      ru: 'Gemma ещё не загружена. Нажмите «Скачать», чтобы поместить её в хранилище приложения.',
    );
  }
  return localizedText(
    context,
    en: isGemma3Experimental
        ? 'Manual file required. Copy ${model.modelFileName} into app storage, then tap Verify.'
        : 'Gemma is not bundled in this build. Copy it into app storage, then tap Verify.',
    ar: isGemma3Experimental
        ? 'الملف اليدوي مطلوب. انسخ ${model.modelFileName} إلى مساحة تخزين التطبيق ثم اضغط على تحقق.'
        : 'Gemma غير مضمّن في هذا الإصدار. انسخه إلى مساحة تخزين التطبيق ثم اضغط على تحقق.',
    de: isGemma3Experimental
        ? 'Eine manuelle Datei ist erforderlich. Kopiere ${model.modelFileName} in den App-Speicher und tippe dann auf Prüfen.'
        : 'Gemma ist in diesem Build nicht enthalten. Kopiere es in den App-Speicher und tippe dann auf Prüfen.',
    ru: isGemma3Experimental
        ? 'Требуется файл вручную. Скопируйте ${model.modelFileName} в хранилище приложения, затем нажмите «Проверить».'
        : 'Gemma не включена в эту сборку. Скопируйте её в хранилище приложения, затем нажмите «Проверить».',
  );
}

String _performanceModeLabel(BuildContext context, AiPerformanceMode mode) {
  switch (mode) {
    case AiPerformanceMode.balanced:
      return localizedText(
        context,
        en: 'Balanced',
        ar: 'متوازن',
        de: 'Ausgewogen',
        ru: 'Сбалансированный',
      );
    case AiPerformanceMode.fastestResponse:
      return localizedText(
        context,
        en: 'Fastest response',
        ar: 'أسرع استجابة',
        de: 'Schnellste Antwort',
        ru: 'Самый быстрый отклик',
      );
    case AiPerformanceMode.batterySaver:
      return localizedText(
        context,
        en: 'Battery saver',
        ar: 'توفير البطارية',
        de: 'Batteriesparen',
        ru: 'Экономия батареи',
      );
    case AiPerformanceMode.stable:
      return localizedText(
        context,
        en: 'Stable',
        ar: 'مستقر',
        de: 'Stabil',
        ru: 'Стабильный',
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
        ar: 'طبيعي',
        de: 'Normal',
        ru: 'Нормально',
      ),
    DeviceThermalLevel.warm => localizedText(
        context,
        en: 'Warm',
        ar: 'دافئ',
        de: 'Warm',
        ru: 'Тёплый',
      ),
    DeviceThermalLevel.hot => localizedText(
        context,
        en: 'Hot',
        ar: 'حار',
        de: 'Heiß',
        ru: 'Горячий',
      ),
    DeviceThermalLevel.critical => localizedText(
        context,
        en: 'Critical',
        ar: 'حرج',
        de: 'Kritisch',
        ru: 'Критично',
      ),
    DeviceThermalLevel.shutdown => localizedText(
        context,
        en: 'Shutdown',
        ar: 'إيقاف',
        de: 'Abschaltung',
        ru: 'Отключение',
      ),
    DeviceThermalLevel.unknown => localizedText(
        context,
        en: 'Unknown',
        ar: 'غير معروف',
        de: 'Unbekannt',
        ru: 'Неизвестно',
      ),
  };
  final statusName = snapshot.thermalStatusName == 'unknown'
      ? ''
      : ' (${snapshot.thermalStatusName})';
  if (coolingStatus?.kind == AiCoolingStatusKind.warm) {
    return localizedText(
      context,
      en: 'Current guard level: $level$statusName. QtO is in safer AI mode.',
      ar: 'مستوى الحماية الحالي: $level$statusName. QtO في وضع ذكاء أكثر أمانًا.',
      de: 'Aktuelle Schutzstufe: $level$statusName. QtO ist im sichereren KI-Modus.',
      ru: 'Текущий уровень защиты: $level$statusName. QtO работает в более безопасном режиме ИИ.',
    );
  }
  if (coolingStatus?.kind == AiCoolingStatusKind.hot) {
    return localizedText(
      context,
      en: 'Current guard level: $level$statusName. QtO is cooling down.',
      ar: 'مستوى الحماية الحالي: $level$statusName. QtO يدخل في فترة تبريد.',
      de: 'Aktuelle Schutzstufe: $level$statusName. QtO kühlt ab.',
      ru: 'Текущий уровень защиты: $level$statusName. QtO охлаждается.',
    );
  }
  if (coolingStatus?.kind == AiCoolingStatusKind.critical) {
    return localizedText(
      context,
      en: 'Current guard level: $level$statusName. AI is paused for safety.',
      ar: 'مستوى الحماية الحالي: $level$statusName. تم إيقاف الذكاء مؤقتًا للسلامة.',
      de: 'Aktuelle Schutzstufe: $level$statusName. Die KI ist aus Sicherheitsgründen pausiert.',
      ru: 'Текущий уровень защиты: $level$statusName. ИИ приостановлен для безопасности.',
    );
  }
  return localizedText(
    context,
    en: 'Current guard level: $level$statusName',
    ar: 'مستوى الحماية الحالي: $level$statusName',
    de: 'Aktuelle Schutzstufe: $level$statusName',
    ru: 'Текущий уровень защиты: $level$statusName',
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
