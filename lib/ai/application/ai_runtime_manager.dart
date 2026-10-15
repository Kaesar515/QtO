import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mind_flow/ai/ai_model_download_manager.dart';
import 'package:mind_flow/ai/ai_orchestrator.dart';
import 'package:mind_flow/ai/ffi_bridge.dart';
import 'package:mind_flow/ai/ai_process_result.dart';
import 'package:mind_flow/ai/application/ai_model_runtime_policy.dart';
import 'package:mind_flow/ai/application/ai_startup_maintenance_policy.dart';
import 'package:mind_flow/ai/application/ai_work_scheduler.dart';
import 'package:mind_flow/ai/application/ai_prompt_versions.dart';
import 'package:mind_flow/ai/application/ai_runtime_control.dart';
import 'package:mind_flow/ai/application/ai_thermal_guard.dart';
import 'package:mind_flow/ai/application/ai_thermal_policy.dart';
import 'package:mind_flow/ai/domain/ai_disabled_exception.dart';
import 'package:mind_flow/ai/domain/ai_multimodal_request.dart';
import 'package:mind_flow/ai/domain/ai_runtime_capabilities.dart';
import 'package:mind_flow/ai/domain/entities/ai_backend_type.dart';
import 'package:mind_flow/ai/domain/entities/ai_calibration_state.dart';
import 'package:mind_flow/ai/domain/entities/ai_calibration_trigger.dart';
import 'package:mind_flow/ai/domain/entities/ai_command_intent.dart';
import 'package:mind_flow/ai/domain/entities/ai_litert_executor_preference.dart';
import 'package:mind_flow/ai/domain/entities/ai_performance_mode.dart';
import 'package:mind_flow/ai/domain/entities/ai_runtime_benchmark_case.dart';
import 'package:mind_flow/ai/managed_model_artifact_verifier.dart';
import 'package:mind_flow/ai/managed_model_file_ops.dart';
import 'package:mind_flow/ai/model_catalog.dart';
import 'package:mind_flow/ai/model_install_state.dart';
import 'package:mind_flow/ai/model_install_source.dart';
import 'package:mind_flow/ai/model_library_catalog.dart';
import 'package:mind_flow/app_build_info.dart';
import 'package:mind_flow/database/ai_runtime_repository.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/diagnostics/app_diagnostics.dart';
import 'package:mind_flow/platform/android_managed_model_download_bridge.dart';
import 'package:mind_flow/platform/thermal_guard_service.dart';
import 'package:mind_flow/ui/state/ai_mode_preferences.dart';
import 'package:mind_flow/ui/state/ai_thermal_guard_preferences.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

const aiRuntimeCalibrationVersion = 'phase8-gemma-v4';
const _unusableBackendScore = 1000000000.0;
const _parallelAlwaysOnModelSizeThresholdBytes = 700 * 1024 * 1024;
const _parallelStrongDeviceModelSizeThresholdBytes = 1600 * 1024 * 1024;
const _parallelStrongDeviceFirstTokenThresholdMs = 900;
const _parallelStrongDeviceDecodeMsPerTokenThreshold = 55.0;
const _parallelStrongDeviceMemoryThresholdMb = 3200.0;
const _largeModelBenchmarkThresholdBytes = 2 * 1024 * 1024 * 1024;
const _veryLargeModelBenchmarkThresholdBytes = 3 * 1024 * 1024 * 1024;
const _noteRuntimeDegradedThreshold = 2;
const _managedDownloadAutomaticRetryLimit = 3;
const _gemma4LiteRtModelId = 'gemma-4-e2b-it-litert-lm';
const _gemma4ModelId = 'gemma-4-e2b-it-q4_k_m';
const _gemma3LiteRtModelId = 'gemma-3-1b-it-litert-lm';
const _quickBenchmarkShortenedPrefix = '[quick-shortened]';
const _gemma4VulkanUnknownFamilyBlockedReason =
    'Gemma 4 GPU mode stays on CPU for unrecognized Android GPU families until that GPU family is validated for the unified device benchmark path.';
const _gemma4VulkanAutoDisabledReason =
    'Gemma 4 Vulkan was turned off on this device after the previous risky GPU session did not finish cleanly.';
const _gemma4QnnAutoDisabledReason =
    'Gemma 4 QNN / Hexagon was turned off on this device after the previous risky NPU session did not finish cleanly.';
const _experimentalGemmaVulkanAutoDisabledReason =
    'Experimental Gemma GPU was turned off after the previous risky Vulkan session did not finish cleanly on this device.';
const _cpuFallbackNoAcceleratorReason =
    'CPU fallback stays active because no accelerator is ready yet.';
const _proxyTimingFailurePrefix = '[proxy-timing]';
const _runtimeQuickBenchmarkOperation = 'runtime.quick_benchmark';
const _runtimeDeepBenchmarkOperation = 'runtime.deep_benchmark';
const _runtimeCompatibilityCheckOperation = 'runtime.compatibility_recheck';
const _runtimeLoadOperation = 'runtime.load_ai';
const _runtimeUnloadOperation = 'runtime.unload_ai';
const _runtimeNoteOperation = 'runtime.process_note';
const _runtimeChatOperation = 'runtime.process_chat';
const _runtimeChatStreamOperation = 'runtime.process_chat_stream';
const _runtimeVisionProbeOperation = 'runtime.vision_probe';
const _runtimeNoteVisionProbeOperation = 'runtime.note_vision_probe';
const _defaultStartupMaintenanceInitialDelay = Duration(seconds: 12);
const _defaultStartupMaintenancePollDelay = Duration(seconds: 3);
const _defaultStartupMaintenanceInteractionQuietPeriod = Duration(seconds: 10);
const _defaultStartupMaintenanceCalibrationQuietPeriod = Duration(seconds: 30);
const _managedDownloadPollInterval = Duration(seconds: 1);
const _isFlutterTestEnvironment = bool.fromEnvironment('FLUTTER_TEST');
final _isLikelyFlutterTestProcess = _isFlutterTestEnvironment ||
    Platform.environment.containsKey('FLUTTER_TEST');
const _visionProbeAssetPath = 'assets/logo/qto_logo_icon_on_black_compact.png';
const _visionProbeFileName = 'vision_probe.png';
const _visionProbePrompt =
    'Answer with exactly one word: brain, house, tree, or car. What is the main icon category in this image?';
const _visionProbeExpectedAnswer = 'brain';
const _noteVisionProbeTitle = 'Vision Probe Note';

class AiThermalBlockedException implements Exception {
  const AiThermalBlockedException({
    required this.message,
    this.blockedUntil,
    this.level,
    this.pauseReason = 'thermal_cooldown',
  });

  final String message;
  final DateTime? blockedUntil;
  final DeviceThermalLevel? level;
  final String pauseReason;

  @override
  String toString() {
    final until =
        blockedUntil == null ? '' : ' until ${blockedUntil!.toIso8601String()}';
    return 'AiThermalBlockedException: $message$until';
  }
}

class AiRuntimeVisionProbeResult {
  const AiRuntimeVisionProbeResult({
    required this.passed,
    required this.runtimeProfile,
    required this.selectedBackend,
    this.selectedRuntimeExecutor,
    this.failureClass,
    this.failureReason,
    this.responsePreview,
  });

  final bool passed;
  final String runtimeProfile;
  final AiBackendType selectedBackend;
  final String? selectedRuntimeExecutor;
  final String? failureClass;
  final String? failureReason;
  final String? responsePreview;
}

enum AiAndroidGpuFamily { unknown, adreno, xclipse, mali, powervr, other }

enum AiRuntimeBenchmarkScope { quick, deep }

enum AiRuntimeBenchmarkPlanKind { core, full }

AiRuntimeBenchmarkScope decodeBenchmarkScope(Object? value) {
  final raw = value?.toString().trim().toLowerCase();
  return raw == AiRuntimeBenchmarkScope.deep.name
      ? AiRuntimeBenchmarkScope.deep
      : AiRuntimeBenchmarkScope.quick;
}

String benchmarkScopeLabel(AiRuntimeBenchmarkScope scope) {
  return switch (scope) {
    AiRuntimeBenchmarkScope.quick => 'Quick benchmark',
    AiRuntimeBenchmarkScope.deep => 'Deep benchmark',
  };
}

String cpuFallbackSelectionReasonFromFailures(
  Map<AiBackendType, String?> acceleratorFailureReasons,
) {
  final entries = acceleratorFailureReasons.entries
      .where(
        (entry) =>
            !entry.key.isCpuFallback &&
            (entry.value?.trim().isNotEmpty ?? false),
      )
      .toList(growable: false);
  if (entries.isEmpty) {
    return _cpuFallbackNoAcceleratorReason;
  }
  final reasons = entries
      .map((entry) => '${entry.key.label}: ${entry.value!.trim()}')
      .join(' ');
  return 'CPU stays active on this device. $reasons';
}

String backendProbeFailureReason({
  required AiBackendType backendType,
  required Map<String, dynamic>? probe,
}) {
  final explicitReason = _firstProbeText(
    probe?['reason'],
    probe?['error'],
    probe?['message'],
  );
  if (explicitReason != null) {
    return explicitReason;
  }
  if (probe == null) {
    return '${backendType.label} probe did not run.';
  }
  return '${backendType.label} probe returned no concrete reason '
      '(available=${_probeStateValue(probe['available'])}, '
      'compatible=${_probeStateValue(probe['compatible'])}, '
      'success=${_probeStateValue(probe['success'])}).';
}

String? _firstProbeText(Object? first, Object? second, Object? third) {
  for (final value in <Object?>[first, second, third]) {
    final text = value?.toString().trim();
    if (text != null && text.isNotEmpty) {
      return text;
    }
  }
  return null;
}

String _probeStateValue(Object? value) {
  if (value == null) {
    return 'unknown';
  }
  return value.toString();
}

class AiRuntimeBenchmarkPlan {
  const AiRuntimeBenchmarkPlan._({
    required this.scope,
    required this.kind,
    required this.includeTinyRefine,
    required this.includePassiveRefine,
    required this.includeActionableRefine,
    required this.includeChatFirstToken,
    required this.includeActionExtract,
    required this.includeOcrActionExtract,
  });

  const AiRuntimeBenchmarkPlan.quickFull()
      : this._(
          scope: AiRuntimeBenchmarkScope.quick,
          kind: AiRuntimeBenchmarkPlanKind.full,
          includeTinyRefine: true,
          includePassiveRefine: true,
          includeActionableRefine: true,
          includeChatFirstToken: true,
          includeActionExtract: true,
          includeOcrActionExtract: false,
        );

  const AiRuntimeBenchmarkPlan.quickCore()
      : this._(
          scope: AiRuntimeBenchmarkScope.quick,
          kind: AiRuntimeBenchmarkPlanKind.core,
          includeTinyRefine: false,
          includePassiveRefine: false,
          includeActionableRefine: true,
          includeChatFirstToken: true,
          includeActionExtract: true,
          includeOcrActionExtract: false,
        );

  const AiRuntimeBenchmarkPlan.deep()
      : this._(
          scope: AiRuntimeBenchmarkScope.deep,
          kind: AiRuntimeBenchmarkPlanKind.full,
          includeTinyRefine: true,
          includePassiveRefine: true,
          includeActionableRefine: true,
          includeChatFirstToken: true,
          includeActionExtract: true,
          includeOcrActionExtract: true,
        );

  final AiRuntimeBenchmarkScope scope;
  final AiRuntimeBenchmarkPlanKind kind;
  final bool includeTinyRefine;
  final bool includePassiveRefine;
  final bool includeActionableRefine;
  final bool includeChatFirstToken;
  final bool includeActionExtract;
  final bool includeOcrActionExtract;

  String get scopeLabel => benchmarkScopeLabel(scope);

  int get caseCount => includedCaseIds.length;

  List<String> get includedCaseIds {
    return <String>[
      if (includeTinyRefine) 'tiny_refine',
      if (includePassiveRefine) 'passive_refine',
      if (includeActionableRefine) 'actionable_refine',
      if (includeChatFirstToken) 'chat_first_token',
      if (includeActionExtract) 'action_extract',
      if (includeOcrActionExtract) 'ocr_action_extract',
    ];
  }

  List<String> get skippedCaseIds {
    return <String>[
      if (!includeTinyRefine) 'tiny_refine',
      if (!includePassiveRefine) 'passive_refine',
      if (!includeActionableRefine) 'actionable_refine',
      if (!includeChatFirstToken) 'chat_first_token',
      if (!includeActionExtract) 'action_extract',
      if (!includeOcrActionExtract) 'ocr_action_extract',
    ];
  }
}

AiRuntimeBenchmarkPlan buildAiRuntimeBenchmarkPlan({
  required int expectedModelSizeBytes,
  AiRuntimeBenchmarkScope scope = AiRuntimeBenchmarkScope.quick,
}) {
  if (scope == AiRuntimeBenchmarkScope.deep) {
    return const AiRuntimeBenchmarkPlan.deep();
  }
  if (expectedModelSizeBytes >= _veryLargeModelBenchmarkThresholdBytes) {
    return const AiRuntimeBenchmarkPlan.quickCore();
  }
  return const AiRuntimeBenchmarkPlan.quickFull();
}

List<String> _probeStringList(Object? value) {
  if (value is Iterable) {
    return value
        .map((item) => item?.toString().trim() ?? '')
        .where((item) => item.isNotEmpty)
        .toList(growable: false);
  }
  final single = value?.toString().trim();
  if (single == null || single.isEmpty) {
    return const <String>[];
  }
  return <String>[single];
}

AiAndroidGpuFamily detectAndroidGpuFamilyFromProbe(
  Map<String, dynamic>? probe,
) {
  final fingerprintParts = <String>[
    ..._probeStringList(probe?['deviceNames']),
    ..._probeStringList(probe?['deviceDescriptions']),
    ..._probeStringList(probe?['deviceRegistries']),
    ..._probeStringList(probe?['deviceDrivers']),
    if (probe?['reason'] is String) probe!['reason'] as String,
  ];
  final fingerprint = fingerprintParts.join(' ').toLowerCase().trim();
  if (fingerprint.isEmpty) {
    return AiAndroidGpuFamily.unknown;
  }
  if (fingerprint.contains('xclipse') ||
      (fingerprint.contains('samsung') && fingerprint.contains('amd'))) {
    return AiAndroidGpuFamily.xclipse;
  }
  if (fingerprint.contains('adreno') ||
      fingerprint.contains('qualcomm') ||
      fingerprint.contains('snapdragon') ||
      fingerprint.contains('turnip')) {
    return AiAndroidGpuFamily.adreno;
  }
  if (fingerprint.contains('mali') ||
      fingerprint.contains('immortalis') ||
      fingerprint.contains('valhall') ||
      fingerprint.contains('bifrost')) {
    return AiAndroidGpuFamily.mali;
  }
  if (fingerprint.contains('powervr') || fingerprint.contains('img')) {
    return AiAndroidGpuFamily.powervr;
  }
  return AiAndroidGpuFamily.other;
}

String? gemma4AndroidVulkanFamilyBlockReason({
  required String modelId,
  required bool isAndroidPlatform,
  required AiBackendType backendType,
  Map<String, dynamic>? probe,
}) {
  if (!isAndroidPlatform ||
      modelId != _gemma4ModelId ||
      backendType != AiBackendType.llamaVulkan) {
    return null;
  }

  return switch (detectAndroidGpuFamilyFromProbe(probe)) {
    AiAndroidGpuFamily.adreno => null,
    AiAndroidGpuFamily.xclipse => null,
    AiAndroidGpuFamily.mali => null,
    AiAndroidGpuFamily.unknown ||
    AiAndroidGpuFamily.powervr ||
    AiAndroidGpuFamily.other =>
      _gemma4VulkanUnknownFamilyBlockedReason,
  };
}

bool isGemmaExperimentalVulkanBlockedReason(String? reason) {
  if (reason == null || reason.trim().isEmpty) {
    return false;
  }
  return reason == _gemma4VulkanUnknownFamilyBlockedReason ||
      reason == _gemma4VulkanAutoDisabledReason ||
      reason == _experimentalGemmaVulkanAutoDisabledReason;
}

bool isBackendUsableFromCompatibilityCheck({
  required String modelId,
  required bool isAndroidPlatform,
  required AiBackendType backendType,
  required bool available,
  required bool compatible,
  required bool successful,
}) {
  if (!available || !compatible) {
    return false;
  }
  if (successful ||
      backendType.isCpuFallback ||
      backendType == AiBackendType.androidLiteRtLm) {
    return true;
  }
  return isAndroidPlatform &&
      modelId == _gemma4ModelId &&
      (backendType == AiBackendType.llamaVulkan ||
          backendType == AiBackendType.androidQnnNpu);
}

bool nativeAndroidVulkanBf16ShadersEnabled(
  Map<String, Object?> nativeRuntimeInfo,
) {
  final raw = nativeRuntimeInfo['androidVulkanBf16ShadersEnabled'];
  if (raw is bool) {
    return raw;
  }
  final normalized = raw?.toString().trim().toLowerCase();
  return normalized == 'true' || normalized == '1';
}

bool shouldForceSingleLaneGemmaRuntime({
  required String modelId,
  bool? isAndroidPlatform,
}) {
  final isAndroid = isAndroidPlatform ?? Platform.isAndroid;
  if (!isAndroid) {
    return false;
  }
  if (modelId == _gemma4ModelId) {
    return true;
  }
  try {
    return runtimeFamilyForModelIdOrThrow(modelId) == aiRuntimeFamilyLiteRtLm;
  } catch (_) {
    return false;
  }
}

bool shouldIgnoreStaleSelectionForRouting({
  required AiRuntimeSelectionRecord selection,
  required int currentProfileCount,
  String currentCalibrationVersion = aiRuntimeCalibrationVersion,
}) {
  if (selection.calibrationVersion == currentCalibrationVersion) {
    return false;
  }
  if (currentProfileCount > 0) {
    return false;
  }
  final selectedBackend = AiBackendType.fromValue(selection.selectedBackend);
  return !selectedBackend.isCpuFallback ||
      selection.manualOverrideBackend != null;
}

AiBackendType effectiveSelectedBackendForCurrentRuntime({
  required String modelId,
  required AiRuntimeSelectionRecord selection,
  required int currentProfileCount,
  required Map<String, Object?> nativeRuntimeInfo,
  bool? isAndroidPlatform,
}) {
  if (shouldIgnoreStaleSelectionForRouting(
    selection: selection,
    currentProfileCount: currentProfileCount,
  )) {
    return defaultBackendForModelId(modelId);
  }
  final selectedBackend = AiBackendType.fromValue(selection.selectedBackend);
  final isAndroid = isAndroidPlatform ?? Platform.isAndroid;
  if (isAndroid &&
      modelId == _gemma4ModelId &&
      selectedBackend == AiBackendType.llamaVulkan &&
      !nativeAndroidVulkanBf16ShadersEnabled(nativeRuntimeInfo)) {
    return AiBackendType.llamaCpu;
  }
  return selectedBackend;
}

class AiRuntimeBackendUsageSnapshot {
  const AiRuntimeBackendUsageSnapshot({
    required this.modelId,
    required this.modelDisplayName,
    required this.selectedBackend,
    required this.manualOverrideBackend,
    required this.effectiveNoteBackend,
    required this.rankedBackends,
    required this.selectionReason,
  });

  final String modelId;
  final String modelDisplayName;
  final AiBackendType selectedBackend;
  final AiBackendType? manualOverrideBackend;
  final AiBackendType effectiveNoteBackend;
  final List<AiBackendType> rankedBackends;
  final String selectionReason;

  bool get isGpuSelected => selectedBackend == AiBackendType.llamaVulkan;
  bool get isGpuManuallySelected =>
      manualOverrideBackend == AiBackendType.llamaVulkan;
  bool get isGpuEffectiveForNotes =>
      effectiveNoteBackend == AiBackendType.llamaVulkan;
  bool get shouldWarnForLongScenario =>
      isGpuSelected || isGpuManuallySelected || isGpuEffectiveForNotes;
}

int benchmarkGeneratedTokenCount(Map<String, dynamic> payload) {
  return _benchmarkInt(payload['generatedTokens']);
}

bool benchmarkHasGeneratedTokens(Map<String, dynamic> payload) {
  if (payload['success'] != true) {
    return false;
  }
  if (payload.containsKey('generatedTokens')) {
    return benchmarkGeneratedTokenCount(payload) > 0;
  }
  return _benchmarkInt(payload['firstTokenMs']) > 0 ||
      _benchmarkDouble(payload['decodeMsPerToken']) > 0;
}

bool benchmarkHasUsableTiming(Map<String, dynamic> payload) {
  if (payload['success'] != true) {
    return false;
  }
  if (benchmarkHasGeneratedTokens(payload)) {
    return true;
  }
  return _benchmarkInt(payload['totalMs']) > 0 ||
      _benchmarkInt(payload['promptMs']) > 0 ||
      _benchmarkInt(payload['firstTokenMs']) > 0 ||
      _benchmarkDouble(payload['decodeMsPerToken']) > 0;
}

Map<String, dynamic> buildSkippedBenchmarkPayload({
  required AiRuntimeBenchmarkCase benchmarkCase,
  required String reason,
}) {
  return <String, dynamic>{
    'success': true,
    'skipped': true,
    'skipReason': reason,
    'promptMs': 0,
    'firstTokenMs': 0,
    'decodeMsPerToken': 0,
    'generatedTokens': 0,
    'totalMs': 0,
    'memoryMb': 0,
    'inputChars': 0,
    'promptChars': benchmarkCase.prompt.length,
    'operationMode': benchmarkCase.operationMode,
  };
}

Map<String, dynamic> buildProxyBenchmarkPayload({
  required AiRuntimeBenchmarkCase benchmarkCase,
  required String reason,
  required int proxyTotalMs,
  required double memoryMb,
}) {
  return <String, dynamic>{
    'success': true,
    'skipped': true,
    'proxy': true,
    'skipReason': reason,
    'promptMs': 0,
    'firstTokenMs': 0,
    'decodeMsPerToken': 0,
    'generatedTokens': 0,
    'totalMs': proxyTotalMs,
    'memoryMb': memoryMb,
    'inputChars': 0,
    'promptChars': benchmarkCase.prompt.length,
    'operationMode': benchmarkCase.operationMode,
  };
}

String buildQuickBenchmarkShortenedNote() {
  return '$_quickBenchmarkShortenedPrefix'
      'Quick benchmark stopped early after this backend was already behind the current winner. '
      'The action-extract time shown here is a conservative proxy.';
}

String? aiRuntimeProfileBenchmarkNote(AiRuntimeProfileRecord record) {
  final reason = record.failureReason?.trim();
  if (reason == null || reason.isEmpty || !record.successful) {
    return null;
  }
  if (!reason.startsWith(_quickBenchmarkShortenedPrefix)) {
    return null;
  }
  return reason.substring(_quickBenchmarkShortenedPrefix.length).trim();
}

String? normalizeLiteRtRuntimeExecutor(Object? value) {
  final normalized = value?.toString().trim().toLowerCase();
  return switch (normalized) {
    'auto' => 'auto',
    'cpu' => 'cpu',
    'gpu' => 'gpu',
    _ => null,
  };
}

String? liteRtRuntimeExecutorFromProfile({
  required AiBackendType backendType,
  String? runtimeProfile,
}) {
  if (backendType != AiBackendType.androidLiteRtLm || runtimeProfile == null) {
    return null;
  }
  const marker = 'litert_executor=';
  final start = runtimeProfile.indexOf(marker);
  if (start == -1) {
    return null;
  }
  final valueStart = start + marker.length;
  final valueEnd = runtimeProfile.indexOf(';', valueStart);
  final rawValue = valueEnd == -1
      ? runtimeProfile.substring(valueStart)
      : runtimeProfile.substring(valueStart, valueEnd);
  return normalizeLiteRtRuntimeExecutor(rawValue);
}

String overrideLiteRtExecutorInRuntimeProfile(
  String runtimeProfile,
  AiLiteRtExecutorPreference executor,
) {
  final segments = runtimeProfile
      .split(';')
      .where((segment) => segment.isNotEmpty)
      .where((segment) => !segment.startsWith('litert_executor='))
      .toList(growable: true);
  segments.add('litert_executor=${executor.value}');
  return segments.join(';');
}

AiRuntimeProfileRecord? _selectProfileForBackend({
  required AiBackendType? selectedBackend,
  required AiRuntimeSelectionRecord? selection,
  required List<AiRuntimeProfileRecord> profiles,
}) {
  if (selectedBackend == null) {
    return null;
  }
  final matching = profiles
      .where((profile) => profile.backendType == selectedBackend.value)
      .toList(growable: false);
  if (matching.isEmpty) {
    return null;
  }
  if (selectedBackend == AiBackendType.androidLiteRtLm) {
    final selectedExecutor = normalizeLiteRtRuntimeExecutor(
      selection?.selectedRuntimeExecutor,
    );
    if (selectedExecutor != null) {
      for (final profile in matching) {
        if (profile.runtimeExecutor == selectedExecutor ||
            profile.requestedRuntimeExecutor == selectedExecutor) {
          return profile;
        }
      }
    }
  }
  matching.sort((left, right) {
    final successComparison =
        (right.successful ? 1 : 0).compareTo(left.successful ? 1 : 0);
    if (successComparison != 0) {
      return successComparison;
    }
    final scoreComparison = left.score.compareTo(right.score);
    if (scoreComparison != 0) {
      return scoreComparison;
    }
    return right.lastBenchAt.compareTo(left.lastBenchAt);
  });
  return matching.first;
}

double scoreRuntimeMeasurements({
  required AiPerformanceMode mode,
  required int loadMs,
  required int firstTokenMs,
  required double decodeMsPerToken,
  required int realisticCaseMs,
  required double memoryMb,
  double stabilityPenalty = 0,
  double thermalPenalty = 0,
}) {
  final firstToken = firstTokenMs.toDouble();
  final decode = decodeMsPerToken;
  final realistic = realisticCaseMs.toDouble();
  final load = loadMs.toDouble();
  final memory = memoryMb;
  final stability = stabilityPenalty * 100;
  final thermal = thermalPenalty * 100;

  return switch (mode) {
    AiPerformanceMode.balanced => (firstToken * 0.20) +
        (decode * 0.15) +
        (realistic * 0.45) +
        (load * 0.10) +
        ((stability + (memory / 10)) * 0.10),
    AiPerformanceMode.fastestResponse => (firstToken * 0.35) +
        (decode * 0.25) +
        (realistic * 0.25) +
        (load * 0.05) +
        (stability * 0.10),
    AiPerformanceMode.batterySaver => (firstToken * 0.15) +
        (decode * 0.10) +
        (realistic * 0.25) +
        (load * 0.10) +
        (memory * 0.25) +
        (thermal * 0.15),
    AiPerformanceMode.stable => (stability * 0.35) +
        (firstToken * 0.15) +
        (decode * 0.10) +
        (realistic * 0.25) +
        (load * 0.05) +
        ((memory + thermal) * 0.10),
  };
}

bool shouldStopQuickBenchmarkEarly({
  required AiRuntimeBenchmarkScope benchmarkScope,
  required AiPerformanceMode performanceMode,
  required double incumbentScore,
  required int loadMs,
  required int firstTokenMs,
  required double decodeMsPerToken,
  required double memoryMb,
}) {
  if (benchmarkScope != AiRuntimeBenchmarkScope.quick ||
      incumbentScore >= _unusableBackendScore ||
      (firstTokenMs <= 0 && decodeMsPerToken <= 0)) {
    return false;
  }

  final optimisticScore = scoreRuntimeMeasurements(
    mode: performanceMode,
    loadMs: loadMs,
    firstTokenMs: firstTokenMs,
    decodeMsPerToken: decodeMsPerToken,
    realisticCaseMs: 0,
    memoryMb: memoryMb,
  );
  return optimisticScore >= incumbentScore;
}

Map<String, dynamic>? selectBenchmarkTimingPayloadForProfile({
  required Map<String, dynamic> tinyRefineResult,
  required Map<String, dynamic> passiveRefineResult,
  required Map<String, dynamic> actionableRefineResult,
  required Map<String, dynamic> chatFirstTokenResult,
  required Map<String, dynamic> actionExtractResult,
  required Map<String, dynamic> ocrActionExtractResult,
}) {
  for (final payload in <Map<String, dynamic>>[
    actionExtractResult,
    ocrActionExtractResult,
    actionableRefineResult,
    passiveRefineResult,
    tinyRefineResult,
    chatFirstTokenResult,
  ]) {
    if (benchmarkHasUsableTiming(payload)) {
      return payload;
    }
  }
  return null;
}

String? benchmarkTimingPayloadSourceForProfile({
  required Map<String, dynamic> tinyRefineResult,
  required Map<String, dynamic> passiveRefineResult,
  required Map<String, dynamic> actionableRefineResult,
  required Map<String, dynamic> chatFirstTokenResult,
  required Map<String, dynamic> actionExtractResult,
  required Map<String, dynamic> ocrActionExtractResult,
}) {
  final payload = selectBenchmarkTimingPayloadForProfile(
    tinyRefineResult: tinyRefineResult,
    passiveRefineResult: passiveRefineResult,
    actionableRefineResult: actionableRefineResult,
    chatFirstTokenResult: chatFirstTokenResult,
    actionExtractResult: actionExtractResult,
    ocrActionExtractResult: ocrActionExtractResult,
  );
  if (payload == null) {
    return null;
  }
  if (identical(payload, tinyRefineResult)) {
    return 'tiny_refine';
  }
  if (identical(payload, passiveRefineResult)) {
    return 'passive_refine';
  }
  if (identical(payload, actionableRefineResult)) {
    return 'actionable_refine';
  }
  if (identical(payload, chatFirstTokenResult)) {
    return 'chat_first_token';
  }
  if (identical(payload, actionExtractResult)) {
    return 'action_extract';
  }
  if (identical(payload, ocrActionExtractResult)) {
    return 'ocr_action_extract';
  }
  return null;
}

int runtimeProfileSelectionTier({
  required AiBackendType backendType,
  required bool successful,
}) {
  if (successful) {
    return 0;
  }
  if (!backendType.isCpuFallback) {
    return 1;
  }
  return 2;
}

class AiBenchmarkSummary {
  const AiBenchmarkSummary({
    required this.selectedBackend,
    required this.selectedProfile,
    required this.benchmarkWinner,
    required this.benchmarkWinnerBackend,
    required this.benchmarkedBackends,
    required this.compatibleWithoutBenchmarkBackends,
    required this.selectedTimingStatus,
    required this.selectedCompatibleWithoutBenchmark,
    required this.visibleProfileRows,
    required this.totalProfileRows,
    required this.staleProfileRows,
    required this.missingRowReason,
  });

  final AiBackendType? selectedBackend;
  final AiRuntimeProfileRecord? selectedProfile;
  final AiRuntimeProfileRecord? benchmarkWinner;
  final AiBackendType? benchmarkWinnerBackend;
  final List<AiBackendType> benchmarkedBackends;
  final List<AiBackendType> compatibleWithoutBenchmarkBackends;
  final String selectedTimingStatus;
  final bool selectedCompatibleWithoutBenchmark;
  final int visibleProfileRows;
  final int totalProfileRows;
  final int staleProfileRows;
  final String? missingRowReason;

  bool get hasVisibleProfiles => visibleProfileRows > 0;
  bool get selectedHasSuccessfulBenchmark =>
      selectedProfile?.successful == true;
}

AiBenchmarkSummary buildAiBenchmarkSummary({
  required AiRuntimeSelectionRecord? selection,
  required List<AiRuntimeProfileRecord> profiles,
  required List<AiRuntimeProfileRecord> allProfiles,
  required String osVersion,
  String currentRuntimeVersion = aiRuntimeCalibrationVersion,
}) {
  final selectedBackend = selection == null
      ? null
      : AiBackendType.fromValue(selection.selectedBackend);
  final selectedProfile = _selectProfileForBackend(
    selectedBackend: selectedBackend,
    selection: selection,
    profiles: profiles,
  );
  final benchmarkWinner = pickBestSuccessfulBenchmarkProfile(profiles);
  final benchmarkWinnerBackend = benchmarkWinner == null
      ? null
      : AiBackendType.fromValue(benchmarkWinner.backendType);
  final benchmarkedBackends = profiles
      .where(aiRuntimeProfileHasBenchmarkResult)
      .map((profile) => AiBackendType.fromValue(profile.backendType))
      .toSet()
      .toList(growable: false)
    ..sort((left, right) => left.label.compareTo(right.label));
  final compatibleWithoutBenchmarkBackends = profiles
      .where(aiRuntimeProfileIsCompatibleWithoutBenchmark)
      .map((profile) => AiBackendType.fromValue(profile.backendType))
      .toSet()
      .toList(growable: false)
    ..sort((left, right) => left.label.compareTo(right.label));
  final selectedTimingStatus = selectedProfile == null
      ? 'No current row'
      : aiRuntimeProfileTimingStatusLabel(selectedProfile);
  final staleProfileRows = countStaleRuntimeProfiles(
    allProfiles,
    osVersion: osVersion,
    currentRuntimeVersion: currentRuntimeVersion,
  );

  return AiBenchmarkSummary(
    selectedBackend: selectedBackend,
    selectedProfile: selectedProfile,
    benchmarkWinner: benchmarkWinner,
    benchmarkWinnerBackend: benchmarkWinnerBackend,
    benchmarkedBackends: benchmarkedBackends,
    compatibleWithoutBenchmarkBackends: compatibleWithoutBenchmarkBackends,
    selectedTimingStatus: selectedTimingStatus,
    selectedCompatibleWithoutBenchmark: selectedProfile != null &&
        aiRuntimeProfileIsCompatibleWithoutBenchmark(selectedProfile),
    visibleProfileRows: profiles.length,
    totalProfileRows: allProfiles.length,
    staleProfileRows: staleProfileRows,
    missingRowReason: _benchmarkMissingRowReason(
      selection: selection,
      selectedBackend: selectedBackend,
      selectedProfile: selectedProfile,
      visibleProfileRows: profiles.length,
      staleProfileRows: staleProfileRows,
    ),
  );
}

int countStaleRuntimeProfiles(
  List<AiRuntimeProfileRecord> profiles, {
  required String osVersion,
  String currentRuntimeVersion = aiRuntimeCalibrationVersion,
}) {
  return profiles
      .where(
        (profile) =>
            profile.appRuntimeVersion != currentRuntimeVersion ||
            profile.osVersion != osVersion,
      )
      .length;
}

String aiRuntimeProfileTimingStatusLabel(AiRuntimeProfileRecord record) {
  if (aiRuntimeProfileHasBenchmarkResult(record)) {
    if (aiRuntimeProfileUsesProxyTiming(record)) {
      return 'Measured, proxy timing';
    }
    return record.successful ? 'Measured' : 'Measured, failed';
  }
  if (aiRuntimeProfileIsCompatibleWithoutBenchmark(record)) {
    return 'Compatible, not timed';
  }
  if (!record.available) {
    return 'Unavailable';
  }
  if (!record.compatible) {
    return 'Incompatible';
  }
  return 'No timing yet';
}

AiRuntimeProfileRecord? pickBestSuccessfulBenchmarkProfile(
  List<AiRuntimeProfileRecord> profiles,
) {
  final successfulProfiles = profiles
      .where(
        (profile) =>
            profile.available &&
            profile.compatible &&
            profile.successful &&
            !aiRuntimeProfileUsesProxyTiming(profile),
      )
      .toList(growable: false);
  if (successfulProfiles.isEmpty) {
    return null;
  }

  successfulProfiles.sort((left, right) {
    final scoreComparison = left.score.compareTo(right.score);
    if (scoreComparison != 0) {
      return scoreComparison;
    }
    return right.lastBenchAt.compareTo(left.lastBenchAt);
  });
  return successfulProfiles.first;
}

bool aiRuntimeProfileHasBenchmarkResult(AiRuntimeProfileRecord record) {
  return record.successful ||
      record.loadMs > 0 ||
      record.promptMs > 0 ||
      record.firstTokenMs > 0 ||
      record.realisticCaseMs > 0 ||
      record.decodeMsPerToken > 0;
}

bool aiRuntimeProfileHasTokenTiming(AiRuntimeProfileRecord record) {
  return record.firstTokenMs > 0 || record.decodeMsPerToken > 0;
}

bool aiRuntimeProfileUsesProxyTiming(AiRuntimeProfileRecord record) {
  final reason = record.failureReason?.trim();
  if (reason == null || reason.isEmpty) {
    return false;
  }
  return reason.startsWith(_proxyTimingFailurePrefix) ||
      reason.toLowerCase().contains('without usable timing tokens');
}

String? aiRuntimeProfileProxyTimingNote(AiRuntimeProfileRecord record) {
  if (!aiRuntimeProfileUsesProxyTiming(record)) {
    return null;
  }
  final reason = record.failureReason!.trim();
  if (reason.startsWith(_proxyTimingFailurePrefix)) {
    return reason.substring(_proxyTimingFailurePrefix.length).trim();
  }
  return reason;
}

bool aiRuntimeProfileIsCompatibleWithoutBenchmark(
  AiRuntimeProfileRecord record,
) {
  return record.available &&
      record.compatible &&
      !record.successful &&
      !aiRuntimeProfileHasBenchmarkResult(record);
}

String? _benchmarkMissingRowReason({
  required AiRuntimeSelectionRecord? selection,
  required AiBackendType? selectedBackend,
  required AiRuntimeProfileRecord? selectedProfile,
  required int visibleProfileRows,
  required int staleProfileRows,
}) {
  if (selectedBackend != null && selectedProfile == null) {
    if (staleProfileRows > 0 || selection?.lastBenchAt != null) {
      return 'No current timing row for ${selectedBackend.label}. Older rows are hidden because the runtime stamp or OS changed.';
    }
    return 'No current timing row for ${selectedBackend.label}. Run backend check for compatibility, or speed benchmark for timing numbers.';
  }
  if (visibleProfileRows == 0 && selection?.lastBenchAt != null) {
    return 'A backend-check timestamp exists, but no current rows match this runtime stamp and OS.';
  }
  if (visibleProfileRows == 0) {
    return 'No backend rows are saved for this model/device yet.';
  }
  if (selectedProfile != null &&
      selectedProfile.compatible &&
      !selectedProfile.successful) {
    return aiRuntimeProfileIsCompatibleWithoutBenchmark(selectedProfile)
        ? 'The selected backend is compatible but not timed yet.'
        : 'The selected backend has no successful speed result yet.';
  }
  return null;
}

int _benchmarkInt(Object? value) {
  if (value is num) {
    return value.toInt();
  }
  if (value is String) {
    return int.tryParse(value) ?? 0;
  }
  return 0;
}

double _benchmarkDouble(Object? value) {
  if (value is num) {
    return value.toDouble();
  }
  if (value is String) {
    return double.tryParse(value) ?? 0;
  }
  return 0;
}

Map<String, dynamic> resetRiskyBackendRecoveryState(
  Map<String, dynamic> state, {
  String? updatedAt,
}) {
  final cleared = Map<String, dynamic>.from(state);
  cleared.remove('autoDisabledRiskyBackends');
  cleared.remove('pendingBackend');
  cleared.remove('pendingStartedAt');
  if (updatedAt != null) {
    cleared['updatedAt'] = updatedAt;
  }
  return cleared;
}

String androidGpuFamilyLabel(AiAndroidGpuFamily family) {
  return switch (family) {
    AiAndroidGpuFamily.adreno => 'Qualcomm Adreno',
    AiAndroidGpuFamily.xclipse => 'Samsung Xclipse',
    AiAndroidGpuFamily.mali => 'ARM Mali / Immortalis',
    AiAndroidGpuFamily.powervr => 'PowerVR',
    AiAndroidGpuFamily.other => 'Other Android GPU',
    AiAndroidGpuFamily.unknown => 'Unknown Android GPU',
  };
}

bool _probeBackendIsUsable(Map<String, dynamic>? probe) {
  return probe?['available'] == true && probe?['compatible'] == true;
}

String _probeReasonOrFallback(Map<String, dynamic>? probe, String fallback) {
  final reason = _firstProbeText(
    probe?['reason'],
    probe?['error'],
    probe?['message'],
  );
  if (reason != null) {
    return reason;
  }
  return fallback;
}

class AiAndroidBackendPlan {
  const AiAndroidBackendPlan({
    required this.gpuFamily,
    required this.preferredBackend,
    required this.driverApiLabel,
    required this.headline,
    required this.details,
    required this.vulkanStatus,
    required this.qnnStatus,
    required this.vulkanReady,
    required this.qnnReady,
    required this.experimentalVulkanAvailable,
    required this.experimentalVulkanEnabled,
  });

  final AiAndroidGpuFamily gpuFamily;
  final AiBackendType preferredBackend;
  final String driverApiLabel;
  final String headline;
  final String details;
  final String vulkanStatus;
  final String qnnStatus;
  final bool vulkanReady;
  final bool qnnReady;
  final bool experimentalVulkanAvailable;
  final bool experimentalVulkanEnabled;
}

AiAndroidBackendPlan buildGemma4AndroidBackendPlan({
  required Map<String, dynamic>? vulkanProbe,
  required Map<String, dynamic>? qnnProbe,
  required bool experimentalVulkanEnabled,
  required bool nativeVulkanBf16ShadersEnabled,
  required Set<AiBackendType> autoDisabledBackends,
}) {
  final gpuFamily = detectAndroidGpuFamilyFromProbe(vulkanProbe);
  final familyLabel = androidGpuFamilyLabel(gpuFamily);
  final vulkanAutoDisabled = autoDisabledBackends.contains(
    AiBackendType.llamaVulkan,
  );
  final qnnAutoDisabled = autoDisabledBackends.contains(
    AiBackendType.androidQnnNpu,
  );
  final vulkanUsable =
      _probeBackendIsUsable(vulkanProbe) && !vulkanAutoDisabled;
  final qnnUsable = _probeBackendIsUsable(qnnProbe) && !qnnAutoDisabled;
  final experimentalVulkanAvailable = gpuFamily == AiAndroidGpuFamily.unknown ||
      gpuFamily == AiAndroidGpuFamily.other ||
      gpuFamily == AiAndroidGpuFamily.powervr;

  final vulkanStatus = vulkanAutoDisabled
      ? _gemma4VulkanAutoDisabledReason
      : !nativeVulkanBf16ShadersEnabled
          ? 'This native build does not include the Android Vulkan BF16 shader variants Gemma 4 needs during decode, so CPU or QNN stays intentional for this build.'
          : vulkanUsable
              ? 'Vulkan GPU path is available on this device.'
              : _probeReasonOrFallback(
                  vulkanProbe,
                  'Vulkan GPU path is not available on this device.',
                );
  final qnnStatus = qnnAutoDisabled
      ? _gemma4QnnAutoDisabledReason
      : qnnUsable
          ? 'Qualcomm QNN / Hexagon path is available on this device, but this app has not certified it on a real QNN device yet.'
          : _probeReasonOrFallback(
              qnnProbe,
              'Qualcomm QNN / Hexagon is not available on this device.',
            );

  if (experimentalVulkanEnabled && vulkanUsable) {
    return AiAndroidBackendPlan(
      gpuFamily: gpuFamily,
      preferredBackend: AiBackendType.llamaVulkan,
      driverApiLabel: 'Vulkan',
      headline: 'Experimental Vulkan is active for $familyLabel.',
      details:
          'The app can benchmark and use Gemma on Vulkan for this GPU family right now. If a risky Vulkan session crashes, the app will automatically disable the experiment and return to CPU-safe mode on the next launch.',
      vulkanStatus: vulkanStatus,
      qnnStatus: qnnStatus,
      vulkanReady: vulkanUsable,
      qnnReady: qnnUsable,
      experimentalVulkanAvailable: experimentalVulkanAvailable,
      experimentalVulkanEnabled: true,
    );
  }

  if (qnnUsable) {
    return AiAndroidBackendPlan(
      gpuFamily: gpuFamily,
      preferredBackend: AiBackendType.androidQnnNpu,
      driverApiLabel: 'QNN / Hexagon',
      headline:
          'This device can try the uncertified Qualcomm QNN / Hexagon path.',
      details:
          'The runtime can probe a dedicated Snapdragon NPU path on this device, so auto mode can benchmark both QNN and Vulkan and keep the better backend for the selected performance mode. Treat QNN as implemented but not certified until a real QNN-capable device completes a clean run. If a risky QNN session crashes, the app will automatically disable QNN and fall back on the next launch.',
      vulkanStatus: vulkanStatus,
      qnnStatus: qnnStatus,
      vulkanReady: vulkanUsable,
      qnnReady: qnnUsable,
      experimentalVulkanAvailable: experimentalVulkanAvailable,
      experimentalVulkanEnabled: false,
    );
  }

  if (!nativeVulkanBf16ShadersEnabled) {
    return AiAndroidBackendPlan(
      gpuFamily: gpuFamily,
      preferredBackend: AiBackendType.llamaCpu,
      driverApiLabel: 'CPU',
      headline: 'Keep Gemma on CPU on this device.',
      details:
          'This build is missing the Android Vulkan BF16 shader path Gemma 4 needs, so CPU stays intentional until a BF16-capable native build is installed.',
      vulkanStatus: vulkanStatus,
      qnnStatus: qnnStatus,
      vulkanReady: false,
      qnnReady: qnnUsable,
      experimentalVulkanAvailable: experimentalVulkanAvailable,
      experimentalVulkanEnabled: false,
    );
  }

  if (gpuFamily == AiAndroidGpuFamily.adreno && vulkanUsable) {
    return AiAndroidBackendPlan(
      gpuFamily: gpuFamily,
      preferredBackend: AiBackendType.llamaVulkan,
      driverApiLabel: 'Vulkan',
      headline: 'Use Vulkan on this $familyLabel device.',
      details:
          'This is the first validated Android GPU family for Gemma 4 in the current runtime, so auto mode should prefer Vulkan when benchmarking confirms it wins on this phone.',
      vulkanStatus: vulkanStatus,
      qnnStatus: qnnStatus,
      vulkanReady: vulkanUsable,
      qnnReady: qnnUsable,
      experimentalVulkanAvailable: false,
      experimentalVulkanEnabled: false,
    );
  }

  if ((gpuFamily == AiAndroidGpuFamily.xclipse ||
          gpuFamily == AiAndroidGpuFamily.mali) &&
      vulkanUsable) {
    return AiAndroidBackendPlan(
      gpuFamily: gpuFamily,
      preferredBackend: AiBackendType.llamaVulkan,
      driverApiLabel: 'Vulkan',
      headline: 'Use guarded Vulkan on this $familyLabel device.',
      details:
          'Gemma Vulkan is now allowed on this GPU family through a conservative safety profile that disables some aggressive Vulkan kernels while keeping GPU acceleration enabled. Auto mode can benchmark and use it, and if a native Vulkan session still crashes, the app will automatically disable Vulkan and fall back to CPU on the next launch.',
      vulkanStatus: vulkanStatus,
      qnnStatus: qnnStatus,
      vulkanReady: vulkanUsable,
      qnnReady: qnnUsable,
      experimentalVulkanAvailable: false,
      experimentalVulkanEnabled: false,
    );
  }

  if (experimentalVulkanAvailable) {
    return AiAndroidBackendPlan(
      gpuFamily: gpuFamily,
      preferredBackend: AiBackendType.llamaCpu,
      driverApiLabel: 'CPU',
      headline: 'Keep Gemma on CPU on this $familyLabel device.',
      details:
          'Vulkan is the only GPU API path available here, but this GPU family is not yet validated for Gemma 4 in the current runtime. CPU stays the default until this device family is promoted into the supported benchmark path.',
      vulkanStatus: vulkanStatus,
      qnnStatus: qnnStatus,
      vulkanReady: vulkanUsable,
      qnnReady: qnnUsable,
      experimentalVulkanAvailable: true,
      experimentalVulkanEnabled: false,
    );
  }

  return AiAndroidBackendPlan(
    gpuFamily: gpuFamily,
    preferredBackend: AiBackendType.llamaCpu,
    driverApiLabel: 'CPU',
    headline: 'Keep Gemma on CPU on this device.',
    details: nativeVulkanBf16ShadersEnabled
        ? 'No validated Android accelerator path is available for this hardware in the current runtime, so CPU stays as the safe baseline.'
        : 'This build is missing the Android Vulkan BF16 shader path Gemma 4 needs, so CPU stays intentional until a BF16-capable native build is installed.',
    vulkanStatus: vulkanStatus,
    qnnStatus: qnnStatus,
    vulkanReady: vulkanUsable,
    qnnReady: qnnUsable,
    experimentalVulkanAvailable: false,
    experimentalVulkanEnabled: false,
  );
}

String _buildBenchmarkNotePayload(Map<String, Object?> payload) {
  return jsonEncode(payload);
}

final _tinyRefineBenchmarkCase = AiRuntimeBenchmarkCase(
  id: 'tiny_refine',
  operationMode: 'refine_only_note',
  prompt: _buildBenchmarkNotePayload(<String, Object?>{
    'operation_mode': 'refine_only_note',
    'input_text': 'Buy milk tomorrow.',
    'requested_title': 'Groceries',
    'command_intent': 'none',
    'note_intent_class_hint': 'actionable_mixed',
    'prompt_version': aiPromptVersion,
    'timezone_offset_minutes': 120,
    'now_iso': '2026-04-20T09:00:00+02:00',
  }),
  maxGenTokens: 48,
);
final _passiveRefineBenchmarkCase = AiRuntimeBenchmarkCase(
  id: 'passive_refine',
  operationMode: 'refine_only_note',
  prompt: _buildBenchmarkNotePayload(<String, Object?>{
    'operation_mode': 'refine_only_note',
    'input_text':
        'The blue notebook idea still feels promising. I want to revisit the quiet library corner after lunch because that space helped me think clearly, and the opening paragraph should stay more personal than polished.',
    'requested_title': 'Notebook idea',
    'command_intent': 'none',
    'note_intent_class_hint': 'passive_note',
    'prompt_version': aiPromptVersion,
    'timezone_offset_minutes': 120,
    'now_iso': '2026-04-20T09:00:00+02:00',
  }),
  maxGenTokens: 80,
);
final _actionableRefineBenchmarkCase = AiRuntimeBenchmarkCase(
  id: 'actionable_refine',
  operationMode: 'refine_only_note',
  prompt: _buildBenchmarkNotePayload(<String, Object?>{
    'operation_mode': 'refine_only_note',
    'input_text':
        'Renew the passport this week, send Maya the invoice PDF after lunch, buy printer ink on the way home, and ask the clinic tomorrow morning whether the lab results are ready.',
    'requested_title': 'Admin errands',
    'command_intent': 'none',
    'note_intent_class_hint': 'actionable_mixed',
    'prompt_version': aiPromptVersion,
    'timezone_offset_minutes': 120,
    'now_iso': '2026-04-20T09:00:00+02:00',
  }),
  maxGenTokens: 96,
);
const _chatFirstTokenBenchmarkCase = AiRuntimeBenchmarkCase(
  id: 'chat_first_token',
  operationMode: 'chat',
  prompt:
      'Reply to this chat with one short friendly answer: I just dumped a messy note into the app. Can you tell me if it is still working in the background?',
  maxGenTokens: 24,
);

const _liteRtQuickBenchmarkPrompt = 'Say OK.';
const _liteRtQuickBenchmarkMaxTokens = 8;
final _actionExtractBenchmarkCase = AiRuntimeBenchmarkCase(
  id: 'action_extract',
  operationMode: 'extract_actions',
  prompt: _buildBenchmarkNotePayload(<String, Object?>{
    'operation_mode': 'extract_actions',
    'refined_text':
        'Renew the passport this week. Send Maya the invoice PDF after lunch. Buy printer ink on the way home. Ask the clinic tomorrow morning whether the lab results are ready.',
    'requested_title': 'Admin errands',
    'allowed_kinds': const <String>['task', 'routine', 'event', 'label'],
    'command_intent': 'none',
    'note_intent_class': 'actionable_mixed',
    'prompt_version': aiPromptVersion,
    'timezone_offset_minutes': 120,
    'now_iso': '2026-04-20T09:00:00+02:00',
  }),
  maxGenTokens: 128,
);
final _ocrActionExtractBenchmarkCase = AiRuntimeBenchmarkCase(
  id: 'ocr_action_extract',
  operationMode: 'extract_actions',
  prompt: _buildBenchmarkNotePayload(<String, Object?>{
    'operation_mode': 'extract_actions',
    'refined_text':
        'Career fair on Thursday at 10:00 in Hall B. Bring a printed CV. Talk to the visa advisor after the seminar. Follow up with Anna on Friday. Check the scholarship deadline next Tuesday.',
    'ocr_text':
        'Career fair Thursday 10:00 Hall B. Bring printed CV. Talk to visa advisor after seminar. Follow up with Anna Friday. Scholarship deadline next Tuesday.',
    'requested_title': 'Career fair follow-up',
    'allowed_kinds': const <String>['task', 'routine', 'event', 'label'],
    'command_intent': 'none',
    'note_intent_class': 'actionable_mixed',
    'prompt_version': aiPromptVersion,
    'timezone_offset_minutes': 120,
    'now_iso': '2026-04-20T09:00:00+02:00',
  }),
  maxGenTokens: 128,
);

bool shouldEnableParallelAiLanes({
  required int expectedSizeBytes,
  required AiBackendType backendType,
  int? measuredFirstTokenMs,
  double? measuredDecodeMsPerToken,
  double? measuredMemoryMb,
}) {
  if (expectedSizeBytes <= 0) {
    return false;
  }
  if (expectedSizeBytes <= _parallelAlwaysOnModelSizeThresholdBytes) {
    return true;
  }
  if (!backendType.isCpuFallback &&
      expectedSizeBytes > _parallelStrongDeviceModelSizeThresholdBytes) {
    return false;
  }
  if (expectedSizeBytes > _parallelStrongDeviceModelSizeThresholdBytes) {
    return false;
  }
  if (measuredFirstTokenMs == null ||
      measuredDecodeMsPerToken == null ||
      measuredMemoryMb == null) {
    return false;
  }
  return measuredFirstTokenMs <= _parallelStrongDeviceFirstTokenThresholdMs &&
      measuredDecodeMsPerToken <=
          _parallelStrongDeviceDecodeMsPerTokenThreshold &&
      measuredMemoryMb <= _parallelStrongDeviceMemoryThresholdMb;
}

AiBackendType backgroundNoteBackendForSelection({
  required String modelId,
  required AiBackendType selectedBackend,
  bool? isAndroidPlatform,
  bool androidVulkanBf16ShadersEnabled = true,
  bool forceCpuOnAndroidHidden = false,
}) {
  final isAndroid = isAndroidPlatform ?? Platform.isAndroid;
  if (isAndroid && forceCpuOnAndroidHidden) {
    if (runtimeFamilyForModelId(modelId) == aiRuntimeFamilyLlamaCppGguf) {
      return AiBackendType.llamaCpu;
    }
    return selectedBackend;
  }
  if (isAndroid &&
      modelId == _gemma4ModelId &&
      selectedBackend == AiBackendType.llamaVulkan &&
      !androidVulkanBf16ShadersEnabled) {
    return AiBackendType.llamaCpu;
  }
  return selectedBackend;
}

List<AiBackendType> rankedNoteBackendsForSelection({
  required String modelId,
  required List<AiBackendType> rankedBackends,
  bool? isAndroidPlatform,
  bool androidVulkanBf16ShadersEnabled = true,
}) {
  final noteBackends = <AiBackendType>[];
  for (final backend in rankedBackends) {
    final noteBackend = backgroundNoteBackendForSelection(
      modelId: modelId,
      selectedBackend: backend,
      isAndroidPlatform: isAndroidPlatform,
      androidVulkanBf16ShadersEnabled: androidVulkanBf16ShadersEnabled,
    );
    if (!noteBackends.contains(noteBackend)) {
      noteBackends.add(noteBackend);
    }
  }
  if (runtimeFamilyForModelId(modelId) == aiRuntimeFamilyLlamaCppGguf &&
      !noteBackends.contains(AiBackendType.llamaCpu)) {
    noteBackends.add(AiBackendType.llamaCpu);
  }
  if (noteBackends.isEmpty) {
    noteBackends.add(defaultBackendForModelId(modelId));
  }
  return noteBackends;
}

AiBackendType noteRouteFallbackBackendForFailure({
  required String modelId,
  required AiBackendType failingBackend,
  required List<AiBackendType> rankedBackends,
  bool? isAndroidPlatform,
  bool androidVulkanBf16ShadersEnabled = true,
}) {
  final noteBackends = rankedNoteBackendsForSelection(
    modelId: modelId,
    rankedBackends: rankedBackends,
    isAndroidPlatform: isAndroidPlatform,
    androidVulkanBf16ShadersEnabled: androidVulkanBf16ShadersEnabled,
  );
  if (noteBackends.contains(AiBackendType.llamaCpu)) {
    return AiBackendType.llamaCpu;
  }
  return defaultBackendForModelId(modelId);
}

bool aiNoteFailureCountsAsRuntimeFailure(AiProcessResult result) {
  switch (result.stage) {
    case 'timeout':
    case 'cancelled':
    case 'bridge_init':
    case 'library_load':
    case 'model_load':
    case 'orchestrator':
    case 'runtime_manager':
    case 'process_note':
    case 'inference_exception':
      return true;
  }

  if (_looksLikeCompletedEmptyNoteFailure(result)) {
    return true;
  }

  final lowerError = (result.error ?? '').toLowerCase();
  return lowerError.contains('failed to decode prompt') &&
      (lowerError.contains('cancelled') ||
          lowerError.contains('canceled') ||
          lowerError.contains('abort'));
}

bool aiNoteRuntimeFailureCountIsDegraded(int count) {
  return count >= _noteRuntimeDegradedThreshold;
}

enum _AiRuntimeInstabilityKind {
  nativeSessionFailure,
  watchdogTimeout,
  hardCancel,
  emptyCompletedResult,
}

bool _looksLikeNativeSessionFailure(String lowerError) {
  return lowerError.contains('failed to create litert-lm session') ||
      lowerError.contains('failed to create session') ||
      lowerError.contains('session creation failed') ||
      lowerError.contains('failed to open session');
}

bool _looksLikeLiteRtEngineCreateFailureText(String lowerError) {
  return lowerError.contains('engine creation failed') ||
      lowerError.contains('failed to create litert-lm engine') ||
      lowerError.contains('litert-lm could not initialize');
}

bool _looksLikeSevereTimeoutFailure({
  required String lowerStage,
  required String lowerError,
}) {
  if (lowerStage != 'timeout') {
    return false;
  }
  return lowerError.contains('cancellation did not finish') ||
      lowerError.contains('did not stop cleanly');
}

bool _looksLikeCompletedEmptyNoteFailure(AiProcessResult result) {
  if (result.stage.trim().toLowerCase() != 'completed' || result.isSuccess) {
    return false;
  }
  if (_isRecoverableCompactActionExtractResult(result)) {
    return false;
  }
  final error = result.error?.trim();
  return error == null || error.isEmpty;
}

bool _isRecoverableCompactActionExtractResult(AiProcessResult result) {
  if (result.stage.trim().toLowerCase() != 'completed' || result.isSuccess) {
    return false;
  }
  final error = result.error?.trim();
  if (error != null && error.isNotEmpty) {
    return false;
  }
  if (result.suggestions.isEmpty) {
    return false;
  }
  return result.warnings.contains('compact_action_extract_result');
}

_AiRuntimeInstabilityKind? _runtimeInstabilityKindForFailure({
  String? stage,
  String? error,
  AiProcessResult? result,
}) {
  final lowerStage = (stage ?? '').trim().toLowerCase();
  final lowerError = (error ?? '').trim().toLowerCase();

  if (lowerStage == 'timeout' || lowerError.contains('watchdog timeout')) {
    return _AiRuntimeInstabilityKind.watchdogTimeout;
  }
  if (lowerStage == 'cancelled' ||
      lowerError.contains('cancelled') ||
      lowerError.contains('canceled') ||
      lowerError.contains('abort')) {
    return _AiRuntimeInstabilityKind.hardCancel;
  }
  if (_looksLikeNativeSessionFailure(lowerError)) {
    return _AiRuntimeInstabilityKind.nativeSessionFailure;
  }
  if (result != null && _looksLikeCompletedEmptyNoteFailure(result)) {
    return _AiRuntimeInstabilityKind.emptyCompletedResult;
  }
  return null;
}

final aiRuntimeManagerProvider = Provider<AiRuntimeManager>((ref) {
  final manager = AiRuntimeManager(
    repository: ref.watch(aiRuntimeRepositoryProvider),
    orchestrator: ref.watch(aiOrchestratorProvider),
    managedModelDownloader: ref.watch(aiManagedModelDownloaderProvider),
    androidManagedModelDownloadBridge:
        ref.watch(androidManagedModelDownloadBridgeProvider),
    thermalGuard: ref.watch(aiThermalGuardProvider),
    aiEnabledResolver: () => ref.read(aiWorkAllowedProvider),
    readThermalOverrideEnabled: () =>
        ref.read(aiThermalOverrideEnabledProvider),
  );
  ref.onDispose(manager.dispose);
  return manager;
});

final aiRuntimeModelsProvider =
    StreamProvider.autoDispose<List<AiManagedModel>>((ref) {
  return ref.watch(aiRuntimeRepositoryProvider).watchModels();
});

final aiRuntimeActiveModelProvider =
    StreamProvider.autoDispose<AiManagedModel?>((ref) {
  return ref.watch(aiRuntimeRepositoryProvider).watchActiveModel();
});

final currentAiModelLabelProvider = Provider<String>((ref) {
  return ref.watch(aiRuntimeActiveModelProvider).maybeWhen(
        data: (model) => model?.displayName ?? aiActiveModelLabel,
        orElse: () => aiActiveModelLabel,
      );
});

final aiRuntimeSelectionProvider =
    StreamProvider<AiRuntimeSelectionRecord?>((ref) async* {
  final activeModel = await ref.watch(aiRuntimeActiveModelProvider.future);
  if (activeModel == null) {
    yield null;
    return;
  }

  final repository = ref.watch(aiRuntimeRepositoryProvider);
  final manager = ref.watch(aiRuntimeManagerProvider);
  yield* repository.watchSelection(
    deviceKey: manager.deviceKey,
    modelId: activeModel.modelId,
  );
});

final aiRuntimeBackendUsageSnapshotProvider =
    FutureProvider.autoDispose<AiRuntimeBackendUsageSnapshot?>((ref) async {
  final activeModel = await ref.watch(aiRuntimeActiveModelProvider.future);
  if (activeModel == null) {
    return null;
  }
  final manager = ref.watch(aiRuntimeManagerProvider);
  return manager.currentBackendUsageSnapshot();
});

final aiNoteRoutePolicyProvider =
    StreamProvider.autoDispose<AiNoteRoutePolicyRecord?>((ref) async* {
  final activeModel = await ref.watch(aiRuntimeActiveModelProvider.future);
  if (activeModel == null) {
    yield null;
    return;
  }

  final repository = ref.watch(aiRuntimeRepositoryProvider);
  final manager = ref.watch(aiRuntimeManagerProvider);
  yield* repository.watchLatestNoteRoutePolicy(
    deviceKey: manager.deviceKey,
    modelId: activeModel.modelId,
  );
});

final aiRuntimeProfilesProvider =
    StreamProvider.autoDispose<List<AiRuntimeProfileRecord>>((ref) async* {
  final activeModel = await ref.watch(aiRuntimeActiveModelProvider.future);
  if (activeModel == null) {
    yield const <AiRuntimeProfileRecord>[];
    return;
  }

  final repository = ref.watch(aiRuntimeRepositoryProvider);
  final manager = ref.watch(aiRuntimeManagerProvider);
  yield* repository
      .watchProfiles(
        deviceKey: manager.deviceKey,
        modelId: activeModel.modelId,
      )
      .map(
        (rows) => rows
            .where(
              (row) =>
                  row.appRuntimeVersion == aiRuntimeCalibrationVersion &&
                  row.osVersion == manager.osVersion,
            )
            .toList(growable: false),
      );
});

final aiRuntimeAllProfilesProvider =
    StreamProvider.autoDispose<List<AiRuntimeProfileRecord>>((ref) async* {
  final activeModel = await ref.watch(aiRuntimeActiveModelProvider.future);
  if (activeModel == null) {
    yield const <AiRuntimeProfileRecord>[];
    return;
  }

  final repository = ref.watch(aiRuntimeRepositoryProvider);
  final manager = ref.watch(aiRuntimeManagerProvider);
  yield* repository.watchProfiles(
    deviceKey: manager.deviceKey,
    modelId: activeModel.modelId,
  );
});

final aiRuntimeBenchmarkSummaryProvider =
    Provider.autoDispose<AsyncValue<AiBenchmarkSummary>>((ref) {
  final selectionAsync = ref.watch(aiRuntimeSelectionProvider);
  final profilesAsync = ref.watch(aiRuntimeProfilesProvider);
  final allProfilesAsync = ref.watch(aiRuntimeAllProfilesProvider);
  final manager = ref.watch(aiRuntimeManagerProvider);

  if (selectionAsync.hasError) {
    return AsyncValue.error(
      selectionAsync.error!,
      selectionAsync.stackTrace ?? StackTrace.current,
    );
  }
  if (profilesAsync.hasError) {
    return AsyncValue.error(
      profilesAsync.error!,
      profilesAsync.stackTrace ?? StackTrace.current,
    );
  }
  if (allProfilesAsync.hasError) {
    return AsyncValue.error(
      allProfilesAsync.error!,
      allProfilesAsync.stackTrace ?? StackTrace.current,
    );
  }
  if (!selectionAsync.hasValue ||
      !profilesAsync.hasValue ||
      !allProfilesAsync.hasValue) {
    return const AsyncValue.loading();
  }

  return AsyncValue.data(
    buildAiBenchmarkSummary(
      selection: selectionAsync.valueOrNull,
      profiles: profilesAsync.requireValue,
      allProfiles: allProfilesAsync.requireValue,
      osVersion: manager.osVersion,
    ),
  );
});

final aiRuntimeEventsProvider =
    StreamProvider.autoDispose<List<AiRuntimeEventRecord>>((ref) async* {
  final activeModel = await ref.watch(aiRuntimeActiveModelProvider.future);
  if (activeModel == null) {
    yield const <AiRuntimeEventRecord>[];
    return;
  }

  final repository = ref.watch(aiRuntimeRepositoryProvider);
  final manager = ref.watch(aiRuntimeManagerProvider);
  yield* repository.watchEvents(
    deviceKey: manager.deviceKey,
    modelId: activeModel.modelId,
  );
});

final aiRuntimeExperimentalGemmaVulkanProvider =
    FutureProvider.autoDispose<bool>((ref) async {
  final activeModel = await ref.watch(aiRuntimeActiveModelProvider.future);
  if (activeModel == null) {
    return false;
  }
  return ref
      .watch(aiRuntimeManagerProvider)
      .isExperimentalGemmaVulkanEnabled(modelId: activeModel.modelId);
});

final aiRuntimeAndroidBackendPlanProvider =
    FutureProvider.autoDispose<AiAndroidBackendPlan?>((ref) async {
  if (!Platform.isAndroid) {
    return null;
  }
  return ref.watch(aiRuntimeManagerProvider).describeActiveAndroidBackendPlan();
});

final aiRuntimeVisionProbeProvider =
    StreamProvider.autoDispose<AiVisionProbeRecord?>((ref) async* {
  final activeModel = await ref.watch(aiRuntimeActiveModelProvider.future);
  if (activeModel == null) {
    yield null;
    return;
  }
  final selection = await ref.watch(aiRuntimeSelectionProvider.future);
  if (selection == null) {
    yield null;
    return;
  }
  final manager = ref.watch(aiRuntimeManagerProvider);
  final runtimeProfile = manager.visionProbeRuntimeProfileForSelection(
    activeModel: activeModel,
    selection: selection,
  );
  final selectedBackend = manager.visionProbeBackendForSelection(
    activeModel: activeModel,
    selection: selection,
  );
  if (runtimeProfile == null || selectedBackend == null) {
    yield null;
    return;
  }
  yield* ref.watch(aiRuntimeRepositoryProvider).watchLatestVisionProbe(
        deviceKey: manager.deviceKey,
        modelId: activeModel.modelId,
        runtimeCompatibilityVersion: activeModel.runtimeCompatibilityVersion,
        selectedBackend: selectedBackend,
        runtimeProfile: runtimeProfile,
      );
});

final aiRuntimeNoteVisionProbeProvider =
    StreamProvider.autoDispose<AiVisionProbeRecord?>((ref) async* {
  final activeModel = await ref.watch(aiRuntimeActiveModelProvider.future);
  if (activeModel == null) {
    yield null;
    return;
  }
  final selection = await ref.watch(aiRuntimeSelectionProvider.future);
  if (selection == null) {
    yield null;
    return;
  }
  final manager = ref.watch(aiRuntimeManagerProvider);
  final runtimeProfile = manager.noteVisionProbeRuntimeProfileForSelection(
    activeModel: activeModel,
    selection: selection,
  );
  final selectedBackend = manager.visionProbeBackendForSelection(
    activeModel: activeModel,
    selection: selection,
  );
  if (runtimeProfile == null || selectedBackend == null) {
    yield null;
    return;
  }
  yield* ref.watch(aiRuntimeRepositoryProvider).watchLatestNoteVisionProbe(
        deviceKey: manager.deviceKey,
        modelId: activeModel.modelId,
        runtimeCompatibilityVersion: activeModel.runtimeCompatibilityVersion,
        selectedBackend: selectedBackend,
        runtimeProfile: runtimeProfile,
      );
});

final aiRuntimeCapabilitiesProvider = Provider<AiRuntimeCapabilities>((ref) {
  final probeAsync = ref.watch(aiRuntimeVisionProbeProvider);
  final noteProbeAsync = ref.watch(aiRuntimeNoteVisionProbeProvider);
  return ref.watch(aiRuntimeManagerProvider).runtimeCapabilities(
        visionProbePassedOverride: probeAsync.valueOrNull?.passed,
        noteVisionProbePassedOverride: noteProbeAsync.valueOrNull?.passed,
      );
});

final aiRuntimeWorkStatusProvider =
    StreamProvider.autoDispose<AiWorkSchedulerStatus>((ref) {
  return ref.watch(aiRuntimeManagerProvider).watchWorkStatus();
});

typedef LoadAiRuntimeControl = Future<void> Function();
typedef UnloadAiRuntimeControl = Future<void> Function();
typedef SetAiRuntimeQueuePausedControl = Future<void> Function(bool paused);

final aiRuntimeControlStatusProvider =
    StreamProvider.autoDispose<AiRuntimeControlStatus>((ref) {
  return ref.watch(aiRuntimeManagerProvider).watchRuntimeControlStatus();
});

final loadAiRuntimeControlProvider = Provider<LoadAiRuntimeControl>((ref) {
  return ref.watch(aiRuntimeManagerProvider).loadRuntimeNow;
});

final unloadAiRuntimeControlProvider = Provider<UnloadAiRuntimeControl>((ref) {
  return ref.watch(aiRuntimeManagerProvider).unloadRuntimeNow;
});

final setAiRuntimeQueuePausedControlProvider =
    Provider<SetAiRuntimeQueuePausedControl>((ref) {
  return ref.watch(aiRuntimeManagerProvider).setBackgroundQueuePaused;
});

class AiRuntimeManager
    implements
        NoteInference,
        ChatInference,
        MultimodalChatInference,
        MultimodalNoteInference {
  AiRuntimeManager({
    required this.repository,
    required this.orchestrator,
    required AiManagedModelDownloader managedModelDownloader,
    AndroidManagedModelDownloadBridge? androidManagedModelDownloadBridge,
    AiThermalGuard? thermalGuard,
    AiRuntimeEngine? backgroundOrchestrator,
    Future<String?> Function(AiManagedModel model)? manualLocalModelDetector,
    Future<AiMultimodalRequest> Function()? visionProbeRequestBuilderOverride,
    Future<bool> Function(String filePath, int expectedSize)?
        modelFileMatcherOverride,
    ManagedModelArtifactVerifier? managedModelArtifactVerifier,
    Map<String, Object?>? nativeRuntimeInfoOverride,
    bool? isAndroidRuntimeOverride,
    bool? isIosRuntimeOverride,
    bool? trustAppManagedReadyPlaceholderFilesOverride,
    bool Function()? aiEnabledResolver,
    bool Function()? readThermalOverrideEnabled,
    Duration? noteIdleReleaseDelayOverride,
    Duration? startupMaintenanceInitialDelayOverride,
    Duration? startupMaintenancePollDelayOverride,
    Duration? startupMaintenanceInteractionQuietPeriodOverride,
    Duration? startupMaintenanceCalibrationQuietPeriodOverride,
    bool? autoScheduleStartupMaintenanceOverride,
  })  : _backgroundOrchestrator = backgroundOrchestrator,
        _managedModelDownloader = managedModelDownloader,
        _androidManagedModelDownloadBridge = androidManagedModelDownloadBridge,
        _thermalGuard = thermalGuard ??
            AiThermalGuard(
              service: _DefaultAiThermalGuardService(),
              policy: const AiThermalPolicy(),
            ),
        _aiEnabledResolver = aiEnabledResolver ?? (() => true),
        _readThermalOverrideEnabled =
            readThermalOverrideEnabled ?? (() => false),
        _manualLocalModelDetector = manualLocalModelDetector,
        _visionProbeRequestBuilder = visionProbeRequestBuilderOverride ??
            _buildDefaultVisionProbeRequest,
        _modelFileMatcherOverride = modelFileMatcherOverride,
        _managedModelArtifactVerifier = managedModelArtifactVerifier ??
            ManagedModelArtifactVerifier(
              onProgress: (modelId, bytes, totalBytes) {
                unawaited(AppDiagnosticsService.instance.logEvent(
                  scope: 'ai.runtime',
                  event: 'managed_model_verification_progress',
                  data: <String, Object?>{
                    'modelId': modelId,
                    'verifiedBytes': bytes,
                    'totalBytes': totalBytes,
                  },
                ));
              },
            ),
        _nativeRuntimeInfo = Map<String, Object?>.unmodifiable(
          nativeRuntimeInfoOverride ?? FfiBridge().nativeRuntimeInfo(),
        ),
        _isAndroidRuntime = isAndroidRuntimeOverride ?? Platform.isAndroid,
        _isIosRuntime = isIosRuntimeOverride ?? Platform.isIOS,
        _trustAppManagedReadyPlaceholderFiles =
            trustAppManagedReadyPlaceholderFilesOverride ??
                _isLikelyFlutterTestProcess,
        _noteIdleReleaseDelay =
            noteIdleReleaseDelayOverride ?? const Duration(seconds: 8),
        _startupMaintenanceInitialDelay =
            startupMaintenanceInitialDelayOverride ??
                _defaultStartupMaintenanceInitialDelay,
        _startupMaintenancePollDelay = startupMaintenancePollDelayOverride ??
            _defaultStartupMaintenancePollDelay,
        _startupMaintenanceInteractionQuietPeriod =
            startupMaintenanceInteractionQuietPeriodOverride ??
                _defaultStartupMaintenanceInteractionQuietPeriod,
        _startupMaintenanceCalibrationQuietPeriod =
            startupMaintenanceCalibrationQuietPeriodOverride ??
                _defaultStartupMaintenanceCalibrationQuietPeriod,
        _autoScheduleStartupMaintenance =
            autoScheduleStartupMaintenanceOverride ??
                !_isFlutterTestEnvironment;

  final AiRuntimeRepository repository;
  final AiRuntimeEngine orchestrator;
  AiRuntimeEngine? _backgroundOrchestrator;
  final AiManagedModelDownloader _managedModelDownloader;
  final AndroidManagedModelDownloadBridge? _androidManagedModelDownloadBridge;
  final AiThermalGuard _thermalGuard;
  final bool Function() _aiEnabledResolver;
  final bool Function() _readThermalOverrideEnabled;
  final Future<String?> Function(AiManagedModel model)?
      _manualLocalModelDetector;
  final Future<AiMultimodalRequest> Function() _visionProbeRequestBuilder;
  final Future<bool> Function(String filePath, int expectedSize)?
      _modelFileMatcherOverride;
  final ManagedModelArtifactVerifier _managedModelArtifactVerifier;
  final Map<String, Object?> _nativeRuntimeInfo;
  final bool _isAndroidRuntime;
  final bool _isIosRuntime;
  final bool _trustAppManagedReadyPlaceholderFiles;
  final Duration _noteIdleReleaseDelay;
  final Duration _startupMaintenanceInitialDelay;
  final Duration _startupMaintenancePollDelay;
  final Duration _startupMaintenanceInteractionQuietPeriod;
  final Duration _startupMaintenanceCalibrationQuietPeriod;
  final bool _autoScheduleStartupMaintenance;
  final AiWorkScheduler _workScheduler = AiWorkScheduler();
  final StreamController<AiRuntimeControlStatus>
      _runtimeControlStatusController =
      StreamController<AiRuntimeControlStatus>.broadcast();
  final Set<String> _activeManagedDownloadModelIds = <String>{};

  Future<void>? _initializeFuture;
  int? _initializeFutureGeneration;
  Future<void>? _calibrationFuture;
  Future<void>? _refreshInstalledModelStatesInFlight;
  final Map<String, Future<void>> _modelInstallOperations = {};
  Timer? _managedDownloadPollTimer;
  bool _isDisposed = false;
  int _runtimeJobGeneration = 0;
  Future<void> _manualRuntimeOperationTail = Future<void>.value();
  DateTime _lastUserInteractionAt = DateTime.now();
  int _activeInferenceCount = 0;
  int _activeBackgroundInferenceCount = 0;
  int _activeInteractiveInferenceCount = 0;
  int _activeNoteInferenceCount = 0;
  int _activeDetachedBackgroundEngineCount = 0;

  final Map<String, int> _loadFailureCounts = <String, int>{};
  final Map<String, int> _invalidOutputCounts = <String, int>{};
  final Map<String, int> _noteRuntimeFailureCounts = <String, int>{};
  final Map<String, _TemporaryBackendBlock> _temporaryBackendBlocks =
      <String, _TemporaryBackendBlock>{};
  final Map<String, bool> _experimentalGemmaVulkanEnabledCache =
      <String, bool>{};
  final Map<String, Set<AiBackendType>> _autoDisabledRiskyBackendsCache =
      <String, Set<AiBackendType>>{};
  _ScenarioNoteBackendLock? _scenarioNoteBackendLock;
  String? _activeScenarioRunId;
  String? _activeScenarioMode;
  AiRuntimeResidency _runtimeResidency = AiRuntimeResidency.unloaded;
  AiBackgroundPauseHandle? _manualBackgroundPauseHandle;
  String? _manualBackgroundPauseReason;
  int _consecutiveNativeSessionFailures = 0;
  int _consecutiveWatchdogTimeouts = 0;
  int _consecutiveHardCancels = 0;
  int _consecutiveEmptyCompletedResults = 0;
  DateTime? _runtimeRestUntil;
  String? _runtimeRestReason;
  bool _memoryPressureReleasePending = false;
  String? _memoryPressureReleaseReason;
  int _runtimeWarmCount = 0;
  int _runtimeRestEntryCount = 0;
  int _memoryPressureDeferredCount = 0;
  int _memoryPressureReleaseCount = 0;
  int _noteIdleReleaseCount = 0;
  bool _hiddenBackgroundDrainActive = false;
  String? _hiddenBackgroundDrainReason;
  Timer? _noteIdleReleaseTimer;
  int _noteIdleReleaseGeneration = 0;
  Future<void>? _startupMaintenanceFuture;
  Future<void>? _backgroundWarmFuture;
  int _aiModeGeneration = 0;
  final Set<String> _startupCalibrationRecoveryAttemptedModelIds = <String>{};

  late final String deviceKey = _buildDeviceKey();
  late final String osVersion = Platform.operatingSystemVersion;

  bool _isAiStartupWorkAllowed(int generation) =>
      _aiEnabledResolver() && generation == _aiModeGeneration;

  void _throwIfAiDisabled([
    String message = 'Local AI is disabled.',
  ]) {
    if (!_aiEnabledResolver()) {
      throw AiDisabledException(message);
    }
  }

  static const String _standardRuntimeProfile = 'standard';
  static const String _backgroundLowImpactRuntimeProfile =
      'background_low_impact';
  static const int _runtimeNativeFailureRestThreshold = 2;
  static const int _runtimeTimeoutRestThreshold = 2;
  static const int _runtimeHardCancelRestThreshold = 2;
  static const Duration _runtimeRestDuration = Duration(seconds: 10);
  static const Duration _temporaryBackendBlockDuration = Duration(minutes: 30);

  AppDiagnosticsService get _diagnostics => AppDiagnosticsService.instance;

  Stream<AiWorkSchedulerStatus> watchWorkStatus() {
    return _workScheduler.watchStatus();
  }

  Stream<AiRuntimeControlStatus> watchRuntimeControlStatus() async* {
    yield currentRuntimeControlStatus;
    yield* _runtimeControlStatusController.stream;
  }

  AiRuntimeControlStatus get currentRuntimeControlStatus => (() {
        _clearExpiredRuntimeRestIfNeeded();
        return AiRuntimeControlStatus(
          residency: _runtimeResidency,
          backgroundQueuePaused: _manualBackgroundPauseHandle != null,
          backgroundPauseReason: _manualBackgroundPauseReason,
          runtimeResting: _runtimeRestUntil != null,
          runtimeRestReason: _runtimeRestReason,
          runtimeRestUntil: _runtimeRestUntil,
        );
      })();

  Map<String, Object?> nativeRuntimeInfo() {
    return _nativeRuntimeInfo;
  }

  AiRuntimeCapabilities runtimeCapabilities({
    bool? visionProbePassedOverride,
    bool? noteVisionProbePassedOverride,
  }) {
    return deriveAiRuntimeCapabilities(
      _nativeRuntimeInfo,
      visionProbePassedOverride: visionProbePassedOverride,
      noteVisionProbePassedOverride: noteVisionProbePassedOverride,
    );
  }

  AiBackendType? visionProbeBackendForSelection({
    required AiManagedModel activeModel,
    required AiRuntimeSelectionRecord selection,
  }) {
    if (!_isLiteRtModelId(activeModel.modelId)) {
      return null;
    }
    return effectiveSelectedBackendForCurrentRuntime(
      modelId: activeModel.modelId,
      selection: selection,
      currentProfileCount: 0,
      nativeRuntimeInfo: _nativeRuntimeInfo,
    );
  }

  String? visionProbeRuntimeProfileForSelection({
    required AiManagedModel activeModel,
    required AiRuntimeSelectionRecord selection,
  }) {
    if (!_isLiteRtModelId(activeModel.modelId)) {
      return null;
    }
    return _buildRuntimeProfileForRequest(
      baseProfile: _standardRuntimeProfile,
      modelFileName: activeModel.modelFileName,
      selection: selection,
    );
  }

  String? noteVisionProbeRuntimeProfileForSelection({
    required AiManagedModel activeModel,
    required AiRuntimeSelectionRecord selection,
  }) {
    if (!_isLiteRtModelId(activeModel.modelId)) {
      return null;
    }
    return _buildRuntimeProfileForRequest(
      baseProfile: _backgroundLowImpactRuntimeProfile,
      modelFileName: activeModel.modelFileName,
      selection: selection,
    );
  }

  Map<String, Object?> currentPerformanceDiagnostics() {
    final schedulerStatus = _workScheduler.currentStatus;
    final busyReason = _activeInteractiveInferenceCount > 0
        ? 'interactive'
        : _activeNoteInferenceCount > 0
            ? 'note'
            : null;
    return <String, Object?>{
      'runtimeResidency': _runtimeResidency.name,
      'runtimeBusy': _activeInferenceCount > 0,
      'runtimeBusyReason': busyReason,
      'runtimeResting': _runtimeRestUntil != null,
      'runtimeWarmCount': _runtimeWarmCount,
      'runtimeRestEntryCount': _runtimeRestEntryCount,
      'memoryPressureDeferredCount': _memoryPressureDeferredCount,
      'memoryPressureReleaseCount': _memoryPressureReleaseCount,
      'noteIdleReleaseCount': _noteIdleReleaseCount,
      'scenarioRunActive': _activeScenarioRunId != null,
      'scenarioRunId': _activeScenarioRunId,
      'scenarioMode': _activeScenarioMode,
      'parallelSupported': schedulerStatus.parallelSupported,
      'pendingInteractiveWork': schedulerStatus.pendingInteractive,
      'pendingBackgroundWork': schedulerStatus.pendingBackground,
      'pendingMaintenanceWork': schedulerStatus.pendingMaintenance,
      'activeWorkTypes': schedulerStatus.activeWorkTypes
          .map((item) => item.name)
          .toList(growable: false),
      'benchmarkActive': schedulerStatus.activeWorkTypes.contains(
        AiWorkType.benchmark,
      ),
      'scenarioRouteLockActive': _scenarioNoteBackendLock != null,
      'scenarioRouteLockBackend': _scenarioNoteBackendLock?.backendType.value,
      'scenarioRouteLockReason': _scenarioNoteBackendLock?.reason,
      'activeInferenceCount': _activeInferenceCount,
      'activeBackgroundInferenceCount': _activeBackgroundInferenceCount,
      'activeInteractiveInferenceCount': _activeInteractiveInferenceCount,
      'activeNoteInferenceCount': _activeNoteInferenceCount,
      'activeDetachedBackgroundEngineCount':
          _activeDetachedBackgroundEngineCount,
      'usingBackgroundEngine': _activeDetachedBackgroundEngineCount > 0,
      'hiddenBackgroundDrainActive': _hiddenBackgroundDrainActive,
      'hiddenBackgroundDrainReason': _hiddenBackgroundDrainReason,
    };
  }

  Future<AiRuntimeVisionProbeResult> runVisionProbeForActiveModel() async {
    _throwIfAiDisabled();
    final activeModel = await repository.getActiveModel();
    if (activeModel == null) {
      throw StateError('No active AI model is selected.');
    }
    if (!_isLiteRtModelId(activeModel.modelId)) {
      throw StateError(
        'Vision check is available only for LiteRT-LM models in this build.',
      );
    }
    final selection = await _getOrCreateSelection(activeModel.modelId);
    final runtimeProfile = visionProbeRuntimeProfileForSelection(
      activeModel: activeModel,
      selection: selection,
    );
    final selectedBackend = visionProbeBackendForSelection(
      activeModel: activeModel,
      selection: selection,
    );
    if (runtimeProfile == null || selectedBackend == null) {
      throw StateError(
          'Vision check could not resolve the active LiteRT route.');
    }
    final selectedRuntimeExecutor = normalizeLiteRtRuntimeExecutor(
      selection.selectedRuntimeExecutor,
    );
    final request = await _visionProbeRequestBuilder();
    if (!request.hasImages) {
      throw StateError('Vision check requires at least one probe image.');
    }

    await repository.recordEvent(
      deviceKey: deviceKey,
      modelId: activeModel.modelId,
      backendType: selectedBackend,
      eventType: 'vision_probe_started',
      details: jsonEncode(<String, Object?>{
        'runtimeCompatibilityVersion': activeModel.runtimeCompatibilityVersion,
        'selectedBackend': selectedBackend.value,
        'selectedRuntimeExecutor': selectedRuntimeExecutor,
        'runtimeProfile': runtimeProfile,
      }),
    );
    unawaited(
      _diagnostics.logEvent(
        scope: 'ai.runtime',
        event: 'vision_probe_started',
        data: <String, Object?>{
          'modelId': activeModel.modelId,
          'selectedBackend': selectedBackend.value,
          'selectedRuntimeExecutor': selectedRuntimeExecutor,
          'runtimeProfile': runtimeProfile,
          'imageCount': request.images.length,
        },
      ),
    );

    final responseBuffer = StringBuffer();
    String? failureClass;
    String? failureReason;
    var passed = false;
    try {
      await _withDangerousOperationMarker<void>(
        operation: _runtimeVisionProbeOperation,
        data: <String, Object?>{
          'modelId': activeModel.modelId,
          'selectedBackend': selectedBackend.value,
          'selectedRuntimeExecutor': selectedRuntimeExecutor,
          'runtimeProfile': runtimeProfile,
          'imageCount': request.images.length,
        },
        run: () async {
          await for (final chunk in processMultimodalChatStream(
            request,
            modelFileName: activeModel.modelFileName,
            backendType: selectedBackend,
            runtimeProfileOverride: runtimeProfile,
          )) {
            responseBuffer.write(chunk);
          }
        },
      );
      final response = responseBuffer.toString().trim();
      if (response.isEmpty) {
        failureClass = 'empty_response';
        failureReason = 'Vision probe returned an empty reply.';
      } else if (_visionProbeReplyMatches(response)) {
        passed = true;
      } else {
        failureClass = 'answer_mismatch';
        failureReason = 'Vision probe reply did not match the expected answer.';
      }
    } catch (error, stackTrace) {
      failureClass = _classifyVisionProbeError('$error');
      failureReason = '$error';
      unawaited(
        _diagnostics.logError(
          scope: 'ai.runtime',
          event: 'vision_probe_failed',
          error: error,
          stackTrace: stackTrace,
          data: <String, Object?>{
            'modelId': activeModel.modelId,
            'selectedBackend': selectedBackend.value,
            'selectedRuntimeExecutor': selectedRuntimeExecutor,
            'runtimeProfile': runtimeProfile,
          },
        ),
      );
    }

    final responsePreview = _truncateVisionProbeResponse(
      responseBuffer.toString(),
    );
    await repository.recordEvent(
      deviceKey: deviceKey,
      modelId: activeModel.modelId,
      backendType: selectedBackend,
      eventType: passed ? 'vision_probe_passed' : 'vision_probe_failed',
      details: jsonEncode(<String, Object?>{
        'runtimeCompatibilityVersion': activeModel.runtimeCompatibilityVersion,
        'selectedBackend': selectedBackend.value,
        'selectedRuntimeExecutor': selectedRuntimeExecutor,
        'runtimeProfile': runtimeProfile,
        'passed': passed,
        'failureClass': failureClass,
        'responsePreview': responsePreview,
      }),
      failureReason: failureReason,
    );
    unawaited(
      _diagnostics.logEvent(
        scope: 'ai.runtime',
        event: passed ? 'vision_probe_passed' : 'vision_probe_failed',
        data: <String, Object?>{
          'modelId': activeModel.modelId,
          'selectedBackend': selectedBackend.value,
          'selectedRuntimeExecutor': selectedRuntimeExecutor,
          'runtimeProfile': runtimeProfile,
          'passed': passed,
          'failureClass': failureClass,
          'responsePreview': responsePreview,
        },
      ),
    );

    return AiRuntimeVisionProbeResult(
      passed: passed,
      runtimeProfile: runtimeProfile,
      selectedBackend: selectedBackend,
      selectedRuntimeExecutor: selectedRuntimeExecutor,
      failureClass: failureClass,
      failureReason: failureReason,
      responsePreview: responsePreview,
    );
  }

  Future<AiRuntimeVisionProbeResult> runNoteVisionProbeForActiveModel() async {
    _throwIfAiDisabled();
    final activeModel = await repository.getActiveModel();
    if (activeModel == null) {
      throw StateError('No active AI model is selected.');
    }
    if (!_isLiteRtModelId(activeModel.modelId)) {
      throw StateError(
        'Note image check is available only for LiteRT-LM models in this build.',
      );
    }
    final selection = await _getOrCreateSelection(activeModel.modelId);
    final runtimeProfile = noteVisionProbeRuntimeProfileForSelection(
      activeModel: activeModel,
      selection: selection,
    );
    final selectedBackend = visionProbeBackendForSelection(
      activeModel: activeModel,
      selection: selection,
    );
    if (runtimeProfile == null || selectedBackend == null) {
      throw StateError(
        'Note image check could not resolve the active LiteRT route.',
      );
    }
    final selectedRuntimeExecutor = normalizeLiteRtRuntimeExecutor(
      selection.selectedRuntimeExecutor,
    );
    final request = await _visionProbeRequestBuilder();
    if (!request.hasImages) {
      throw StateError('Note image check requires at least one probe image.');
    }
    final multimodalRequest = AiMultimodalRequest(
      textPayload: _buildNoteVisionProbePayload(),
      images: request.images,
    );

    await repository.recordEvent(
      deviceKey: deviceKey,
      modelId: activeModel.modelId,
      backendType: selectedBackend,
      eventType: 'note_vision_probe_started',
      details: jsonEncode(<String, Object?>{
        'runtimeCompatibilityVersion': activeModel.runtimeCompatibilityVersion,
        'selectedBackend': selectedBackend.value,
        'selectedRuntimeExecutor': selectedRuntimeExecutor,
        'runtimeProfile': runtimeProfile,
      }),
    );
    unawaited(
      _diagnostics.logEvent(
        scope: 'ai.runtime',
        event: 'note_vision_probe_started',
        data: <String, Object?>{
          'modelId': activeModel.modelId,
          'selectedBackend': selectedBackend.value,
          'selectedRuntimeExecutor': selectedRuntimeExecutor,
          'runtimeProfile': runtimeProfile,
          'imageCount': multimodalRequest.images.length,
        },
      ),
    );

    AiProcessResult? result;
    String? failureClass;
    String? failureReason;
    var passed = false;
    try {
      result = await _withDangerousOperationMarker<AiProcessResult>(
        operation: _runtimeNoteVisionProbeOperation,
        data: <String, Object?>{
          'modelId': activeModel.modelId,
          'selectedBackend': selectedBackend.value,
          'selectedRuntimeExecutor': selectedRuntimeExecutor,
          'runtimeProfile': runtimeProfile,
          'imageCount': multimodalRequest.images.length,
        },
        run: () => processMultimodalNote(
          multimodalRequest,
          modelFileName: activeModel.modelFileName,
          backendType: selectedBackend,
          runtimeProfileOverride: runtimeProfile,
        ),
      );
      if (!result.isSuccess) {
        failureClass = _classifyNoteVisionProbeFailure(result);
        failureReason = result.error ??
            'Note image check did not return a valid note result.';
      } else if (_noteVisionProbeReplyMatches(result.refinedText ?? '')) {
        passed = true;
      } else {
        failureClass = 'answer_mismatch';
        failureReason =
            'Note image check returned a valid note result, but it did not reflect the expected visual content.';
      }
    } catch (error, stackTrace) {
      failureClass = _classifyVisionProbeError('$error');
      failureReason = '$error';
      unawaited(
        _diagnostics.logError(
          scope: 'ai.runtime',
          event: 'note_vision_probe_failed',
          error: error,
          stackTrace: stackTrace,
          data: <String, Object?>{
            'modelId': activeModel.modelId,
            'selectedBackend': selectedBackend.value,
            'selectedRuntimeExecutor': selectedRuntimeExecutor,
            'runtimeProfile': runtimeProfile,
          },
        ),
      );
    }

    final responsePreview = _truncateVisionProbeResponse(
      result?.refinedText ?? result?.rawResponse ?? '',
    );
    await repository.recordEvent(
      deviceKey: deviceKey,
      modelId: activeModel.modelId,
      backendType: selectedBackend,
      eventType:
          passed ? 'note_vision_probe_passed' : 'note_vision_probe_failed',
      details: jsonEncode(<String, Object?>{
        'runtimeCompatibilityVersion': activeModel.runtimeCompatibilityVersion,
        'selectedBackend': selectedBackend.value,
        'selectedRuntimeExecutor': selectedRuntimeExecutor,
        'runtimeProfile': runtimeProfile,
        'passed': passed,
        'failureClass': failureClass,
        'responsePreview': responsePreview,
      }),
      failureReason: failureReason,
    );
    unawaited(
      _diagnostics.logEvent(
        scope: 'ai.runtime',
        event: passed ? 'note_vision_probe_passed' : 'note_vision_probe_failed',
        data: <String, Object?>{
          'modelId': activeModel.modelId,
          'selectedBackend': selectedBackend.value,
          'selectedRuntimeExecutor': selectedRuntimeExecutor,
          'runtimeProfile': runtimeProfile,
          'passed': passed,
          'failureClass': failureClass,
          'responsePreview': responsePreview,
        },
      ),
    );

    return AiRuntimeVisionProbeResult(
      passed: passed,
      runtimeProfile: runtimeProfile,
      selectedBackend: selectedBackend,
      selectedRuntimeExecutor: selectedRuntimeExecutor,
      failureClass: failureClass,
      failureReason: failureReason,
      responsePreview: responsePreview,
    );
  }

  AiBackgroundPauseHandle pauseBackgroundRefinement(String reason) {
    return _workScheduler.pauseBackground(reason);
  }

  Future<void> setBackgroundQueuePaused(bool paused) {
    return paused ? pauseQueueAfterCurrent() : resumeBackgroundQueue();
  }

  Future<void> pauseQueueAfterCurrent() async {
    if (_manualBackgroundPauseHandle != null) {
      return;
    }
    _manualBackgroundPauseReason =
        'Background AI is paused until you resume it from AI Inbox or AI Settings.';
    _manualBackgroundPauseHandle = pauseBackgroundRefinement(
      _manualBackgroundPauseReason!,
    );
    _emitRuntimeControlStatus();
    unawaited(
      AppDiagnosticsService.instance.logEvent(
        scope: 'ai.runtime',
        event: 'manual_queue_pause_enabled',
        data: <String, Object?>{
          'reason': _manualBackgroundPauseReason,
        },
      ),
    );
  }

  Future<void> resumeBackgroundQueue() async {
    final pauseHandle = _manualBackgroundPauseHandle;
    if (pauseHandle == null) {
      return;
    }
    pauseHandle.release();
    _manualBackgroundPauseHandle = null;
    _manualBackgroundPauseReason = null;
    _emitRuntimeControlStatus();
    unawaited(
      AppDiagnosticsService.instance.logEvent(
        scope: 'ai.runtime',
        event: 'manual_queue_pause_disabled',
      ),
    );
  }

  Future<void> loadRuntimeNow() {
    _throwIfAiDisabled();
    _cancelNoteIdleReleaseTimer();
    return _runManualRuntimeOperation(
      actionLabel: 'load AI',
      reason:
          'AI runtime load is running. Background note refinement is paused temporarily.',
      dangerousOperation: _runtimeLoadOperation,
      operation: (_) async {
        _setRuntimeResidency(AiRuntimeResidency.loading);
        final activeModel = await _ensureActiveModelInstalled();
        final selection = await _getOrCreateSelection(activeModel.modelId);
        final selectedBackend = _repairBackendForModelId(
          activeModel.modelId,
          AiBackendType.fromValue(selection.selectedBackend),
        );
        await _ensureThermalAllowed(
          workKind: AiThermalWorkKind.compatibilityCheck,
          wantsGpu: _selectedBackendWantsGpu(
            backendType: selectedBackend,
            selection: selection,
          ),
        );
        await _updateParallelSupport(activeModel, selectedBackend);
        final warmed = await _warmBackend(
          modelFileName: activeModel.modelFileName,
          backendType: selectedBackend,
        );
        if (!warmed) {
          _setRuntimeResidency(AiRuntimeResidency.unloaded);
          throw StateError('Failed to load the current AI runtime.');
        }
      },
    );
  }

  Future<void> unloadRuntimeNow() {
    _cancelNoteIdleReleaseTimer();
    return _runManualRuntimeOperation(
      actionLabel: 'unload AI',
      allowWhileAiDisabled: true,
      allowWhileRuntimeResting: true,
      reason:
          'AI runtime unload is running. Background note refinement is paused temporarily.',
      dangerousOperation: _runtimeUnloadOperation,
      operation: (_) async {
        _setRuntimeResidency(AiRuntimeResidency.unloading);
        await _unloadAllRuntimeModels();
      },
    );
  }

  Future<AiThermalDecision> _ensureThermalAllowed({
    required AiThermalWorkKind workKind,
    required bool wantsGpu,
  }) async {
    final decision = await _thermalGuard.getDecision(
      workKind: workKind,
      wantsGpu: wantsGpu,
      overrideEnabled: _readThermalOverrideEnabled(),
    );
    _logThermalDecision(workKind: workKind, decision: decision);
    if (!decision.allowed) {
      if (decision.cancelActive) {
        FfiBridge.requestActiveInferenceCancel();
      }
      if (decision.unloadModel) {
        await _unloadAllRuntimeModels();
      }
      throw AiThermalBlockedException(
        message: decision.reason,
        blockedUntil: _thermalGuard.currentState.blockedUntil,
        level: _thermalGuard.currentState.snapshot.level,
      );
    }
    return decision;
  }

  void _logThermalDecision({
    required AiThermalWorkKind workKind,
    required AiThermalDecision decision,
  }) {
    final state = _thermalGuard.currentState;
    unawaited(
      AppDiagnosticsService.instance.logEvent(
        scope: 'ai.runtime',
        event: 'thermal_guard_decision',
        data: <String, Object?>{
          'workKind': workKind.name,
          'guardLevel': state.snapshot.level.name,
          'thermalStatus': state.snapshot.thermalStatus,
          'thermalStatusName': state.snapshot.thermalStatusName,
          'batteryTempC': state.snapshot.batteryTempC,
          'batteryLevel': state.snapshot.batteryLevel,
          'charging': state.snapshot.charging,
          'allowed': decision.allowed,
          'forceCpu': decision.forceCpu,
          'pauseBackground': decision.pauseBackground,
          'cancelActive': decision.cancelActive,
          'unloadModel': decision.unloadModel,
          'reason': decision.reason,
          'blockedUntil': state.blockedUntil?.toIso8601String(),
        },
      ),
    );
  }

  void _emitRuntimeControlStatus() {
    if (_runtimeControlStatusController.isClosed) {
      return;
    }
    _runtimeControlStatusController.add(currentRuntimeControlStatus);
  }

  void _setRuntimeResidency(AiRuntimeResidency residency) {
    if (_runtimeResidency == residency) {
      return;
    }
    _runtimeResidency = residency;
    _emitRuntimeControlStatus();
  }

  bool _wantsGpuForRoute(
    _AiRuntimeRoute route,
    String runtimeProfileOverride,
  ) {
    if (route.backendType == AiBackendType.androidLiteRtLm) {
      return liteRtRuntimeExecutorFromProfile(
            backendType: route.backendType,
            runtimeProfile: runtimeProfileOverride,
          ) !=
          'cpu';
    }
    return route.backendType == AiBackendType.llamaVulkan ||
        route.backendType == AiBackendType.androidQnnNpu;
  }

  bool _selectedBackendWantsGpu({
    required AiBackendType backendType,
    required AiRuntimeSelectionRecord? selection,
  }) {
    if (backendType == AiBackendType.androidLiteRtLm) {
      return normalizeLiteRtRuntimeExecutor(
              selection?.selectedRuntimeExecutor) !=
          'cpu';
    }
    return backendType == AiBackendType.llamaVulkan ||
        backendType == AiBackendType.androidQnnNpu;
  }

  _AiRuntimeRoute _forceCpuRouteForThermal(_AiRuntimeRoute route) {
    if (route.backendType == AiBackendType.androidLiteRtLm ||
        route.backendType == AiBackendType.llamaCpu) {
      return route;
    }
    return _AiRuntimeRoute(
      modelId: route.modelId,
      modelDisplayName: route.modelDisplayName,
      modelFileName: route.modelFileName,
      backendType: AiBackendType.llamaCpu,
      sessionKey: '${route.modelId}:${AiBackendType.llamaCpu.value}:thermal',
    );
  }

  String _forceCpuRuntimeProfileForThermal(
    String runtimeProfile,
    _AiRuntimeRoute route,
  ) {
    if (route.backendType != AiBackendType.androidLiteRtLm) {
      return runtimeProfile;
    }
    return overrideLiteRtExecutorInRuntimeProfile(
      runtimeProfile,
      AiLiteRtExecutorPreference.cpu,
    );
  }

  int _bumpRuntimeJobGeneration() {
    _runtimeJobGeneration += 1;
    return _runtimeJobGeneration;
  }

  bool _isRuntimeJobStale(int generation) {
    return generation != _runtimeJobGeneration;
  }

  Future<T> _runManualRuntimeOperation<T>({
    required String reason,
    required Future<T> Function(int generation) operation,
    AiThermalWorkKind? thermalWorkKind,
    bool wantsGpu = false,
    String? dangerousOperation,
    String? actionLabel,
    bool allowWhileAiDisabled = false,
    bool allowWhileRuntimeResting = false,
  }) async {
    final previousOperation = _manualRuntimeOperationTail;
    final tailCompleter = Completer<void>();
    _manualRuntimeOperationTail = tailCompleter.future;
    AiBackgroundPauseHandle? pauseHandle;

    try {
      await previousOperation.catchError((_) {
        // A previous manual runtime operation already reported its own failure.
      });

      if (dangerousOperation != null) {
        _throwIfDangerousOperationBlockedForSession(dangerousOperation);
      }
      if (!allowWhileAiDisabled) {
        _throwIfAiDisabled();
      }
      await initialize();
      _throwIfHiddenBackgroundDrainActive(actionLabel ?? 'this AI action');
      if (!allowWhileRuntimeResting) {
        _throwIfRuntimeResting(actionLabel ?? 'this AI action');
      }
      if (thermalWorkKind != null) {
        await _ensureThermalAllowed(
          workKind: thermalWorkKind,
          wantsGpu: wantsGpu,
        );
      }
      pauseHandle = pauseBackgroundRefinement(reason);
      final generation = _bumpRuntimeJobGeneration();
      await requestBackgroundRefinementYield(reason);
      FfiBridge.requestActiveInferenceCancel();
      final inFlightCalibration = _calibrationFuture;
      return await _withDangerousOperationMarker(
        operation: dangerousOperation,
        data: <String, Object?>{
          'reason': reason,
          if (thermalWorkKind != null) 'thermalWorkKind': thermalWorkKind.name,
          'wantsGpu': wantsGpu,
        },
        run: () async {
          await _runMaintenance(AiWorkType.warmup, _unloadAllRuntimeModels);
          if (inFlightCalibration != null) {
            try {
              await inFlightCalibration;
            } catch (_) {
              // The new manual operation is authoritative. Ignore the stale run.
            }
          }
          return await operation(generation);
        },
      );
    } finally {
      pauseHandle?.release();
      if (!tailCompleter.isCompleted) {
        tailCompleter.complete();
      }
    }
  }

  Future<bool> requestBackgroundRefinementYield(String reason) async {
    if (_activeBackgroundInferenceCount <= 0) {
      return false;
    }
    if (_activeInteractiveInferenceCount > 0) {
      unawaited(
        AppDiagnosticsService.instance.logEvent(
          scope: 'ai.runtime',
          event: 'background_yield_skipped',
          data: <String, Object?>{
            'reason': reason,
            'activeInteractive': _activeInteractiveInferenceCount,
            'activeBackground': _activeBackgroundInferenceCount,
          },
        ),
      );
      return false;
    }
    final cancelRequested = FfiBridge.requestActiveInferenceCancel();
    unawaited(
      AppDiagnosticsService.instance.logEvent(
        scope: 'ai.runtime',
        event: 'background_yield_requested',
        data: <String, Object?>{
          'reason': reason,
          'cancelRequested': cancelRequested,
          'activeBackground': _activeBackgroundInferenceCount,
        },
      ),
    );
    return cancelRequested;
  }

  Future<void> setHiddenBackgroundDrainActive(
      bool active, String reason) async {
    final normalizedReason = reason.trim().isEmpty ? 'app_hidden' : reason;
    final nextReason = active ? normalizedReason : null;
    final changed = _hiddenBackgroundDrainActive != active ||
        _hiddenBackgroundDrainReason != nextReason;
    _hiddenBackgroundDrainActive = active;
    _hiddenBackgroundDrainReason = nextReason;
    if (!changed) {
      return;
    }
    unawaited(
      AppDiagnosticsService.instance.logEvent(
        scope: 'ai.runtime',
        event: active
            ? 'hidden_background_drain_enabled'
            : 'hidden_background_drain_disabled',
        data: <String, Object?>{
          'reason': active ? normalizedReason : reason,
          'activeInteractive': _activeInteractiveInferenceCount,
          'activeBackground': _activeBackgroundInferenceCount,
        },
      ),
    );
  }

  Future<void> releaseBackgroundResources(String reason) async {
    if (_activeBackgroundInferenceCount > 0) {
      unawaited(
        AppDiagnosticsService.instance.logEvent(
          scope: 'ai.runtime',
          event: 'background_runtime_release_deferred',
          data: <String, Object?>{
            'reason': reason,
            'activeInteractive': _activeInteractiveInferenceCount,
            'activeBackground': _activeBackgroundInferenceCount,
          },
        ),
      );
      return;
    }
    await _unloadAllRuntimeModels();
    unawaited(
      AppDiagnosticsService.instance.logEvent(
        scope: 'ai.runtime',
        event: 'background_runtime_released',
        data: <String, Object?>{
          'reason': reason,
          'activeInteractive': _activeInteractiveInferenceCount,
          'activeBackground': _activeBackgroundInferenceCount,
        },
      ),
    );
  }

  Future<void> handleMemoryPressure(String reason) async {
    if (_activeInferenceCount > 0) {
      _memoryPressureReleasePending = true;
      _memoryPressureReleaseReason = reason;
      _memoryPressureDeferredCount++;
      unawaited(
        AppDiagnosticsService.instance.logEvent(
          scope: 'ai.runtime',
          event: 'memory_pressure_release_deferred',
          data: <String, Object?>{
            'reason': reason,
            'activeInteractive': _activeInteractiveInferenceCount,
            'activeBackground': _activeBackgroundInferenceCount,
          },
        ),
      );
      return;
    }
    await _releaseForMemoryPressure(reason);
  }

  Future<void> _flushDeferredMemoryPressureReleaseIfIdle() async {
    if (!_memoryPressureReleasePending || _activeInferenceCount > 0) {
      return;
    }
    final reason =
        _memoryPressureReleaseReason ?? 'memory_pressure_release_deferred';
    _memoryPressureReleasePending = false;
    _memoryPressureReleaseReason = null;
    await _releaseForMemoryPressure(reason);
  }

  Future<void> _releaseForMemoryPressure(String reason) async {
    _cancelNoteIdleReleaseTimer();
    _memoryPressureReleaseCount++;
    await _unloadAllRuntimeModels();
    unawaited(
      AppDiagnosticsService.instance.logEvent(
        scope: 'ai.runtime',
        event: 'memory_pressure_runtime_released',
        data: <String, Object?>{
          'reason': reason,
          'activeInteractive': _activeInteractiveInferenceCount,
          'activeBackground': _activeBackgroundInferenceCount,
        },
      ),
    );
  }

  Future<bool> invalidateAiStartupWorkForDisabledMode() async {
    _aiModeGeneration += 1;
    _bumpRuntimeJobGeneration();
    _cancelNoteIdleReleaseTimer();
    FfiBridge.requestActiveInferenceCancel();
    unawaited(
      _diagnostics.logEvent(
        scope: 'ai.runtime',
        event: 'startup_work_invalidated',
        data: const <String, Object?>{
          'reason': 'ai_disabled',
        },
      ),
    );
    final staleWork = <Future<void>>[
      if (_startupMaintenanceFuture != null) _startupMaintenanceFuture!,
      if (_calibrationFuture != null) _calibrationFuture!,
      if (_backgroundWarmFuture != null) _backgroundWarmFuture!,
    ];
    if (staleWork.isEmpty) {
      return true;
    }
    try {
      await Future.wait(staleWork).timeout(const Duration(seconds: 8));
      return true;
    } on TimeoutException {
      await _diagnostics.logEvent(
        scope: 'ai.runtime',
        event: 'stale_work_settle_timeout',
        data: const <String, Object?>{
          'errorCode': 'runtime_settle_timeout',
        },
      );
      return false;
    } catch (_) {
      await _diagnostics.logEvent(
        scope: 'ai.runtime',
        event: 'stale_work_settle_failed',
        data: const <String, Object?>{
          'errorCode': 'runtime_settle_failed',
        },
      );
      return false;
    }
  }

  Future<void> initialize() {
    if (!_aiEnabledResolver()) {
      unawaited(
        AppDiagnosticsService.instance.logEvent(
          scope: 'ai.runtime',
          event: 'initialize_skipped',
          data: const <String, Object?>{
            'reason': 'ai_disabled',
          },
        ),
      );
      return Future<void>.value();
    }
    final generation = _aiModeGeneration;
    final current = _initializeFuture;
    if (current != null && _initializeFutureGeneration == generation) {
      return current;
    }

    late final Future<void> initializing;
    initializing = _initializeInternal(generation).catchError((
      Object error,
      StackTrace stackTrace,
    ) {
      if (identical(_initializeFuture, initializing)) {
        _initializeFuture = null;
        _initializeFutureGeneration = null;
      }
      Error.throwWithStackTrace(error, stackTrace);
    });
    _initializeFuture = initializing;
    _initializeFutureGeneration = generation;
    return initializing;
  }

  void recordUserInteraction({required String reason}) {
    _lastUserInteractionAt = DateTime.now();
    if (_hiddenBackgroundDrainActive &&
        _hiddenBackgroundDrainReason == 'app_hidden') {
      unawaited(
        setHiddenBackgroundDrainActive(false, 'foreground:$reason'),
      );
    }
    unawaited(
      _diagnostics.logEvent(
        scope: 'ai.runtime',
        event: 'interaction_gate_refreshed',
        data: <String, Object?>{
          'reason': reason,
          'quietPeriodMs':
              _startupMaintenanceInteractionQuietPeriod.inMilliseconds,
        },
      ),
    );
  }

  Future<String> getActiveModelFileName() async {
    _throwIfAiDisabled();
    await initialize();
    final activeModel = await _ensureActiveModelInstalled();
    return activeModel.modelFileName;
  }

  Future<AiBackendType?> currentNoteBackendForDiagnostics() async {
    try {
      final snapshot = await currentBackendUsageSnapshot();
      return snapshot.effectiveNoteBackend;
    } catch (_) {
      return null;
    }
  }

  Future<AiRuntimeBackendUsageSnapshot> currentBackendUsageSnapshot() async {
    _throwIfAiDisabled();
    await initialize();
    final activeModel = await _ensureActiveModelInstalled();
    final selection = await _getOrCreateSelection(activeModel.modelId);
    final rankedBackends = _decodeRankedBackends(selection.rankedBackendsJson);
    final selectedRoute = await _resolveRoute();
    final baseRoute = _routeForWork(AiWorkType.noteRefine, selectedRoute);
    final route = await _applyNoteRoutingPolicies(baseRoute);
    return AiRuntimeBackendUsageSnapshot(
      modelId: activeModel.modelId,
      modelDisplayName: activeModel.displayName,
      selectedBackend: _decodePersistedBackendOrCpu(
        selection.selectedBackend,
        modelId: activeModel.modelId,
        event: 'invalid_selected_backend_value',
      ),
      manualOverrideBackend: selection.manualOverrideBackend == null
          ? null
          : _decodePersistedBackendOrNull(
              selection.manualOverrideBackend!,
              modelId: activeModel.modelId,
              event: 'invalid_manual_override_backend_value',
            ),
      effectiveNoteBackend: route.backendType,
      rankedBackends: rankedBackends,
      selectionReason:
          selection.lastFallbackReason ?? selection.selectionReason,
    );
  }

  Future<T> withScenarioNoteBackendLock<T>({
    required AiBackendType backendType,
    required String reason,
    required Future<T> Function() run,
  }) async {
    final previousLock = _scenarioNoteBackendLock;
    await _setScenarioNoteBackendLock(
      backendType: backendType,
      reason: reason,
      source: 'scenario_run_start',
    );
    try {
      return await run();
    } finally {
      _scenarioNoteBackendLock = previousLock;
      unawaited(
        AppDiagnosticsService.instance.logEvent(
          scope: 'ai.runtime',
          event: 'scenario_note_route_lock_released',
          data: <String, Object?>{
            'restoredBackend': previousLock?.backendType.value,
            'restoredReason': previousLock?.reason,
            'releasedBackend': backendType.value,
          },
        ),
      );
    }
  }

  Future<void> updateScenarioNoteBackendLock(
    AiBackendType backendType, {
    required String reason,
  }) {
    return _setScenarioNoteBackendLock(
      backendType: backendType,
      reason: reason,
      source: 'scenario_run_update',
    );
  }

  void setScenarioRunDiagnosticsContext({
    String? runId,
    String? mode,
  }) {
    _activeScenarioRunId = runId;
    _activeScenarioMode = mode;
  }

  Future<void> installModel(
    String modelId, {
    bool allowMetered = false,
  }) async {
    _throwIfAiDisabled();
    return _runModelInstallOperation(
      modelId,
      () => _installModel(modelId, allowMetered: allowMetered),
    );
  }

  Future<void> _runModelInstallOperation(
    String modelId,
    Future<void> Function() run,
  ) async {
    // Admission and polling share ownership before either can mutate model files.
    while (_modelInstallOperations[modelId] != null) {
      await _modelInstallOperations[modelId];
    }
    final operation = run();
    _modelInstallOperations[modelId] = operation;
    try {
      await operation;
    } finally {
      if (identical(_modelInstallOperations[modelId], operation)) {
        _modelInstallOperations.remove(modelId);
      }
    }
  }

  Future<void> _installModel(
    String modelId, {
    required bool allowMetered,
  }) async {
    _throwIfAiDisabled();
    await repository.ensureBundledModelsSeeded();
    var model = await repository.getModelById(modelId);
    if (model == null) {
      throw ArgumentError.value(modelId, 'modelId', 'Unknown AI model.');
    }
    await _ensureModelSupportedByCurrentRuntime(model);
    if (model.installSource == AiModelInstallSource.appManagedDownload) {
      await _refreshManualLocalModels();
      await _refreshDownloadedManagedModel(model);
      await _reconcilePreferredActiveModel();
    } else {
      await refreshInstalledModelStates();
    }
    model = await repository.getModelById(modelId) ?? model;
    if (await _hasPreparedLocalCopy(model)) {
      return;
    }
    if (model.installSource == AiModelInstallSource.appManagedDownload &&
        AiModelInstallState.isBusy(model.installState)) {
      return;
    }
    if (model.installSource == AiModelInstallSource.appManagedDownload &&
        _shouldUseAndroidManagedDownloadBridge) {
      await _startManagedModelDownload(
        model,
        retryAttempt: 0,
        allowMetered: allowMetered,
      );
      return;
    }
    await _prepareModelLocalCopy(
      model,
      updateInstallState: !model.isPreinstalled,
    );
  }

  Future<void> refreshInstalledModelStates() async {
    final inFlight = _refreshInstalledModelStatesInFlight;
    if (inFlight != null) {
      await inFlight;
      return;
    }

    final refreshFuture = _aiEnabledResolver()
        ? _runRefreshInstalledModelStates()
        : _runReconcileActiveManagedDownloadsWhileDisabled();
    _refreshInstalledModelStatesInFlight = refreshFuture;
    try {
      await refreshFuture;
    } finally {
      if (identical(_refreshInstalledModelStatesInFlight, refreshFuture)) {
        _refreshInstalledModelStatesInFlight = null;
      }
    }
  }

  Future<void> reconcileActiveManagedDownloadsWhileDisabled() =>
      refreshInstalledModelStates();

  Future<void> _runReconcileActiveManagedDownloadsWhileDisabled() async {
    if (!_shouldUseAndroidManagedDownloadBridge) {
      _managedDownloadPollTimer?.cancel();
      _managedDownloadPollTimer = null;
      return;
    }
    final models = await repository.getModels();
    final activeDownloads = models
        .where(
          (model) =>
              model.installSource == AiModelInstallSource.appManagedDownload &&
              (model.downloadTaskId != null ||
                  (model.installState == AiModelInstallState.verifying &&
                      model.downloadStagingPath != null)) &&
              AiModelInstallState.isBusy(model.installState),
        )
        .toList(growable: false);
    for (final model in activeDownloads) {
      await _runModelInstallOperation(model.modelId, () async {
        final latest = await repository.getModelById(model.modelId);
        if (latest == null) return;
        if (latest.downloadTaskId != null) {
          await _refreshAndroidManagedDownload(latest);
        } else {
          await _recoverCompletedManagedDownloadFromStaging(latest);
        }
      });
    }
    await _syncManagedDownloadPollingState();
  }

  Future<void> _runRefreshInstalledModelStates() async {
    await repository.ensureBundledModelsSeeded();
    await _refreshManualLocalModels();
    await _refreshDownloadedManagedModels();
    await _reconcilePreferredActiveModel();
    await _syncManagedDownloadPollingState();
  }

  Future<String> resolveInstalledModelPath(AiManagedModel model) async {
    _throwIfAiDisabled();
    final trustedPath = await _trustedInstalledModelPath(model);
    if (trustedPath != null &&
        (_trustReadyPlaceholderInstalledPath(model) ||
            await _matchesExpectedInstalledModelFile(model, trustedPath))) {
      return trustedPath;
    }

    await _prepareModelLocalCopy(
      model,
      updateInstallState: !model.isPreinstalled,
    );

    final refreshedModel = await repository.getModelById(model.modelId);
    if (refreshedModel == null) {
      throw StateError(
          'AI model disappeared after preparation: ${model.modelId}');
    }
    final resolvedPath = await _trustedInstalledModelPath(refreshedModel);
    if (resolvedPath == null ||
        !await _matchesExpectedInstalledModelFile(
          refreshedModel,
          resolvedPath,
        )) {
      throw StateError(
        'Installed model path could not be trusted for ${refreshedModel.displayName}.',
      );
    }
    return resolvedPath;
  }

  Future<bool> isExperimentalGemmaVulkanEnabled({String? modelId}) async {
    final resolvedModelId =
        modelId ?? (await _ensureActiveModelInstalled()).modelId;
    if (resolvedModelId != _gemma4ModelId) {
      return false;
    }
    return _loadExperimentalGemmaVulkanEnabled(resolvedModelId);
  }

  Future<void> setExperimentalGemmaVulkanEnabled(bool enabled) async {
    await initialize();
    final activeModel = await _ensureActiveModelInstalled();
    if (activeModel.modelId != _gemma4ModelId) {
      throw StateError('Experimental GPU is only supported for Gemma 4.');
    }

    await _persistExperimentalGemmaVulkanEnabled(activeModel.modelId, enabled);
    await _clearExperimentalGpuRiskMarker(activeModel.modelId);
    await repository.recordEvent(
      deviceKey: deviceKey,
      modelId: activeModel.modelId,
      backendType: AiBackendType.llamaVulkan,
      eventType:
          enabled ? 'experimental_gpu_enabled' : 'experimental_gpu_disabled',
      details: enabled
          ? 'Experimental Gemma Vulkan testing was enabled for this device.'
          : 'Experimental Gemma Vulkan testing was disabled for this device.',
    );
  }

  Future<AiAndroidBackendPlan?> describeActiveAndroidBackendPlan() async {
    if (!Platform.isAndroid) {
      return null;
    }

    await repository.ensureBundledModelsSeeded();
    await _refreshManualLocalModels();
    final activeModel = await _ensureActiveModelInstalled();
    if (activeModel.modelId != _gemma4ModelId) {
      return null;
    }

    final artifactManifest = repository.decodeArtifactManifest(activeModel);
    final vulkanArtifactFileName = _resolveArtifactFileName(
      fallbackModelFileName: activeModel.modelFileName,
      artifactAssetPath: artifactManifest[AiBackendType.llamaVulkan],
      installSource: activeModel.installSource,
    );
    final qnnArtifactFileName = _resolveArtifactFileName(
      fallbackModelFileName: activeModel.modelFileName,
      artifactAssetPath: artifactManifest[AiBackendType.androidQnnNpu],
      installSource: activeModel.installSource,
    );

    final vulkanProbe = vulkanArtifactFileName == null
        ? <String, dynamic>{
            'available': false,
            'compatible': false,
            'reason': _missingBackendReason(AiBackendType.llamaVulkan),
          }
        : await _runMaintenance(
            AiWorkType.benchmark,
            () => orchestrator.probeBackend(
              modelFileName: vulkanArtifactFileName,
              backendType: AiBackendType.llamaVulkan,
            ),
          );
    final qnnProbe = qnnArtifactFileName == null
        ? <String, dynamic>{
            'available': false,
            'compatible': false,
            'reason': _missingBackendReason(AiBackendType.androidQnnNpu),
          }
        : await _runMaintenance(
            AiWorkType.benchmark,
            () => orchestrator.probeBackend(
              modelFileName: qnnArtifactFileName,
              backendType: AiBackendType.androidQnnNpu,
            ),
          );
    final experimentalEnabled = await isExperimentalGemmaVulkanEnabled(
      modelId: activeModel.modelId,
    );

    return buildGemma4AndroidBackendPlan(
      vulkanProbe: vulkanProbe,
      qnnProbe: qnnProbe,
      experimentalVulkanEnabled: experimentalEnabled,
      nativeVulkanBf16ShadersEnabled: nativeAndroidVulkanBf16ShadersEnabled(
        _nativeRuntimeInfo,
      ),
      autoDisabledBackends: await _loadAutoDisabledRiskyBackends(
        activeModel.modelId,
      ),
    );
  }

  Future<void> removeModel(String modelId) async {
    await repository.ensureBundledModelsSeeded();
    final model = await repository.getModelById(modelId);
    if (model == null) {
      return;
    }
    if (model.isPreinstalled) {
      throw StateError('The bundled default AI model cannot be removed.');
    }

    if (model.isActive) {
      await _runManualRuntimeOperation(
        allowWhileAiDisabled: true,
        reason:
            'AI model removal is running. Background note refinement is paused temporarily.',
        thermalWorkKind: AiThermalWorkKind.modelSwitch,
        operation: (_) => _removeModelInternal(model),
      );
      return;
    }

    await _removeModelInternal(model);
  }

  Future<void> _removeModelInternal(AiManagedModel model) async {
    final remainingModels = (await repository.getModels())
        .where((candidate) => candidate.modelId != model.modelId)
        .toList(growable: false);

    if (model.isActive) {
      await _unloadAllRuntimeModels();
    }

    await _deleteManagedModelFiles(
      model.modelFileName,
      downloadTaskId: model.downloadTaskId,
      downloadStagingPath: model.downloadStagingPath,
    );
    if (model.isUserPreferred) {
      await repository.clearUserPreferredModel(modelId: model.modelId);
    }
    await repository.setModelInstalled(
      modelId: model.modelId,
      installState: AiModelInstallState.notDownloaded,
      installedPath: null,
      installedAt: null,
      downloadedBytes: const Value(null),
      downloadTotalBytes: const Value(null),
      downloadTaskId: const Value(null),
      downloadStagingPath: const Value(null),
      downloadStatusDetail: const Value(null),
      downloadRetryCount: const Value(0),
    );
    await repository.deleteProfilesForModel(
      deviceKey: deviceKey,
      modelId: model.modelId,
    );
    await repository.deleteSelectionForModel(
      deviceKey: deviceKey,
      modelId: model.modelId,
    );
    await repository.deleteEventsForModel(
      deviceKey: deviceKey,
      modelId: model.modelId,
    );

    if (!model.isActive) {
      return;
    }

    final fallbackModel = await _bestAutomaticReadyModel(remainingModels);
    if (fallbackModel != null) {
      await repository.setActiveModel(fallbackModel.modelId);
      await repository.recordEvent(
        deviceKey: deviceKey,
        modelId: fallbackModel.modelId,
        eventType: 'model_auto_selected_after_removal',
        details:
            'Activated ${fallbackModel.displayName} after removing the previously active model.',
      );
      return;
    }

    await repository.clearActiveModel();
  }

  Future<void> switchActiveModel(String modelId) async {
    _throwIfAiDisabled();
    await _runManualRuntimeOperation(
      reason:
          'AI model switch is running. Background note refinement is paused temporarily.',
      thermalWorkKind: AiThermalWorkKind.modelSwitch,
      operation: (_) async {
        final currentModel = await repository.getActiveModel();
        if (currentModel?.modelId == modelId) {
          return;
        }
        final model = await _ensureInstalledModelById(modelId);
        if (model.installSource == AiModelInstallSource.appManagedDownload &&
            !AiModelInstallState.isReady(model.installState)) {
          _throwIfManagedModelNotReadyForRuntimeUse(model);
        }
        final previousSelection = currentModel == null
            ? null
            : await repository.getSelection(
                deviceKey: deviceKey,
                modelId: currentModel.modelId,
              );
        final existingTargetSelection = await repository.getSelection(
          deviceKey: deviceKey,
          modelId: modelId,
        );
        final carriedPerformanceMode = previousSelection == null
            ? AiPerformanceMode.balanced
            : AiPerformanceMode.fromValue(previousSelection.performanceMode);

        await repository.setActiveModel(modelId);

        if (existingTargetSelection == null) {
          final selectedBackend = _defaultBackendForModelId(modelId);
          await _persistSelection(
            modelId: modelId,
            selectedBackend: selectedBackend,
            rankedBackends: <AiBackendType>[selectedBackend],
            selectionReason: 'Selected backend matches model runtime family.',
            calibrationState: AiCalibrationState.ready,
            performanceMode: carriedPerformanceMode,
            manualOverrideBackend: null,
          );
        } else {
          final selectedBackend = _repairBackendForModelId(
            modelId,
            AiBackendType.fromValue(existingTargetSelection.selectedBackend),
          );
          final rankedBackends = _repairRankedBackendsForModel(
            modelId,
            _decodeRankedBackends(existingTargetSelection.rankedBackendsJson),
          );
          final manualOverrideBackend = _repairManualOverrideForModel(
            modelId,
            existingTargetSelection.manualOverrideBackend == null
                ? null
                : AiBackendType.fromValue(
                    existingTargetSelection.manualOverrideBackend!,
                  ),
          );
          final selectedRuntimeExecutor = !_isLiteRtModelId(modelId)
              ? null
              : _decodeLiteRtExecutorOrDefault(
                  modelId: modelId,
                  rawValue: existingTargetSelection.selectedRuntimeExecutor,
                  event: 'invalid_selected_runtime_executor_value',
                );
          final reusedSelectionReason = selectedBackend.value ==
                      existingTargetSelection.selectedBackend &&
                  selectedRuntimeExecutor?.value ==
                      existingTargetSelection.selectedRuntimeExecutor &&
                  manualOverrideBackend?.value ==
                      existingTargetSelection.manualOverrideBackend &&
                  jsonEncode(
                        rankedBackends
                            .map((item) => item.value)
                            .toList(growable: false),
                      ) ==
                      existingTargetSelection.rankedBackendsJson
              ? 'Reusing the saved runtime choice for a fast model switch. Benchmarking stays manual until you rerun it from AI Settings.'
              : 'Repaired incompatible saved backend selection.';
          await _persistSelection(
            modelId: modelId,
            selectedBackend: selectedBackend,
            rankedBackends: rankedBackends,
            selectionReason: reusedSelectionReason,
            calibrationState: AiCalibrationState.ready,
            performanceMode: AiPerformanceMode.fromValue(
              existingTargetSelection.performanceMode,
            ),
            manualOverrideBackend: manualOverrideBackend,
            selectedRuntimeExecutor: selectedRuntimeExecutor,
            lastFallbackReason: existingTargetSelection.lastFallbackReason,
            lastBenchAt: existingTargetSelection.lastBenchAt,
            lastWarmAt: existingTargetSelection.lastWarmAt,
          );
        }

        await _runMaintenance(AiWorkType.warmup, _unloadAllRuntimeModels);

        final targetSelection = await repository.getSelection(
          deviceKey: deviceKey,
          modelId: modelId,
        );
        final selectedBackend = targetSelection == null
            ? _defaultBackendForModelId(modelId)
            : _repairBackendForModelId(
                modelId,
                AiBackendType.fromValue(targetSelection.selectedBackend),
              );
        await _updateParallelSupport(model, selectedBackend);
        final warmed = await _warmBackend(
          modelFileName: model.modelFileName,
          backendType: selectedBackend,
        );
        if (!warmed && !selectedBackend.isCpuFallback) {
          final fallbackRankedBackends = existingTargetSelection == null
              ? _defaultRankedBackendsForModel(modelId)
              : _repairRankedBackendsForModel(
                  modelId,
                  _decodeRankedBackends(targetSelection!.rankedBackendsJson),
                );
          final fallbackBackend = _defaultBackendForModelId(modelId);
          await _persistSelection(
            modelId: modelId,
            selectedBackend: fallbackBackend,
            rankedBackends: fallbackRankedBackends,
            selectionReason:
                'Fell back to ${fallbackBackend.label} while switching models because ${selectedBackend.label} failed to warm.',
            calibrationState: AiCalibrationState.ready,
            performanceMode: targetSelection == null
                ? carriedPerformanceMode
                : AiPerformanceMode.fromValue(targetSelection.performanceMode),
            manualOverrideBackend: null,
            lastFallbackReason:
                'Failed to warm ${selectedBackend.label} during fast model switch.',
            lastBenchAt: targetSelection?.lastBenchAt,
          );
          await _warmBackend(
            modelFileName: model.modelFileName,
            backendType: fallbackBackend,
          );
          await _updateParallelSupport(model, fallbackBackend);
        }
        await repository.setUserPreferredModel(modelId);
      },
    );
  }

  Future<void> setPerformanceMode(AiPerformanceMode mode) {
    return _runManualRuntimeOperation(
      reason:
          'Manual performance mode change is running. Background note refinement is paused temporarily.',
      thermalWorkKind: AiThermalWorkKind.modelSwitch,
      operation: (generation) async {
        final activeModel = await _ensureActiveModelInstalled();
        final selection = await _getOrCreateSelection(activeModel.modelId);
        final profiles = await _currentProfiles(activeModel.modelId);
        if (profiles.isEmpty) {
          final selectedBackend =
              _defaultBackendForModelId(activeModel.modelId);
          await _persistSelection(
            modelId: activeModel.modelId,
            selectedBackend: selectedBackend,
            rankedBackends: <AiBackendType>[selectedBackend],
            selectionReason:
                'Using ${selectedBackend.label} until benchmark data is available.',
            calibrationState: AiCalibrationState.running,
            performanceMode: mode,
            manualOverrideBackend: null,
            lastBenchAt: selection.lastBenchAt,
            lastWarmAt: selection.lastWarmAt,
          );
          await _updateParallelSupport(activeModel, selectedBackend);
          await runCalibration(
            trigger: AiCalibrationTrigger.manualRerun,
            probeOnly: _shouldPreferProbeOnlyCalibration(activeModel.modelId),
            jobGeneration: generation,
          );
          return;
        }

        final rescored = await _rescoreProfiles(
          modelId: activeModel.modelId,
          profiles: profiles,
          performanceMode: mode,
        );
        final decision = _chooseBackend(
          modelId: activeModel.modelId,
          profiles: rescored,
          performanceMode: mode,
          manualOverride: selection.manualOverrideBackend == null
              ? null
              : AiBackendType.fromValue(selection.manualOverrideBackend!),
        );
        await _persistSelection(
          modelId: activeModel.modelId,
          selectedBackend: decision.selectedBackend,
          rankedBackends: decision.rankedBackends,
          selectionReason: decision.reason,
          calibrationState: AiCalibrationState.ready,
          performanceMode: mode,
          manualOverrideBackend: decision.manualOverrideBackend,
          lastBenchAt: selection.lastBenchAt ?? DateTime.now(),
          lastWarmAt: selection.lastWarmAt,
        );
        await _updateParallelSupport(activeModel, decision.selectedBackend);
        if (_activeInferenceCount == 0) {
          await _warmBackend(
            modelFileName: activeModel.modelFileName,
            backendType: decision.selectedBackend,
          );
        }
      },
    );
  }

  Future<void> setManualOverride(AiBackendType? backendType) {
    return _runManualRuntimeOperation(
      reason:
          'Manual backend selection is running. Background note refinement is paused temporarily.',
      thermalWorkKind: AiThermalWorkKind.executorSwitch,
      operation: (_) async {
        final activeModel = await _ensureActiveModelInstalled();
        final selection = await _getOrCreateSelection(activeModel.modelId);
        final profiles = await _currentProfiles(activeModel.modelId);
        final mode = AiPerformanceMode.fromValue(selection.performanceMode);

        if (backendType == null) {
          final decision = _chooseBackend(
            modelId: activeModel.modelId,
            profiles: profiles,
            performanceMode: mode,
            manualOverride: null,
          );
          await _persistSelection(
            modelId: activeModel.modelId,
            selectedBackend: decision.selectedBackend,
            rankedBackends: decision.rankedBackends,
            selectionReason: decision.reason,
            calibrationState: AiCalibrationState.fromValue(
              selection.calibrationState,
            ),
            performanceMode: mode,
            manualOverrideBackend: null,
            lastBenchAt: selection.lastBenchAt,
            lastWarmAt: selection.lastWarmAt,
          );
          await _clearPersistedNoteRoutePolicy(
            modelId: activeModel.modelId,
            reason: 'Manual runtime selection returned to automatic mode.',
          );
          await _updateParallelSupport(activeModel, decision.selectedBackend);
          return;
        }

        final blockedReason = _blockedBackendReason(
          modelId: activeModel.modelId,
          backendType: backendType,
        );
        if (blockedReason != null) {
          throw StateError(blockedReason);
        }

        _ProfileSnapshot? matchingProfile;
        for (final profile in profiles) {
          if (profile.backendType == backendType) {
            matchingProfile = profile;
            break;
          }
        }
        if (matchingProfile == null ||
            !isBackendUsableFromCompatibilityCheck(
              modelId: activeModel.modelId,
              isAndroidPlatform: Platform.isAndroid,
              backendType: backendType,
              available: matchingProfile.available,
              compatible: matchingProfile.compatible,
              successful: matchingProfile.successful,
            )) {
          throw StateError(
            'The selected backend is not compatible with this model.',
          );
        }

        final ranked = _rankBackends(activeModel.modelId, profiles);
        await _persistSelection(
          modelId: activeModel.modelId,
          selectedBackend: backendType,
          rankedBackends: ranked,
          selectionReason: 'Manual override keeps ${backendType.label} active.',
          calibrationState: AiCalibrationState.fromValue(
            selection.calibrationState,
          ),
          performanceMode: mode,
          manualOverrideBackend: backendType,
          lastBenchAt: selection.lastBenchAt,
          lastWarmAt: selection.lastWarmAt,
        );
        await _clearPersistedNoteRoutePolicy(
          modelId: activeModel.modelId,
          reason: 'Manual runtime selection changed.',
        );
        await _updateParallelSupport(activeModel, backendType);
        if (_activeInferenceCount == 0) {
          await _warmBackend(
            modelFileName: activeModel.modelFileName,
            backendType: backendType,
          );
        }
      },
    );
  }

  Future<void> resetToAuto() {
    return setManualOverride(null);
  }

  Future<void> setLiteRtExecutorPreference(
    AiLiteRtExecutorPreference preference,
  ) async {
    await _runManualRuntimeOperation(
      reason:
          'Manual LiteRT executor change is running. Background note refinement is paused temporarily.',
      thermalWorkKind: AiThermalWorkKind.executorSwitch,
      wantsGpu: preference != AiLiteRtExecutorPreference.cpu,
      operation: (_) async {
        final activeModel = await _ensureActiveModelInstalled();
        if (!_isLiteRtModelId(activeModel.modelId)) {
          return;
        }
        final selection = await _getOrCreateSelection(activeModel.modelId);
        final selectedBackend = _repairBackendForModelId(
          activeModel.modelId,
          AiBackendType.fromValue(selection.selectedBackend),
        );
        final rankedBackends = _repairRankedBackendsForModel(
          activeModel.modelId,
          _decodeRankedBackends(selection.rankedBackendsJson),
        );
        final effectivePreference = _effectiveLiteRtExecutorForBaseProfile(
          modelId: activeModel.modelId,
          baseProfile: _standardRuntimeProfile,
          preference: preference,
        );
        await _persistSelection(
          modelId: activeModel.modelId,
          selectedBackend: selectedBackend,
          rankedBackends: rankedBackends,
          selectionReason:
              'LiteRT executor set to ${effectivePreference.value.toUpperCase()}.',
          calibrationState: AiCalibrationState.fromValue(
            selection.calibrationState,
          ),
          performanceMode:
              AiPerformanceMode.fromValue(selection.performanceMode),
          manualOverrideBackend: selection.manualOverrideBackend == null
              ? null
              : AiBackendType.fromValue(selection.manualOverrideBackend!),
          selectedRuntimeExecutor: effectivePreference,
          lastFallbackReason: selection.lastFallbackReason,
          lastBenchAt: selection.lastBenchAt,
          lastWarmAt: selection.lastWarmAt,
        );
        if (_activeInferenceCount == 0) {
          await _warmBackend(
            modelFileName: activeModel.modelFileName,
            backendType: selectedBackend,
          );
        }
      },
    );
  }

  Future<void> clearAcceleratorLock() {
    return _runManualRuntimeOperation(
      actionLabel: 'backend check',
      reason:
          'Accelerator lock reset is running. Background note refinement is paused temporarily.',
      thermalWorkKind: AiThermalWorkKind.compatibilityCheck,
      dangerousOperation: _runtimeCompatibilityCheckOperation,
      operation: (generation) async {
        final activeModelRecord = await repository.getActiveModel();
        if (activeModelRecord == null) {
          throw StateError('No active AI model is configured.');
        }
        final activeModel = await _ensureInstalledModelById(
          activeModelRecord.modelId,
        );
        final existingSelection = await repository.getSelection(
          deviceKey: deviceKey,
          modelId: activeModel.modelId,
        );
        final performanceMode = existingSelection == null
            ? AiPerformanceMode.balanced
            : AiPerformanceMode.fromValue(existingSelection.performanceMode);
        final previousState = await _readExperimentalGemmaVulkanState(
          activeModel.modelId,
        );
        final clearedState = resetRiskyBackendRecoveryState(
          previousState,
          updatedAt: DateTime.now().toIso8601String(),
        );
        await _writeExperimentalGemmaVulkanState(
          activeModel.modelId,
          clearedState,
        );
        _autoDisabledRiskyBackendsCache[activeModel.modelId] =
            <AiBackendType>{};
        _experimentalGemmaVulkanEnabledCache[activeModel.modelId] =
            clearedState['allowExperimentalGemmaVulkan'] == true;

        await repository.deleteProfilesForModel(
          deviceKey: deviceKey,
          modelId: activeModel.modelId,
        );
        const resetReason =
            'Accelerator lock cleared. Run the backend check again to recheck CPU and hardware acceleration on this device.';
        final resetBackend = _defaultBackendForModelId(activeModel.modelId);
        await _persistSelection(
          modelId: activeModel.modelId,
          selectedBackend: resetBackend,
          rankedBackends: <AiBackendType>[resetBackend],
          selectionReason: resetReason,
          calibrationState: AiCalibrationState.neverRun,
          performanceMode: performanceMode,
          manualOverrideBackend: null,
          lastBenchAt: null,
          lastWarmAt: existingSelection?.lastWarmAt,
        );
        await _clearPersistedNoteRoutePolicy(
          modelId: activeModel.modelId,
          reason: resetReason,
        );
        await _updateParallelSupport(activeModel, resetBackend);
        await repository.recordEvent(
          deviceKey: deviceKey,
          modelId: activeModel.modelId,
          backendType: resetBackend,
          eventType: 'accelerator_lock_cleared',
          details: resetReason,
        );
        unawaited(
          AppDiagnosticsService.instance.logEvent(
            scope: 'ai.runtime',
            event: 'accelerator_lock_cleared',
            data: <String, Object?>{
              'modelId': activeModel.modelId,
              'backend': resetBackend.value,
              'selectionReason': resetReason,
            },
          ),
        );
        await runCalibration(
          trigger: AiCalibrationTrigger.manualRerun,
          targetModelId: activeModel.modelId,
          probeOnly: true,
          jobGeneration: generation,
        );
      },
    );
  }

  Future<void> runBenchmarkNow() {
    _throwIfManualCalibrationUnsafe('benchmark');
    return _runManualRuntimeOperation(
      actionLabel: 'benchmark',
      reason:
          'Manual benchmark is running. Background note refinement is paused temporarily.',
      thermalWorkKind: AiThermalWorkKind.quickBenchmark,
      wantsGpu: true,
      dangerousOperation: _runtimeQuickBenchmarkOperation,
      operation: (generation) => runCalibration(
        trigger: AiCalibrationTrigger.manualRerun,
        jobGeneration: generation,
      ),
    );
  }

  Future<void> runSpeedBenchmarkNow() {
    return _runLiteRtAwareManualBenchmark(deep: false);
  }

  Future<void> runDeepBenchmarkNow() {
    return _runLiteRtAwareManualBenchmark(deep: true);
  }

  Future<void> _runLiteRtAwareManualBenchmark({
    required bool deep,
  }) async {
    _throwIfManualCalibrationUnsafe(deep ? 'deep benchmark' : 'benchmark');
    final activeModel = await _ensureActiveModelInstalled();
    if (_isLiteRtModelId(activeModel.modelId)) {
      if (deep) {
        throw StateError(
          'LiteRT-LM deep benchmark stays disabled on the current build to avoid the heavier mixed-device timing loop. Use the quick CPU-vs-GPU benchmark instead.',
        );
      }
    }
    return _runManualRuntimeOperation(
      actionLabel: deep ? 'deep benchmark' : 'benchmark',
      reason: deep
          ? 'Manual deep benchmark is running. Background note refinement is paused temporarily.'
          : 'Manual benchmark is running. Background note refinement is paused temporarily.',
      thermalWorkKind: deep
          ? AiThermalWorkKind.deepBenchmark
          : AiThermalWorkKind.quickBenchmark,
      wantsGpu: true,
      dangerousOperation: deep
          ? _runtimeDeepBenchmarkOperation
          : _runtimeQuickBenchmarkOperation,
      operation: (generation) => runCalibration(
        trigger: AiCalibrationTrigger.manualRerun,
        allowFullBenchmark: true,
        benchmarkScope:
            deep ? AiRuntimeBenchmarkScope.deep : AiRuntimeBenchmarkScope.quick,
        jobGeneration: generation,
      ),
    );
  }

  Future<void> recheckCompatibility() async {
    _throwIfManualCalibrationUnsafe('backend check');
    await _runManualRuntimeOperation(
      actionLabel: 'backend check',
      reason:
          'Manual LiteRT compatibility recheck is running. Background note refinement is paused temporarily.',
      thermalWorkKind: AiThermalWorkKind.compatibilityCheck,
      dangerousOperation: _runtimeCompatibilityCheckOperation,
      operation: (generation) => runCalibration(
        trigger: AiCalibrationTrigger.manualRerun,
        probeOnly: true,
        jobGeneration: generation,
      ),
    );
  }

  Future<void> runCalibration({
    required AiCalibrationTrigger trigger,
    String? targetModelId,
    bool probeOnly = false,
    bool allowFullBenchmark = false,
    AiRuntimeBenchmarkScope benchmarkScope = AiRuntimeBenchmarkScope.quick,
    int? jobGeneration,
  }) {
    _throwIfAiDisabled();
    return _calibrationFuture ??= _runCalibrationInternal(
      trigger: trigger,
      targetModelId: targetModelId,
      probeOnly: probeOnly,
      allowFullBenchmark: allowFullBenchmark,
      benchmarkScope: benchmarkScope,
      jobGeneration: jobGeneration,
    ).whenComplete(() {
      _calibrationFuture = null;
    });
  }

  @override
  Future<AiProcessResult> processNote(
    String text, {
    AiCommandIntent fallbackCommandIntent = AiCommandIntent.none,
    String? modelFileName,
    AiBackendType? backendType,
    String? runtimeProfileOverride,
    Duration? requestTimeout,
    Duration? cancelDrainTimeout,
  }) async {
    _throwIfAiDisabled();
    final permit = await _workScheduler.acquire(AiWorkType.noteRefine);
    final watch = Stopwatch()..start();
    AiBackgroundPauseHandle? thermalPauseHandle;
    try {
      _cancelNoteIdleReleaseTimer();
      await initialize();
      final runtimeRestingFailure = _runtimeRestingNoteFailure();
      if (runtimeRestingFailure != null) {
        return runtimeRestingFailure;
      }
      final selectedRoute = await _resolveRoute(
        requestedModelFileName: modelFileName,
        requestedBackendType: backendType,
      );
      final baseRoute = _routeForWork(AiWorkType.noteRefine, selectedRoute);
      var route = await _applyNoteRoutingPolicies(baseRoute);
      route = _forceCpuRouteForHiddenBackgroundDrain(route);
      final selection = route.modelId == 'manual'
          ? null
          : await _getOrCreateSelection(route.modelId);
      var standardRuntimeProfile = runtimeProfileOverride ??
          _buildRuntimeProfileForRequest(
            baseProfile: _standardRuntimeProfile,
            modelFileName: route.modelFileName,
            selection: selection,
          );
      var backgroundRuntimeProfile = _buildRuntimeProfileForRequest(
        baseProfile: _backgroundLowImpactRuntimeProfile,
        modelFileName: route.modelFileName,
        selection: selection,
      );
      final thermalDecision = await _ensureThermalAllowed(
        workKind: AiThermalWorkKind.noteRefine,
        wantsGpu: _wantsGpuForRoute(route, standardRuntimeProfile),
      );
      if (thermalDecision.pauseBackground) {
        thermalPauseHandle = pauseBackgroundRefinement(
          'Thermal guard: ${thermalDecision.reason}',
        );
      }
      if (thermalDecision.forceCpu) {
        route = _forceCpuRouteForThermal(route);
        standardRuntimeProfile = _forceCpuRuntimeProfileForThermal(
          standardRuntimeProfile,
          route,
        );
        backgroundRuntimeProfile = _forceCpuRuntimeProfileForThermal(
          backgroundRuntimeProfile,
          route,
        );
      }
      final engine = _engineForWork(AiWorkType.noteRefine, route);
      final usingBackgroundEngine = identical(engine, _backgroundOrchestrator);
      final noteRuntimeProfile = _shouldUseLowImpactNoteRuntimeProfile(
        usingBackgroundEngine: usingBackgroundEngine,
      )
          ? backgroundRuntimeProfile
          : standardRuntimeProfile;
      unawaited(
        AppDiagnosticsService.instance.logEvent(
          scope: 'ai.runtime',
          event: 'process_note_start',
          data: <String, Object?>{
            'modelId': route.modelId,
            'modelDisplayName': route.modelDisplayName,
            'modelFileName': route.modelFileName,
            'backend': route.backendType.value,
            'selectedBackend': selectedRoute.backendType.value,
            'scenarioLockBackend': _scenarioNoteBackendLock?.backendType.value,
            'usingBackgroundEngine': usingBackgroundEngine,
            'parallelSupported': _workScheduler.isParallelSupported,
            'runtimeProfile': noteRuntimeProfile,
            'inputChars': text.length,
            'fallbackCommandIntent': fallbackCommandIntent.value,
            'requestTimeoutMs': requestTimeout?.inMilliseconds,
          },
        ),
      );
      if (usingBackgroundEngine) {
        await _setBackgroundRuntimeProfile(backgroundRuntimeProfile);
      }

      _activeInferenceCount++;
      _activeBackgroundInferenceCount++;
      _activeNoteInferenceCount++;
      if (usingBackgroundEngine) {
        _activeDetachedBackgroundEngineCount++;
      }
      try {
        final result = await _withDangerousOperationMarker(
          operation: _runtimeNoteOperation,
          data: <String, Object?>{
            'modelId': route.modelId,
            'backend': route.backendType.value,
            'inputChars': text.length,
            'requestTimeoutMs': requestTimeout?.inMilliseconds,
          },
          run: () => _runWithExperimentalGpuGuard(
            modelId: route.modelId,
            backendType: route.backendType,
            operation: () => engine.processNote(
              text,
              fallbackCommandIntent: fallbackCommandIntent,
              modelFileName: route.modelFileName,
              backendType: route.backendType,
              runtimeProfileOverride: noteRuntimeProfile,
              requestTimeout: requestTimeout,
              cancelDrainTimeout: cancelDrainTimeout,
            ),
          ),
        );
        final routedResult = _annotateRoutedNoteFailure(route, result);
        if (routedResult.isSuccess) {
          _setRuntimeResidency(AiRuntimeResidency.loaded);
          _clearNoteFailureCounts(route.sessionKey);
          _clearRuntimeInstabilityCounts();
          unawaited(
            AppDiagnosticsService.instance.logEvent(
              scope: 'ai.runtime',
              event: 'process_note_done',
              data: <String, Object?>{
                'modelId': route.modelId,
                'modelDisplayName': route.modelDisplayName,
                'modelFileName': route.modelFileName,
                'backend': route.backendType.value,
                'elapsedMs': watch.elapsedMilliseconds,
                'success': true,
                'stage': routedResult.stage,
                'usingBackgroundEngine': usingBackgroundEngine,
                'parallelSupported': _workScheduler.isParallelSupported,
                'runtimeProfile': noteRuntimeProfile,
              },
            ),
          );
          return routedResult;
        }

        if (_isRecoverableCompactActionExtractResult(routedResult)) {
          _setRuntimeResidency(AiRuntimeResidency.loaded);
          _clearNoteFailureCounts(route.sessionKey);
          _clearRuntimeInstabilityCounts();
          unawaited(
            AppDiagnosticsService.instance.logEvent(
              scope: 'ai.runtime',
              event: 'process_note_recoverable_action_extract',
              data: <String, Object?>{
                'modelId': route.modelId,
                'modelDisplayName': route.modelDisplayName,
                'modelFileName': route.modelFileName,
                'backend': route.backendType.value,
                'elapsedMs': watch.elapsedMilliseconds,
                'stage': routedResult.stage,
                'suggestionCount': routedResult.suggestions.length,
                'warningCount': routedResult.warnings.length,
                'usingBackgroundEngine': usingBackgroundEngine,
                'parallelSupported': _workScheduler.isParallelSupported,
                'runtimeProfile': noteRuntimeProfile,
              },
            ),
          );
          return routedResult;
        }

        unawaited(
          AppDiagnosticsService.instance.logEvent(
            scope: 'ai.runtime',
            event: 'process_note_failed',
            data: <String, Object?>{
              'modelId': route.modelId,
              'modelDisplayName': route.modelDisplayName,
              'modelFileName': route.modelFileName,
              'backend': route.backendType.value,
              'elapsedMs': watch.elapsedMilliseconds,
              'success': false,
              'stage': routedResult.stage,
              'error': routedResult.error,
            },
          ),
        );
        await _handleNoteFailure(route: route, result: routedResult);
        final instabilityKind = _runtimeInstabilityKindForFailure(
          stage: routedResult.stage,
          error: routedResult.error,
          result: routedResult,
        );
        if (instabilityKind != null) {
          await _recordRuntimeInstability(
            kind: instabilityKind,
            reason: routedResult.error ?? 'AI note processing failed.',
            source: 'process_note',
            modelId: route.modelId,
            backendType: route.backendType,
            result: routedResult,
          );
        }
        return routedResult;
      } catch (error) {
        final failure = AiProcessResult.failure(
          stage: 'runtime_manager',
          error: '$error',
        );
        unawaited(
          AppDiagnosticsService.instance.logError(
            scope: 'ai.runtime',
            event: 'process_note_exception',
            error: error,
            data: <String, Object?>{
              'modelId': route.modelId,
              'modelDisplayName': route.modelDisplayName,
              'modelFileName': route.modelFileName,
              'backend': route.backendType.value,
              'elapsedMs': watch.elapsedMilliseconds,
            },
          ),
        );
        await _recordNoteRuntimeFailure(
          route: route,
          reason: '$error',
          stage: failure.stage,
        );
        final instabilityKind = _runtimeInstabilityKindForFailure(
          stage: failure.stage,
          error: '$error',
          result: failure,
        );
        if (instabilityKind != null) {
          await _recordRuntimeInstability(
            kind: instabilityKind,
            reason: '$error',
            source: 'process_note_exception',
            modelId: route.modelId,
            backendType: route.backendType,
            result: failure,
          );
        }
        return failure;
      } finally {
        _activeInferenceCount--;
        if (_activeBackgroundInferenceCount > 0) {
          _activeBackgroundInferenceCount--;
        }
        if (_activeNoteInferenceCount > 0) {
          _activeNoteInferenceCount--;
        }
        if (usingBackgroundEngine && _activeDetachedBackgroundEngineCount > 0) {
          _activeDetachedBackgroundEngineCount--;
        }
        if (usingBackgroundEngine) {
          await _setBackgroundRuntimeProfile(standardRuntimeProfile);
        }
        await _flushDeferredMemoryPressureReleaseIfIdle();
        _armNoteIdleReleaseIfNeeded(reason: 'note_runtime_idle');
      }
    } finally {
      thermalPauseHandle?.release();
      permit.release();
    }
  }

  @override
  Future<AiProcessResult> processMultimodalNote(
    AiMultimodalRequest request, {
    AiCommandIntent fallbackCommandIntent = AiCommandIntent.none,
    String? modelFileName,
    AiBackendType? backendType,
    String? runtimeProfileOverride,
    Duration? requestTimeout,
    Duration? cancelDrainTimeout,
  }) async {
    _throwIfAiDisabled();
    if (!request.hasImages) {
      return processNote(
        request.textPayload,
        fallbackCommandIntent: fallbackCommandIntent,
        modelFileName: modelFileName,
        backendType: backendType,
        runtimeProfileOverride: runtimeProfileOverride,
        requestTimeout: requestTimeout,
        cancelDrainTimeout: cancelDrainTimeout,
      );
    }

    final permit = await _workScheduler.acquire(AiWorkType.noteRefine);
    AiBackgroundPauseHandle? thermalPauseHandle;
    try {
      _cancelNoteIdleReleaseTimer();
      await initialize();
      final runtimeRestingFailure = _runtimeRestingNoteFailure();
      if (runtimeRestingFailure != null) {
        return runtimeRestingFailure;
      }
      final selectedRoute = await _resolveRoute(
        requestedModelFileName: modelFileName,
        requestedBackendType: backendType,
      );
      final baseRoute = _routeForWork(AiWorkType.noteRefine, selectedRoute);
      var route = await _applyNoteRoutingPolicies(baseRoute);
      route = _forceCpuRouteForHiddenBackgroundDrain(route);
      final selection = route.modelId == 'manual'
          ? null
          : await _getOrCreateSelection(route.modelId);
      var standardRuntimeProfile = runtimeProfileOverride ??
          _buildRuntimeProfileForRequest(
            baseProfile: _standardRuntimeProfile,
            modelFileName: route.modelFileName,
            selection: selection,
          );
      var backgroundRuntimeProfile = _buildRuntimeProfileForRequest(
        baseProfile: _backgroundLowImpactRuntimeProfile,
        modelFileName: route.modelFileName,
        selection: selection,
      );
      final thermalDecision = await _ensureThermalAllowed(
        workKind: AiThermalWorkKind.noteRefine,
        wantsGpu: _wantsGpuForRoute(route, standardRuntimeProfile),
      );
      if (thermalDecision.pauseBackground) {
        thermalPauseHandle = pauseBackgroundRefinement(
          'Thermal guard: ${thermalDecision.reason}',
        );
      }
      if (thermalDecision.forceCpu) {
        route = _forceCpuRouteForThermal(route);
        standardRuntimeProfile = _forceCpuRuntimeProfileForThermal(
          standardRuntimeProfile,
          route,
        );
        backgroundRuntimeProfile = _forceCpuRuntimeProfileForThermal(
          backgroundRuntimeProfile,
          route,
        );
      }
      final engine = _engineForWork(AiWorkType.noteRefine, route);
      final usingBackgroundEngine = identical(engine, _backgroundOrchestrator);
      final noteRuntimeProfile = _shouldUseLowImpactNoteRuntimeProfile(
        usingBackgroundEngine: usingBackgroundEngine,
      )
          ? backgroundRuntimeProfile
          : standardRuntimeProfile;
      if (usingBackgroundEngine) {
        await _setBackgroundRuntimeProfile(backgroundRuntimeProfile);
      }

      _activeInferenceCount++;
      _activeBackgroundInferenceCount++;
      _activeNoteInferenceCount++;
      if (usingBackgroundEngine) {
        _activeDetachedBackgroundEngineCount++;
      }
      try {
        final result = await _withDangerousOperationMarker(
          operation: _runtimeNoteOperation,
          data: <String, Object?>{
            'modelId': route.modelId,
            'backend': route.backendType.value,
            'inputChars': request.textPayload.length,
            'requestTimeoutMs': requestTimeout?.inMilliseconds,
            'imageCount': request.images.length,
          },
          run: () => _runWithExperimentalGpuGuard(
            modelId: route.modelId,
            backendType: route.backendType,
            operation: () => engine.processMultimodalNote(
              request,
              fallbackCommandIntent: fallbackCommandIntent,
              modelFileName: route.modelFileName,
              backendType: route.backendType,
              runtimeProfileOverride: noteRuntimeProfile,
              requestTimeout: requestTimeout,
              cancelDrainTimeout: cancelDrainTimeout,
            ),
          ),
        );
        final routedResult = _annotateRoutedNoteFailure(route, result);
        if (routedResult.isSuccess ||
            _isRecoverableCompactActionExtractResult(routedResult)) {
          _setRuntimeResidency(AiRuntimeResidency.loaded);
          _clearNoteFailureCounts(route.sessionKey);
          _clearRuntimeInstabilityCounts();
          return routedResult;
        }

        await _handleNoteFailure(route: route, result: routedResult);
        final instabilityKind = _runtimeInstabilityKindForFailure(
          stage: routedResult.stage,
          error: routedResult.error,
          result: routedResult,
        );
        if (instabilityKind != null) {
          await _recordRuntimeInstability(
            kind: instabilityKind,
            reason: routedResult.error ?? 'AI note processing failed.',
            source: 'process_multimodal_note',
            modelId: route.modelId,
            backendType: route.backendType,
            result: routedResult,
          );
        }
        return routedResult;
      } catch (error) {
        final failure = AiProcessResult.failure(
          stage: 'runtime_manager',
          error: '$error',
        );
        await _recordNoteRuntimeFailure(
          route: route,
          reason: '$error',
          stage: failure.stage,
        );
        return failure;
      } finally {
        _activeInferenceCount--;
        if (_activeBackgroundInferenceCount > 0) {
          _activeBackgroundInferenceCount--;
        }
        if (_activeNoteInferenceCount > 0) {
          _activeNoteInferenceCount--;
        }
        if (usingBackgroundEngine && _activeDetachedBackgroundEngineCount > 0) {
          _activeDetachedBackgroundEngineCount--;
        }
        if (usingBackgroundEngine) {
          await _setBackgroundRuntimeProfile(standardRuntimeProfile);
        }
        await _flushDeferredMemoryPressureReleaseIfIdle();
        _armNoteIdleReleaseIfNeeded(reason: 'note_runtime_idle');
      }
    } finally {
      thermalPauseHandle?.release();
      permit.release();
    }
  }

  @override
  Future<String> processChat(
    String prompt, {
    String? modelFileName,
    AiBackendType? backendType,
    String? runtimeProfileOverride,
  }) async {
    _throwIfAiDisabled();
    final permit = await _workScheduler.acquire(AiWorkType.chatInteractive);
    final watch = Stopwatch()..start();
    AiBackgroundPauseHandle? thermalPauseHandle;
    try {
      _cancelNoteIdleReleaseTimer();
      await initialize();
      _throwIfRuntimeResting('chat');
      var route = await _resolveRoute(
        requestedModelFileName: modelFileName,
        requestedBackendType: backendType,
      );
      final selection = route.modelId == 'manual'
          ? null
          : await _getOrCreateSelection(route.modelId);
      var standardRuntimeProfile = runtimeProfileOverride ??
          _buildRuntimeProfileForRequest(
            baseProfile: _standardRuntimeProfile,
            modelFileName: route.modelFileName,
            selection: selection,
          );
      var backgroundRuntimeProfile = _buildRuntimeProfileForRequest(
        baseProfile: _backgroundLowImpactRuntimeProfile,
        modelFileName: route.modelFileName,
        selection: selection,
      );
      final thermalDecision = await _ensureThermalAllowed(
        workKind: AiThermalWorkKind.chat,
        wantsGpu: _wantsGpuForRoute(route, standardRuntimeProfile),
      );
      if (thermalDecision.pauseBackground) {
        thermalPauseHandle = pauseBackgroundRefinement(
          'Thermal guard: ${thermalDecision.reason}',
        );
      }
      if (thermalDecision.forceCpu) {
        route = _forceCpuRouteForThermal(route);
        standardRuntimeProfile = _forceCpuRuntimeProfileForThermal(
          standardRuntimeProfile,
          route,
        );
        backgroundRuntimeProfile = _forceCpuRuntimeProfileForThermal(
          backgroundRuntimeProfile,
          route,
        );
      }
      final engine = _engineForWork(AiWorkType.chatInteractive, route);
      unawaited(
        AppDiagnosticsService.instance.logEvent(
          scope: 'ai.runtime',
          event: 'process_chat_start',
          data: <String, Object?>{
            'modelId': route.modelId,
            'modelDisplayName': route.modelDisplayName,
            'modelFileName': route.modelFileName,
            'backend': route.backendType.value,
            'promptChars': prompt.length,
          },
        ),
      );
      if (_workScheduler.isParallelSupported) {
        await _setBackgroundRuntimeProfile(backgroundRuntimeProfile);
      }

      _activeInferenceCount++;
      _activeInteractiveInferenceCount++;
      try {
        final response = await _withDangerousOperationMarker(
          operation: _runtimeChatOperation,
          data: <String, Object?>{
            'modelId': route.modelId,
            'backend': route.backendType.value,
            'promptChars': prompt.length,
          },
          run: () => _runWithExperimentalGpuGuard(
            modelId: route.modelId,
            backendType: route.backendType,
            operation: () => engine.processChat(
              prompt,
              modelFileName: route.modelFileName,
              backendType: route.backendType,
              runtimeProfileOverride: standardRuntimeProfile,
            ),
          ),
        );
        final failurePayload = _decodeFailurePayload(response);
        if (failurePayload != null) {
          await _recordBackendFailure(
            route: route,
            reason: failurePayload['error']?.toString() ??
                'The backend returned an error payload.',
            invalidOutput: false,
          );
          throw StateError(
            failurePayload['error']?.toString() ?? 'AI chat failed.',
          );
        }
        if (response.trim().isEmpty) {
          await _recordBackendFailure(
            route: route,
            reason: 'The backend returned an empty reply.',
            invalidOutput: true,
          );
          throw StateError('AI returned an empty reply.');
        }
        _clearFailureCounts(route.sessionKey);
        _clearRuntimeInstabilityCounts();
        _setRuntimeResidency(AiRuntimeResidency.loaded);
        unawaited(
          AppDiagnosticsService.instance.logEvent(
            scope: 'ai.runtime',
            event: 'process_chat_done',
            data: <String, Object?>{
              'modelId': route.modelId,
              'modelDisplayName': route.modelDisplayName,
              'modelFileName': route.modelFileName,
              'backend': route.backendType.value,
              'elapsedMs': watch.elapsedMilliseconds,
              'responseChars': response.length,
            },
          ),
        );
        return response;
      } catch (error) {
        unawaited(
          AppDiagnosticsService.instance.logError(
            scope: 'ai.runtime',
            event: 'process_chat_error',
            error: error,
            data: <String, Object?>{
              'modelId': route.modelId,
              'modelDisplayName': route.modelDisplayName,
              'modelFileName': route.modelFileName,
              'backend': route.backendType.value,
              'elapsedMs': watch.elapsedMilliseconds,
            },
          ),
        );
        if (error is! StateError) {
          await _recordBackendFailure(
            route: route,
            reason: '$error',
            invalidOutput: false,
          );
        }
        await _handleLiteRtEngineCreateFailure(
          route: route,
          reason: '$error',
        );
        final instabilityKind = _runtimeInstabilityKindForFailure(
          error: '$error',
        );
        if (instabilityKind != null) {
          await _recordRuntimeInstability(
            kind: instabilityKind,
            reason: '$error',
            source: 'process_chat',
            modelId: route.modelId,
            backendType: route.backendType,
          );
        }
        rethrow;
      } finally {
        _activeInferenceCount--;
        if (_activeInteractiveInferenceCount > 0) {
          _activeInteractiveInferenceCount--;
        }
        if (_workScheduler.isParallelSupported) {
          await _setBackgroundRuntimeProfile(standardRuntimeProfile);
        }
        await _flushDeferredMemoryPressureReleaseIfIdle();
      }
    } finally {
      thermalPauseHandle?.release();
      permit.release();
    }
  }

  @override
  Stream<String> processChatStream(
    String prompt, {
    String? modelFileName,
    AiBackendType? backendType,
    String? runtimeProfileOverride,
  }) async* {
    _throwIfAiDisabled();
    final schedulerWaitWatch = Stopwatch()..start();
    final permit = await _workScheduler.acquire(AiWorkType.chatInteractive);
    final watch = Stopwatch()..start();
    AiBackgroundPauseHandle? thermalPauseHandle;
    try {
      _cancelNoteIdleReleaseTimer();
      await initialize();
      _throwIfRuntimeResting('chat');
      var route = await _resolveRoute(
        requestedModelFileName: modelFileName,
        requestedBackendType: backendType,
      );
      final selection = route.modelId == 'manual'
          ? null
          : await _getOrCreateSelection(route.modelId);
      var standardRuntimeProfile = runtimeProfileOverride ??
          _buildRuntimeProfileForRequest(
            baseProfile: _standardRuntimeProfile,
            modelFileName: route.modelFileName,
            selection: selection,
          );
      var backgroundRuntimeProfile = _buildRuntimeProfileForRequest(
        baseProfile: _backgroundLowImpactRuntimeProfile,
        modelFileName: route.modelFileName,
        selection: selection,
      );
      final thermalDecision = await _ensureThermalAllowed(
        workKind: AiThermalWorkKind.chat,
        wantsGpu: _wantsGpuForRoute(route, standardRuntimeProfile),
      );
      if (thermalDecision.pauseBackground) {
        thermalPauseHandle = pauseBackgroundRefinement(
          'Thermal guard: ${thermalDecision.reason}',
        );
      }
      if (thermalDecision.forceCpu) {
        route = _forceCpuRouteForThermal(route);
        standardRuntimeProfile = _forceCpuRuntimeProfileForThermal(
          standardRuntimeProfile,
          route,
        );
        backgroundRuntimeProfile = _forceCpuRuntimeProfileForThermal(
          backgroundRuntimeProfile,
          route,
        );
      }
      final engine = _engineForWork(AiWorkType.chatInteractive, route);
      unawaited(
        AppDiagnosticsService.instance.logEvent(
          scope: 'ai.runtime',
          event: 'process_chat_stream_start',
          data: <String, Object?>{
            'modelId': route.modelId,
            'modelDisplayName': route.modelDisplayName,
            'modelFileName': route.modelFileName,
            'backend': route.backendType.value,
            'promptChars': prompt.length,
            'schedulerWaitMs': schedulerWaitWatch.elapsedMilliseconds,
          },
        ),
      );
      if (_workScheduler.isParallelSupported) {
        await _setBackgroundRuntimeProfile(backgroundRuntimeProfile);
      }

      _activeInferenceCount++;
      _activeInteractiveInferenceCount++;
      final rawBuffer = StringBuffer();
      var runtimeChunkCount = 0;
      int? firstChunkMs;
      final shouldGuardExperimentalGpu = _shouldGuardRiskyGemmaBackend(
        modelId: route.modelId,
        backendType: route.backendType,
      );
      try {
        if (shouldGuardExperimentalGpu) {
          await _armExperimentalGpuRiskMarker(route.modelId, route.backendType);
        }
        await _diagnostics.beginDangerousOperation(
          operation: _runtimeChatStreamOperation,
          scope: 'ai.runtime',
          data: <String, Object?>{
            'modelId': route.modelId,
            'backend': route.backendType.value,
            'promptChars': prompt.length,
          },
        );
        try {
          await for (final chunk in engine.processChatStream(
            prompt,
            modelFileName: route.modelFileName,
            backendType: route.backendType,
            runtimeProfileOverride: standardRuntimeProfile,
          )) {
            firstChunkMs ??= watch.elapsedMilliseconds;
            runtimeChunkCount += 1;
            rawBuffer.write(chunk);
            yield chunk;
          }
        } finally {
          await _diagnostics.endDangerousOperation();
        }
        if (rawBuffer.toString().trim().isEmpty) {
          await _recordBackendFailure(
            route: route,
            reason: 'The backend returned an empty streamed reply.',
            invalidOutput: true,
          );
          throw StateError('AI returned an empty reply.');
        }
        _clearFailureCounts(route.sessionKey);
        _clearRuntimeInstabilityCounts();
        unawaited(
          AppDiagnosticsService.instance.logEvent(
            scope: 'ai.runtime',
            event: 'process_chat_stream_done',
            data: <String, Object?>{
              'modelId': route.modelId,
              'modelDisplayName': route.modelDisplayName,
              'modelFileName': route.modelFileName,
              'backend': route.backendType.value,
              'elapsedMs': watch.elapsedMilliseconds,
              'firstChunkMs': firstChunkMs,
              'runtimeStreamChunkCount': runtimeChunkCount,
              'responseChars': rawBuffer.length,
            },
          ),
        );
        if (shouldGuardExperimentalGpu) {
          await _clearExperimentalGpuRiskMarker(route.modelId);
        }
      } catch (error) {
        if (shouldGuardExperimentalGpu) {
          await _clearExperimentalGpuRiskMarker(route.modelId);
        }
        if (error is StateError) {
          await _recordBackendFailure(
            route: route,
            reason: '$error',
            invalidOutput: rawBuffer.toString().trim().isEmpty,
          );
        } else {
          await _recordBackendFailure(
            route: route,
            reason: '$error',
            invalidOutput: false,
          );
        }
        await _handleLiteRtEngineCreateFailure(
          route: route,
          reason: '$error',
        );
        final instabilityKind = _runtimeInstabilityKindForFailure(
          error: '$error',
        );
        if (instabilityKind != null) {
          await _recordRuntimeInstability(
            kind: instabilityKind,
            reason: '$error',
            source: 'process_chat_stream',
            modelId: route.modelId,
            backendType: route.backendType,
          );
        }
        rethrow;
      } finally {
        _activeInferenceCount--;
        if (_activeInteractiveInferenceCount > 0) {
          _activeInteractiveInferenceCount--;
        }
        if (_workScheduler.isParallelSupported) {
          await _setBackgroundRuntimeProfile(standardRuntimeProfile);
        }
        await _flushDeferredMemoryPressureReleaseIfIdle();
      }
    } finally {
      thermalPauseHandle?.release();
      permit.release();
    }
  }

  @override
  Stream<String> processMultimodalChatStream(
    AiMultimodalRequest request, {
    String? modelFileName,
    AiBackendType? backendType,
    String? runtimeProfileOverride,
  }) async* {
    _throwIfAiDisabled();
    if (!request.hasImages) {
      yield* processChatStream(
        request.textPayload,
        modelFileName: modelFileName,
        backendType: backendType,
        runtimeProfileOverride: runtimeProfileOverride,
      );
      return;
    }

    final permit = await _workScheduler.acquire(AiWorkType.chatInteractive);
    AiBackgroundPauseHandle? thermalPauseHandle;
    try {
      _cancelNoteIdleReleaseTimer();
      await initialize();
      _throwIfRuntimeResting('chat');
      var route = await _resolveRoute(
        requestedModelFileName: modelFileName,
        requestedBackendType: backendType,
      );
      final selection = route.modelId == 'manual'
          ? null
          : await _getOrCreateSelection(route.modelId);
      var standardRuntimeProfile = runtimeProfileOverride ??
          _buildRuntimeProfileForRequest(
            baseProfile: _standardRuntimeProfile,
            modelFileName: route.modelFileName,
            selection: selection,
          );
      var backgroundRuntimeProfile = _buildRuntimeProfileForRequest(
        baseProfile: _backgroundLowImpactRuntimeProfile,
        modelFileName: route.modelFileName,
        selection: selection,
      );
      final thermalDecision = await _ensureThermalAllowed(
        workKind: AiThermalWorkKind.chat,
        wantsGpu: _wantsGpuForRoute(route, standardRuntimeProfile),
      );
      if (thermalDecision.pauseBackground) {
        thermalPauseHandle = pauseBackgroundRefinement(
          'Thermal guard: ${thermalDecision.reason}',
        );
      }
      if (thermalDecision.forceCpu) {
        route = _forceCpuRouteForThermal(route);
        standardRuntimeProfile = _forceCpuRuntimeProfileForThermal(
          standardRuntimeProfile,
          route,
        );
        backgroundRuntimeProfile = _forceCpuRuntimeProfileForThermal(
          backgroundRuntimeProfile,
          route,
        );
      }
      final engine = _engineForWork(AiWorkType.chatInteractive, route);
      if (_workScheduler.isParallelSupported) {
        await _setBackgroundRuntimeProfile(backgroundRuntimeProfile);
      }

      _activeInferenceCount++;
      _activeInteractiveInferenceCount++;
      final rawBuffer = StringBuffer();
      final shouldGuardExperimentalGpu = _shouldGuardRiskyGemmaBackend(
        modelId: route.modelId,
        backendType: route.backendType,
      );
      try {
        if (shouldGuardExperimentalGpu) {
          await _armExperimentalGpuRiskMarker(route.modelId, route.backendType);
        }
        await _diagnostics.beginDangerousOperation(
          operation: _runtimeChatStreamOperation,
          scope: 'ai.runtime',
          data: <String, Object?>{
            'modelId': route.modelId,
            'backend': route.backendType.value,
            'promptChars': request.textPayload.length,
            'imageCount': request.images.length,
          },
        );
        try {
          await for (final chunk in engine.processMultimodalChatStream(
            request,
            modelFileName: route.modelFileName,
            backendType: route.backendType,
            runtimeProfileOverride: standardRuntimeProfile,
          )) {
            rawBuffer.write(chunk);
            yield chunk;
          }
        } finally {
          await _diagnostics.endDangerousOperation();
        }
        if (rawBuffer.toString().trim().isEmpty) {
          await _recordBackendFailure(
            route: route,
            reason: 'The backend returned an empty streamed reply.',
            invalidOutput: true,
          );
          throw StateError('AI returned an empty reply.');
        }
        _clearFailureCounts(route.sessionKey);
        _clearRuntimeInstabilityCounts();
        if (shouldGuardExperimentalGpu) {
          await _clearExperimentalGpuRiskMarker(route.modelId);
        }
      } catch (error) {
        if (shouldGuardExperimentalGpu) {
          await _clearExperimentalGpuRiskMarker(route.modelId);
        }
        await _recordBackendFailure(
          route: route,
          reason: '$error',
          invalidOutput: rawBuffer.toString().trim().isEmpty,
        );
        rethrow;
      } finally {
        _activeInferenceCount--;
        if (_activeInteractiveInferenceCount > 0) {
          _activeInteractiveInferenceCount--;
        }
        if (_workScheduler.isParallelSupported) {
          await _setBackgroundRuntimeProfile(standardRuntimeProfile);
        }
        await _flushDeferredMemoryPressureReleaseIfIdle();
      }
    } finally {
      thermalPauseHandle?.release();
      permit.release();
    }
  }

  Future<T> _withDangerousOperationMarker<T>({
    required String? operation,
    Map<String, Object?>? data,
    required Future<T> Function() run,
  }) async {
    if (operation == null) {
      return run();
    }
    await _diagnostics.beginDangerousOperation(
      operation: operation,
      scope: 'ai.runtime',
      data: data,
    );
    try {
      return await run();
    } finally {
      await _diagnostics.endDangerousOperation();
    }
  }

  void _throwIfDangerousOperationBlockedForSession(String operation) {
    final operationGroup = _crashBlockedManualOperationGroup(operation);
    if (operationGroup == null) {
      return;
    }
    final recovered = _diagnostics.lastRecoveredDangerousOperation;
    final recoveredOperation = recovered?['operation']?.toString();
    final recoveredGroup = recoveredOperation == null
        ? null
        : _crashBlockedManualOperationGroup(recoveredOperation);
    if (recoveredGroup == null || recoveredGroup != operationGroup) {
      return;
    }
    throw StateError(
      'A previous session did not finish cleanly during ${_dangerousOperationLabel(recoveredOperation!)}. Restart QtO before running ${_dangerousOperationLabel(operation).toLowerCase()} again.',
    );
  }

  String? _crashBlockedManualOperationGroup(String operation) {
    if (operation == _runtimeQuickBenchmarkOperation ||
        operation == _runtimeDeepBenchmarkOperation) {
      return 'benchmark';
    }
    if (operation == _runtimeCompatibilityCheckOperation) {
      return 'compatibility_check';
    }
    return null;
  }

  String _dangerousOperationLabel(String operation) {
    switch (operation) {
      case _runtimeQuickBenchmarkOperation:
        return 'Quick benchmark';
      case _runtimeDeepBenchmarkOperation:
        return 'Deep benchmark';
      case _runtimeCompatibilityCheckOperation:
        return 'Backend check';
      case _runtimeLoadOperation:
        return 'Load AI';
      case _runtimeUnloadOperation:
        return 'Unload AI';
      case _runtimeNoteOperation:
        return 'AI note processing';
      case _runtimeChatOperation:
        return 'AI chat';
      case _runtimeChatStreamOperation:
        return 'AI chat stream';
      default:
        return operation;
    }
  }

  void _throwIfManualCalibrationUnsafe(String actionLabel) {
    if (_activeInferenceCount > 0) {
      throw StateError(
        'The AI runtime is busy right now. Wait for the current AI work to finish before running $actionLabel.',
      );
    }
    if (_calibrationFuture != null) {
      throw StateError(
        'Another runtime check is already running. Wait for it to finish before running $actionLabel.',
      );
    }
    if (_runtimeResidency == AiRuntimeResidency.loading ||
        _runtimeResidency == AiRuntimeResidency.unloading) {
      throw StateError(
        'The AI runtime is changing state right now. Wait for it to finish before running $actionLabel.',
      );
    }
  }

  void _throwIfHiddenBackgroundDrainActive(String actionLabel) {
    if (!_hiddenBackgroundDrainActive) {
      return;
    }
    unawaited(
      AppDiagnosticsService.instance.logEvent(
        scope: 'ai.runtime',
        event: 'hidden_background_drain_manual_action_blocked',
        data: <String, Object?>{
          'actionLabel': actionLabel,
          'reason': _hiddenBackgroundDrainReason,
        },
      ),
    );
    throw StateError(
      'Hidden background drain is active right now. Wait for the app to return to the foreground before running $actionLabel.',
    );
  }

  void _clearExpiredRuntimeRestIfNeeded() {
    final runtimeRestUntil = _runtimeRestUntil;
    if (runtimeRestUntil == null || DateTime.now().isBefore(runtimeRestUntil)) {
      return;
    }
    _runtimeRestUntil = null;
    _runtimeRestReason = null;
    _clearRuntimeInstabilityCounts();
    _emitRuntimeControlStatus();
  }

  void _clearRuntimeInstabilityCounts() {
    _consecutiveNativeSessionFailures = 0;
    _consecutiveWatchdogTimeouts = 0;
    _consecutiveHardCancels = 0;
    _consecutiveEmptyCompletedResults = 0;
  }

  String _runtimeRestMessage(String detail) {
    return 'AI runtime needs a short reset. $detail';
  }

  void _throwIfRuntimeResting(String actionLabel) {
    _clearExpiredRuntimeRestIfNeeded();
    if (_runtimeRestUntil == null) {
      return;
    }
    throw StateError(
      _runtimeRestReason ??
          _runtimeRestMessage(
            'Please wait a moment before running $actionLabel again.',
          ),
    );
  }

  AiProcessResult? _runtimeRestingNoteFailure() {
    _clearExpiredRuntimeRestIfNeeded();
    if (_runtimeRestUntil == null) {
      return null;
    }
    return AiProcessResult.failure(
      stage: 'runtime_resting',
      error: _runtimeRestReason ??
          _runtimeRestMessage(
            'QtO will need a short reset before it can continue this note.',
          ),
    );
  }

  Future<void> _recordRuntimeInstability({
    required _AiRuntimeInstabilityKind kind,
    required String reason,
    required String source,
    required String modelId,
    required AiBackendType backendType,
    AiProcessResult? result,
  }) async {
    int nextCount;
    int threshold;
    String trigger;
    String detail;
    final normalizedReason = reason.trim().toLowerCase();
    final severeTimeoutFailure = _looksLikeSevereTimeoutFailure(
      lowerStage:
          kind == _AiRuntimeInstabilityKind.watchdogTimeout ? 'timeout' : '',
      lowerError: normalizedReason,
    );
    switch (kind) {
      case _AiRuntimeInstabilityKind.nativeSessionFailure:
        _consecutiveNativeSessionFailures++;
        _consecutiveWatchdogTimeouts = 0;
        _consecutiveHardCancels = 0;
        _consecutiveEmptyCompletedResults = 0;
        nextCount = _consecutiveNativeSessionFailures;
        threshold = _runtimeNativeFailureRestThreshold;
        trigger = 'native_session_failure';
        detail =
            'QtO is resting the AI runtime after repeated native session failures.';
      case _AiRuntimeInstabilityKind.watchdogTimeout:
        _consecutiveWatchdogTimeouts++;
        _consecutiveNativeSessionFailures = 0;
        _consecutiveHardCancels = 0;
        _consecutiveEmptyCompletedResults = 0;
        nextCount = _consecutiveWatchdogTimeouts;
        threshold = severeTimeoutFailure ? 1 : _runtimeTimeoutRestThreshold;
        trigger = severeTimeoutFailure
            ? 'watchdog_timeout_stuck_cancel'
            : 'watchdog_timeout';
        detail = severeTimeoutFailure
            ? 'QtO is resting the AI runtime after a note timeout did not stop cleanly.'
            : 'QtO is resting the AI runtime after repeated timeouts.';
      case _AiRuntimeInstabilityKind.hardCancel:
        _consecutiveHardCancels++;
        _consecutiveNativeSessionFailures = 0;
        _consecutiveWatchdogTimeouts = 0;
        _consecutiveEmptyCompletedResults = 0;
        nextCount = _consecutiveHardCancels;
        threshold = _runtimeHardCancelRestThreshold;
        trigger = 'hard_cancel';
        detail = 'QtO is resting the AI runtime after repeated cancels.';
      case _AiRuntimeInstabilityKind.emptyCompletedResult:
        _consecutiveEmptyCompletedResults++;
        _consecutiveNativeSessionFailures = 0;
        _consecutiveWatchdogTimeouts = 0;
        _consecutiveHardCancels = 0;
        nextCount = _consecutiveEmptyCompletedResults;
        threshold = _runtimeNativeFailureRestThreshold;
        trigger = 'empty_completed_result';
        detail =
            'QtO is resting the AI runtime after repeated incomplete note results.';
    }

    unawaited(
      _diagnostics.logEvent(
        scope: 'ai.runtime',
        event: 'runtime_instability_recorded',
        data: <String, Object?>{
          'source': source,
          'modelId': modelId,
          'backend': backendType.value,
          'kind': kind.name,
          'count': nextCount,
          'threshold': threshold,
          'reason': reason,
        },
      ),
    );

    if (nextCount < threshold) {
      return;
    }

    final blockedUntil = DateTime.now().add(_runtimeRestDuration);
    _runtimeRestUntil = blockedUntil;
    _runtimeRestReason = _runtimeRestMessage(detail);
    _runtimeRestEntryCount++;
    _emitRuntimeControlStatus();

    unawaited(
      _diagnostics.logEvent(
        scope: 'ai.runtime',
        event: 'runtime_rest_entered',
        data: <String, Object?>{
          'source': source,
          'modelId': modelId,
          'backend': backendType.value,
          'trigger': trigger,
          'reason': reason,
          'blockedUntil': blockedUntil.toIso8601String(),
        },
      ),
    );

    unawaited(
      _runMaintenance(AiWorkType.warmup, _unloadAllRuntimeModels).catchError((
        Object error,
        StackTrace stackTrace,
      ) async {
        await _diagnostics.logError(
          scope: 'ai.runtime',
          event: 'runtime_rest_unload_failed',
          error: error,
          stackTrace: stackTrace,
          data: <String, Object?>{
            'source': source,
            'modelId': modelId,
            'backend': backendType.value,
            'trigger': trigger,
          },
        );
      }),
    );
  }

  Future<T> _runMaintenance<T>(
    AiWorkType workType,
    Future<T> Function() operation,
  ) async {
    final permit = await _workScheduler.acquire(workType);
    try {
      return await operation();
    } finally {
      permit.release();
    }
  }

  Future<void> _initializeInternal(int generation) async {
    if (!_isAiStartupWorkAllowed(generation)) {
      await AppDiagnosticsService.instance.logEvent(
        scope: 'ai.runtime',
        event: 'initialize_aborted',
        data: const <String, Object?>{
          'reason': 'ai_disabled_or_stale_generation',
        },
      );
      return;
    }
    final nativeInfo = nativeRuntimeInfo();
    unawaited(
      AppDiagnosticsService.instance.logEvent(
        scope: 'ai.runtime',
        event: 'initialize_start',
        data: <String, Object?>{
          'deviceKey': deviceKey,
          'osVersion': osVersion,
          'appVersion': mindFlowAppVersion,
          'appBuildStamp': mindFlowBuildStamp,
          'runtimeCalibrationVersion': aiRuntimeCalibrationVersion,
          'notePromptVersion': aiPromptVersion,
          'nativeRuntimeInfo': nativeInfo,
        },
      ),
    );
    await repository.ensureBundledModelsSeeded();
    if (!_isAiStartupWorkAllowed(generation)) {
      return;
    }
    await _refreshManualLocalModels();
    if (!_isAiStartupWorkAllowed(generation)) {
      return;
    }
    await refreshInstalledModelStates();
    if (!_isAiStartupWorkAllowed(generation)) {
      return;
    }
    final activeModel = await _ensureActiveModelInstalled(
      allowAutoInstall: false,
    );
    if (!_isAiStartupWorkAllowed(generation)) {
      return;
    }
    final initialSelection = await _getOrCreateSelection(activeModel.modelId);
    if (!await _hasPreparedLocalCopy(activeModel)) {
      unawaited(
        AppDiagnosticsService.instance.logEvent(
          scope: 'ai.runtime',
          event: 'initialize_waiting_for_model_download',
          data: <String, Object?>{
            'activeModelId': activeModel.modelId,
            'activeModelDisplayName': activeModel.displayName,
            'installSource': activeModel.installSource,
            'installState': activeModel.installState,
          },
        ),
      );
      return;
    }
    final recoveredExperimentalGpuCrash =
        await _recoverUnfinishedRiskyBackendSession(activeModel.modelId);
    if (!_isAiStartupWorkAllowed(generation)) {
      return;
    }
    final selection = recoveredExperimentalGpuCrash
        ? await _forceCpuSelectionAfterRiskyBackendRecovery(activeModel.modelId)
        : initialSelection;
    final currentProfiles = await _currentProfiles(activeModel.modelId);
    final selectedBackend = effectiveSelectedBackendForCurrentRuntime(
      modelId: activeModel.modelId,
      selection: selection,
      currentProfileCount: currentProfiles.length,
      nativeRuntimeInfo: _nativeRuntimeInfo,
    );
    await _updateParallelSupport(
      activeModel,
      selectedBackend,
    );
    final trigger = await _resolveCalibrationTrigger(
      activeModel.modelId,
      selection,
      consumeInterruptedRunningRecovery: true,
    );
    final startupMaintenanceDecision = decideAiStartupMaintenance(
      aiEnabled: _aiEnabledResolver(),
      calibrationTrigger: trigger,
      calibrationBlockedReason: _startupMaintenanceBlockedReason(
        activeModel.modelId,
        selection,
        resolvedTrigger: trigger,
      ),
    );
    final startupMaintenanceScheduled = _autoScheduleStartupMaintenance &&
        startupMaintenanceDecision.mode == AiStartupMaintenanceMode.calibration;
    if (!_isAiStartupWorkAllowed(generation)) {
      return;
    }
    _scheduleStartupMaintenance(
      activeModel: activeModel,
      backendType: selectedBackend,
      trigger: trigger,
      decision: startupMaintenanceDecision,
      generation: generation,
    );
    unawaited(_prepareInactiveBundledModels(activeModel.modelId));
    unawaited(
      AppDiagnosticsService.instance.logEvent(
        scope: 'ai.runtime',
        event: 'initialize_done',
        data: <String, Object?>{
          'activeModelId': activeModel.modelId,
          'activeModelDisplayName': activeModel.displayName,
          'activeModelFileName': activeModel.modelFileName,
          'selectedBackend': selectedBackend.value,
          'parallelSupported': _workScheduler.isParallelSupported,
          'startupMaintenanceScheduled': startupMaintenanceScheduled,
          'startupMaintenanceMode': startupMaintenanceDecision.mode.name,
          'startupMaintenanceDecision': startupMaintenanceDecision.reason,
          'startupMaintenanceCalibrationTrigger': trigger?.value,
          'appVersion': mindFlowAppVersion,
          'appBuildStamp': mindFlowBuildStamp,
          'runtimeCalibrationVersion': aiRuntimeCalibrationVersion,
          'notePromptVersion': aiPromptVersion,
          'nativeRuntimeInfo': nativeInfo,
        },
      ),
    );
  }

  void _scheduleStartupMaintenance({
    required AiManagedModel activeModel,
    required AiBackendType backendType,
    required AiCalibrationTrigger? trigger,
    required AiStartupMaintenanceDecision decision,
    required int generation,
  }) {
    if (!_isAiStartupWorkAllowed(generation)) {
      return;
    }
    if (!_autoScheduleStartupMaintenance) {
      unawaited(
        _diagnostics.logEvent(
          scope: 'ai.runtime',
          event: 'startup_maintenance_disabled',
          data: <String, Object?>{
            'activeModelId': activeModel.modelId,
            'backend': backendType.value,
            'calibrationTrigger': trigger?.value,
          },
        ),
      );
      return;
    }
    if (decision.mode != AiStartupMaintenanceMode.calibration ||
        trigger == null) {
      unawaited(
        _diagnostics.logEvent(
          scope: 'ai.runtime',
          event: 'startup_maintenance_skipped',
          data: <String, Object?>{
            'activeModelId': activeModel.modelId,
            'backend': backendType.value,
            'calibrationTrigger': trigger?.value,
            'reason': decision.reason,
          },
        ),
      );
      return;
    }
    _startupMaintenanceFuture ??= _runStartupMaintenance(
      activeModel: activeModel,
      backendType: backendType,
      trigger: trigger,
      generation: generation,
    );
  }

  Future<void> _runStartupMaintenance({
    required AiManagedModel activeModel,
    required AiBackendType backendType,
    required AiCalibrationTrigger? trigger,
    required int generation,
  }) async {
    final scheduledTrigger = trigger!;
    final quietPeriod = _startupMaintenanceRequiredQuietPeriod(trigger);
    await _diagnostics.logEvent(
      scope: 'ai.runtime',
      event: 'startup_maintenance_scheduled',
      data: <String, Object?>{
        'activeModelId': activeModel.modelId,
        'backend': backendType.value,
        'calibrationTrigger': scheduledTrigger.value,
        'mode': 'calibration',
        'initialDelayMs': _startupMaintenanceInitialDelay.inMilliseconds,
        'quietPeriodMs': quietPeriod.inMilliseconds,
      },
    );
    try {
      if (_startupMaintenanceInitialDelay > Duration.zero) {
        await Future<void>.delayed(_startupMaintenanceInitialDelay);
      }
      if (!_isAiStartupWorkAllowed(generation)) {
        await _diagnostics.logEvent(
          scope: 'ai.runtime',
          event: 'startup_maintenance_skipped',
          data: const <String, Object?>{
            'reason': 'ai_disabled_or_stale_generation',
          },
        );
        return;
      }
      String? lastWaitReason;
      while (true) {
        if (!_isAiStartupWorkAllowed(generation)) {
          await _diagnostics.logEvent(
            scope: 'ai.runtime',
            event: 'startup_maintenance_skipped',
            data: const <String, Object?>{
              'reason': 'ai_disabled_or_stale_generation',
            },
          );
          return;
        }
        final waitReason = _startupMaintenanceWaitReason(trigger: trigger);
        if (waitReason == null) {
          break;
        }
        if (waitReason != lastWaitReason) {
          lastWaitReason = waitReason;
          await _diagnostics.logEvent(
            scope: 'ai.runtime',
            event: 'startup_maintenance_waiting',
            data: <String, Object?>{
              'activeModelId': activeModel.modelId,
              'backend': backendType.value,
              'calibrationTrigger': scheduledTrigger.value,
              'reason': waitReason,
              'quietPeriodMs': quietPeriod.inMilliseconds,
            },
          );
        }
        await Future<void>.delayed(_startupMaintenancePollDelay);
      }
      await _diagnostics.logEvent(
        scope: 'ai.runtime',
        event: 'startup_maintenance_begin',
        data: <String, Object?>{
          'activeModelId': activeModel.modelId,
          'backend': backendType.value,
          'calibrationTrigger': scheduledTrigger.value,
          'mode': 'calibration',
          'quietPeriodMs': quietPeriod.inMilliseconds,
        },
      );
      final latestActiveModel = await repository.getActiveModel();
      if (latestActiveModel == null ||
          latestActiveModel.modelId != activeModel.modelId) {
        await _diagnostics.logEvent(
          scope: 'ai.runtime',
          event: 'startup_maintenance_skipped',
          data: <String, Object?>{
            'activeModelId': activeModel.modelId,
            'backend': backendType.value,
            'calibrationTrigger': scheduledTrigger.value,
            'reason': 'active_model_changed',
          },
        );
        return;
      }
      final latestSelection = await repository.getSelection(
        deviceKey: deviceKey,
        modelId: activeModel.modelId,
      );
      if (latestSelection == null) {
        await _diagnostics.logEvent(
          scope: 'ai.runtime',
          event: 'startup_maintenance_skipped',
          data: <String, Object?>{
            'activeModelId': activeModel.modelId,
            'backend': backendType.value,
            'calibrationTrigger': scheduledTrigger.value,
            'reason': 'selection_missing',
          },
        );
        return;
      }
      final latestTrigger = await _resolveCalibrationTrigger(
        activeModel.modelId,
        latestSelection,
      );
      final latestDecision = decideAiStartupMaintenance(
        aiEnabled: _aiEnabledResolver(),
        calibrationTrigger: latestTrigger,
        calibrationBlockedReason: _startupMaintenanceBlockedReason(
          activeModel.modelId,
          latestSelection,
          resolvedTrigger: latestTrigger,
        ),
      );
      if (latestDecision.mode != AiStartupMaintenanceMode.calibration) {
        await _diagnostics.logEvent(
          scope: 'ai.runtime',
          event: 'startup_maintenance_skipped',
          data: <String, Object?>{
            'activeModelId': activeModel.modelId,
            'backend': backendType.value,
            'calibrationTrigger': scheduledTrigger.value,
            'reason': latestDecision.reason,
          },
        );
        return;
      }
      if (latestTrigger != scheduledTrigger) {
        await _diagnostics.logEvent(
          scope: 'ai.runtime',
          event: 'startup_maintenance_skipped',
          data: <String, Object?>{
            'activeModelId': activeModel.modelId,
            'backend': backendType.value,
            'calibrationTrigger': scheduledTrigger.value,
            'reason': 'calibration_trigger_changed',
            'latestTrigger': latestTrigger?.value,
          },
        );
        return;
      }
      await runCalibration(
        trigger: scheduledTrigger,
        probeOnly: _shouldPreferProbeOnlyCalibration(activeModel.modelId),
      );
      await _diagnostics.logEvent(
        scope: 'ai.runtime',
        event: 'startup_maintenance_complete',
        data: <String, Object?>{
          'activeModelId': activeModel.modelId,
          'backend': backendType.value,
          'calibrationTrigger': scheduledTrigger.value,
          'mode': 'calibration',
          'quietPeriodMs': quietPeriod.inMilliseconds,
        },
      );
    } catch (error, stackTrace) {
      await _diagnostics.logError(
        scope: 'ai.runtime',
        event: 'startup_maintenance_failed',
        error: error,
        stackTrace: stackTrace,
        data: <String, Object?>{
          'activeModelId': activeModel.modelId,
          'backend': backendType.value,
          'calibrationTrigger': scheduledTrigger.value,
          'mode': 'calibration',
          'quietPeriodMs': quietPeriod.inMilliseconds,
        },
      );
    } finally {
      _startupMaintenanceFuture = null;
    }
  }

  Duration _startupMaintenanceRequiredQuietPeriod(
    AiCalibrationTrigger? trigger,
  ) {
    if (trigger == null) {
      return _startupMaintenanceInteractionQuietPeriod;
    }
    return _startupMaintenanceCalibrationQuietPeriod;
  }

  String? _startupMaintenanceWaitReason({
    required AiCalibrationTrigger? trigger,
  }) {
    if (_activeInferenceCount > 0) {
      return 'active_inference';
    }
    final now = DateTime.now();
    final quietPeriod = _startupMaintenanceRequiredQuietPeriod(trigger);
    if (now.difference(_lastUserInteractionAt) < quietPeriod) {
      return 'recent_user_interaction';
    }
    if (_runtimeRestUntil != null && now.isBefore(_runtimeRestUntil!)) {
      return 'runtime_rest';
    }
    if (_memoryPressureReleasePending) {
      return 'memory_pressure_release_pending';
    }
    if (_activeScenarioRunId != null) {
      return 'scenario_run_active';
    }
    final status = _workScheduler.currentStatus;
    if (status.activeWorkTypes.isNotEmpty) {
      return 'scheduler_active';
    }
    if (status.pendingInteractive > 0) {
      return 'pending_interactive';
    }
    if (status.pendingBackground > 0) {
      return 'pending_background';
    }
    if (status.backgroundManuallyPaused) {
      return 'background_paused';
    }
    return null;
  }

  Future<AiManagedModel> _ensureActiveModelInstalled({
    bool allowAutoInstall = true,
  }) async {
    await refreshInstalledModelStates();
    var activeModel = await repository.getActiveModel();
    if (activeModel == null) {
      final fallbackDefinition = _bestDefaultModelDefinitionForCurrentRuntime();
      await repository.setActiveModel(fallbackDefinition.modelId);
      activeModel = await repository.getActiveModel();
    }
    if (activeModel == null) {
      throw StateError('No AI model is available.');
    }
    final unsupportedReason = unsupportedReasonForModelIdInCurrentRuntime(
      modelId: activeModel.modelId,
      nativeRuntimeInfo: _nativeRuntimeInfo,
    );
    if (unsupportedReason != null) {
      final fallbackDefinition = _bestDefaultModelDefinitionForCurrentRuntime();
      await repository.recordEvent(
        deviceKey: deviceKey,
        modelId: activeModel.modelId,
        eventType: 'model_runtime_unsupported',
        details:
            'Falling back to ${fallbackDefinition.displayName} because ${activeModel.displayName} is not supported by the current native runtime.',
        failureReason: unsupportedReason,
      );
      if (fallbackDefinition.modelId != activeModel.modelId) {
        await repository.setActiveModel(fallbackDefinition.modelId);
        activeModel = await repository.getActiveModel();
      }
    }
    if (activeModel == null) {
      throw StateError('No supported AI model is available.');
    }
    final blockedDefaultBackendReason = _blockedBackendReason(
      modelId: activeModel.modelId,
      backendType: _defaultBackendForModelId(activeModel.modelId),
    );
    if (blockedDefaultBackendReason != null &&
        await _switchActiveModelAfterLiteRtFailure(
          failedModelId: activeModel.modelId,
          reason: blockedDefaultBackendReason,
          source: 'active_model_recovery',
        )) {
      activeModel = await repository.getActiveModel();
    }
    if (activeModel == null) {
      throw StateError('No fallback AI model is available.');
    }
    if (!await _hasPreparedLocalCopy(activeModel)) {
      if (!allowAutoInstall) {
        return activeModel;
      }
      final currentModel = activeModel;
      _throwIfManagedModelNotReadyForRuntimeUse(currentModel);
      try {
        await _prepareModelLocalCopy(
          currentModel,
          updateInstallState: !currentModel.isPreinstalled,
        );
        activeModel =
            await repository.getModelById(currentModel.modelId) ?? currentModel;
      } catch (error) {
        rethrow;
      }
    }
    return activeModel;
  }

  void _throwIfManagedModelNotReadyForRuntimeUse(AiManagedModel model) {
    if (model.installSource != AiModelInstallSource.appManagedDownload) {
      return;
    }

    switch (model.installState) {
      case AiModelInstallState.downloading:
        throw StateError(
          '${model.displayName} is still downloading. Wait for the download to finish in AI Settings before using chat.',
        );
      case AiModelInstallState.verifying:
        throw StateError(
          '${model.displayName} is still being verified. Wait for verification to finish in AI Settings before using chat.',
        );
      case AiModelInstallState.failed:
        if (!aiManagedModelHasConfiguredDownloadSource(model) &&
            model.modelId == _gemma3LiteRtModelId) {
          throw StateError(
            '${model.displayName} does not have a hosted download source configured in this build yet. See $mindFlowGemma31bModelInfoUrl for the Gemma 1B model page.',
          );
        }
        throw StateError(
          '${model.displayName} download failed. Retry the install from AI Settings before using chat.',
        );
      case AiModelInstallState.notDownloaded:
      case AiModelInstallState.downloaded:
        if (!aiManagedModelHasConfiguredDownloadSource(model) &&
            model.modelId == _gemma3LiteRtModelId) {
          throw StateError(
            '${model.displayName} does not have a hosted download source configured in this build yet. See $mindFlowGemma31bModelInfoUrl for the Gemma 1B model page.',
          );
        }
        throw StateError(
          '${model.displayName} is not installed yet. Download it from AI Settings or copy ${model.modelFileName} into app storage, then reopen the app.',
        );
      case AiModelInstallState.ready:
        return;
    }
  }

  AiManagedModelDefinition _bestDefaultModelDefinitionForCurrentRuntime() {
    final preferred = aiDefaultManagedModelDefinition;
    if (unsupportedReasonForModelIdInCurrentRuntime(
          modelId: preferred.modelId,
          nativeRuntimeInfo: _nativeRuntimeInfo,
        ) ==
        null) {
      return preferred;
    }
    for (final definition in aiAllManagedModelDefinitions) {
      if (unsupportedReasonForModelIdInCurrentRuntime(
            modelId: definition.modelId,
            nativeRuntimeInfo: _nativeRuntimeInfo,
          ) ==
          null) {
        return definition;
      }
    }
    return preferred;
  }

  Future<void> _reconcilePreferredActiveModel() async {
    final models = await repository.getModels();
    if (models.isEmpty) {
      return;
    }
    final activeModel = await repository.getActiveModel();
    final preferredModel = await repository.getUserPreferredModel();
    final targetModel = preferredModel != null &&
            await _isAutomaticallySelectableModel(preferredModel)
        ? preferredModel
        : await _bestAutomaticReadyModel(models);
    if (targetModel == null || activeModel?.modelId == targetModel.modelId) {
      return;
    }
    await repository.setActiveModel(targetModel.modelId);
    await repository.recordEvent(
      deviceKey: deviceKey,
      modelId: targetModel.modelId,
      eventType: preferredModel != null
          ? 'model_restored_from_user_preference'
          : 'model_auto_selected',
      details: preferredModel != null
          ? 'Restored ${targetModel.displayName} because it is the user-preferred model and is healthy again.'
          : 'Auto-selected ${targetModel.displayName} as the healthiest default local AI model.',
    );
  }

  Future<AiManagedModel?> _bestAutomaticReadyModel(
    List<AiManagedModel> models,
  ) async {
    final candidates = <AiManagedModel>[];
    for (final model in models) {
      if (await _isAutomaticallySelectableModel(model)) {
        candidates.add(model);
      }
    }
    if (candidates.isEmpty) {
      return null;
    }
    candidates.sort((left, right) {
      final byPriority = _automaticModelPriority(left)
          .compareTo(_automaticModelPriority(right));
      if (byPriority != 0) {
        return byPriority;
      }
      return left.displayName.compareTo(right.displayName);
    });
    return candidates.first;
  }

  Future<bool> _isAutomaticallySelectableModel(AiManagedModel model) async {
    if (unsupportedReasonForModelIdInCurrentRuntime(
          modelId: model.modelId,
          nativeRuntimeInfo: _nativeRuntimeInfo,
        ) !=
        null) {
      return false;
    }
    if (model.installSource == AiModelInstallSource.manualLocalFile) {
      if (!AiModelInstallState.isReady(model.installState)) {
        return false;
      }
      return (model.installedPath?.trim().isNotEmpty ?? false) &&
          await _hasPreparedLocalCopy(model);
    }
    if (model.isPreinstalled) {
      return true;
    }
    return AiModelInstallState.isReady(model.installState);
  }

  int _automaticModelPriority(AiManagedModel model) {
    return switch (model.modelId) {
      _gemma4LiteRtModelId => 0,
      _gemma3LiteRtModelId => 1,
      _gemma4ModelId => 2,
      _ => model.installSource == AiModelInstallSource.bundledAsset ? 3 : 4,
    };
  }

  Future<AiManagedModel> _ensureInstalledModelById(String modelId) async {
    await installModel(modelId);
    final model = await repository.getModelById(modelId);
    if (model == null) {
      throw StateError('Failed to prepare the requested AI model.');
    }
    return model;
  }

  Future<AiRuntimeSelectionRecord> _getOrCreateSelection(String modelId) async {
    final existing = await repository.getSelection(
      deviceKey: deviceKey,
      modelId: modelId,
    );
    if (existing != null) {
      final repairedBackend = _repairBackendForModelId(
        modelId,
        AiBackendType.fromValue(existing.selectedBackend),
      );
      final repairedRankedBackends = _repairRankedBackendsForModel(
        modelId,
        _decodeRankedBackends(existing.rankedBackendsJson),
      );
      final repairedManualOverride = _repairManualOverrideForModel(
        modelId,
        existing.manualOverrideBackend == null
            ? null
            : AiBackendType.fromValue(existing.manualOverrideBackend!),
      );
      final repairedRuntimeExecutor = !_isLiteRtModelId(modelId)
          ? null
          : _decodeLiteRtExecutorOrDefault(
              modelId: modelId,
              rawValue: existing.selectedRuntimeExecutor,
              event: 'invalid_selected_runtime_executor_value',
            );
      final needsRepair = repairedBackend.value != existing.selectedBackend ||
          repairedRuntimeExecutor?.value != existing.selectedRuntimeExecutor ||
          repairedManualOverride?.value != existing.manualOverrideBackend ||
          jsonEncode(
                repairedRankedBackends
                    .map((item) => item.value)
                    .toList(growable: false),
              ) !=
              existing.rankedBackendsJson;
      if (!needsRepair) {
        return existing;
      }
      await _persistSelection(
        modelId: modelId,
        selectedBackend: repairedBackend,
        rankedBackends: repairedRankedBackends,
        selectionReason: 'Repaired incompatible saved backend selection.',
        calibrationState: AiCalibrationState.fromValue(
          existing.calibrationState,
        ),
        performanceMode: AiPerformanceMode.fromValue(existing.performanceMode),
        manualOverrideBackend: repairedManualOverride,
        selectedRuntimeExecutor: repairedRuntimeExecutor,
        lastFallbackReason: existing.lastFallbackReason,
        lastBenchAt: existing.lastBenchAt,
        lastWarmAt: existing.lastWarmAt,
      );
      return (await repository.getSelection(
        deviceKey: deviceKey,
        modelId: modelId,
      ))!;
    }

    final defaultBackend = _defaultBackendForModelId(modelId);
    await _persistSelection(
      modelId: modelId,
      selectedBackend: defaultBackend,
      rankedBackends: <AiBackendType>[defaultBackend],
      selectionReason: 'Initialized backend from model runtime family.',
      calibrationState: AiCalibrationState.neverRun,
      performanceMode: AiPerformanceMode.balanced,
      manualOverrideBackend: null,
    );
    return (await repository.getSelection(
      deviceKey: deviceKey,
      modelId: modelId,
    ))!;
  }

  Future<AiCalibrationTrigger?> _resolveCalibrationTrigger(
      String modelId, AiRuntimeSelectionRecord selection,
      {bool consumeInterruptedRunningRecovery = false}) async {
    final currentState = AiCalibrationState.fromValue(
      selection.calibrationState,
    );
    if (currentState == AiCalibrationState.running) {
      if (consumeInterruptedRunningRecovery) {
        _startupCalibrationRecoveryAttemptedModelIds.add(modelId);
      }
      return AiCalibrationTrigger.backendFailure;
    }
    if (currentState == AiCalibrationState.failed) {
      return null;
    }
    if (currentState == AiCalibrationState.neverRun) {
      return AiCalibrationTrigger.firstLaunch;
    }
    if (selection.calibrationVersion != aiRuntimeCalibrationVersion) {
      return AiCalibrationTrigger.appUpdate;
    }
    final profiles = await _currentProfiles(modelId);
    if (profiles.isEmpty) {
      if (selection.lastBenchAt == null) {
        return null;
      }
      return AiCalibrationTrigger.osChange;
    }
    return null;
  }

  String? _startupMaintenanceBlockedReason(
    String modelId,
    AiRuntimeSelectionRecord selection, {
    required AiCalibrationTrigger? resolvedTrigger,
  }) {
    final currentState = AiCalibrationState.fromValue(
      selection.calibrationState,
    );
    if (currentState == AiCalibrationState.failed) {
      return 'failed_requires_manual_recheck';
    }
    return null;
  }

  Future<void> _prepareInactiveBundledModels(String activeModelId) async {
    final models = await repository.getModels();
    for (final model in models) {
      if (model.installSource != AiModelInstallSource.bundledAsset ||
          !model.isPreinstalled ||
          model.modelId == activeModelId) {
        continue;
      }
      try {
        await _prepareModelLocalCopy(model, updateInstallState: false);
      } catch (error) {
        await repository.recordEvent(
          deviceKey: deviceKey,
          modelId: model.modelId,
          eventType: 'model_prepare_failed',
          details:
              'Background local preparation failed for ${model.displayName}.',
          failureReason: '$error',
        );
      }
    }
  }

  Future<void> _prepareModelLocalCopy(
    AiManagedModel model, {
    required bool updateInstallState,
  }) async {
    await _ensureModelSupportedByCurrentRuntime(model);
    final trustedPath = await _trustedInstalledModelPath(model);
    if (trustedPath != null &&
        await _matchesExpectedInstalledModelFile(model, trustedPath)) {
      return;
    }

    if (updateInstallState) {
      await repository.setModelInstalled(
        modelId: model.modelId,
        installState: AiModelInstallState.verifying,
        installedPath: null,
        installedAt: model.installedAt,
        downloadStatusDetail: const Value('finishing_setup'),
      );
    }

    try {
      final localPath = switch (model.installSource) {
        AiModelInstallSource.manualLocalFile =>
          await _ensureManualLocalModelPath(model),
        AiModelInstallSource.appManagedDownload =>
          await _downloadManagedModel(model),
        _ => await orchestrator.ensureModelIsLocal(model.modelFileName),
      };
      if (model.installSource == AiModelInstallSource.appManagedDownload) {
        await _markManagedModelReady(model, installedPath: localPath);
      } else {
        await repository.setModelInstalled(
          modelId: model.modelId,
          installState: AiModelInstallState.ready,
          installedPath: localPath,
          installedAt: model.installedAt ?? DateTime.now(),
          downloadedBytes: const Value(null),
          downloadTotalBytes: const Value(null),
          downloadTaskId: const Value(null),
          downloadStagingPath: const Value(null),
          downloadStatusDetail: const Value(null),
        );
      }
    } catch (_) {
      if (updateInstallState) {
        await repository.setModelInstalled(
          modelId: model.modelId,
          installState: AiModelInstallState.failed,
          installedPath: null,
          installedAt: null,
          downloadTotalBytes: const Value(null),
          downloadTaskId: const Value(null),
          downloadStagingPath: const Value(null),
          downloadStatusDetail: const Value('download_failed'),
        );
      }
      rethrow;
    }
  }

  Future<bool> _hasPreparedLocalCopy(AiManagedModel model) async {
    if (_trustReadyPlaceholderInstalledPath(model)) {
      return true;
    }
    final trustedPath = await _trustedInstalledModelPath(model);
    if (trustedPath == null) {
      return false;
    }
    return _matchesExpectedInstalledModelFile(model, trustedPath);
  }

  Future<void> _refreshDownloadedManagedModels() async {
    final models = await repository.getModels();
    for (final model in models) {
      if (model.installSource != AiModelInstallSource.appManagedDownload) {
        continue;
      }
      await _runModelInstallOperation(model.modelId, () async {
        final latest = await repository.getModelById(model.modelId);
        if (latest != null) await _refreshDownloadedManagedModel(latest);
      });
    }
  }

  Future<void> _refreshDownloadedManagedModel(AiManagedModel model) async {
    if (_trustReadyPlaceholderInstalledPath(model)) {
      return;
    }
    if (_shouldUseAndroidManagedDownloadBridge &&
        await _refreshAndroidManagedDownload(model)) {
      return;
    }
    final expectedPath = await _expectedLocalModelPath(model.modelFileName);
    final tempPath = model.downloadStagingPath?.trim().isNotEmpty == true
        ? model.downloadStagingPath!.trim()
        : _downloadTempPath(expectedPath);
    if (await _matchesExpectedInstalledModelFile(model, expectedPath)) {
      if (!AiModelInstallState.isReady(model.installState) ||
          model.installedPath != expectedPath) {
        await repository.setModelInstalled(
          modelId: model.modelId,
          installState: AiModelInstallState.ready,
          installedPath: expectedPath,
          installedAt: model.installedAt ?? DateTime.now(),
          downloadedBytes: const Value(null),
          downloadTotalBytes: const Value(null),
          downloadTaskId: const Value(null),
          downloadStagingPath: const Value(null),
          downloadStatusDetail: const Value(null),
          downloadRetryCount: const Value(0),
        );
      }
      return;
    }
    if (await _recoverCompletedManagedDownloadFromStaging(model)) {
      return;
    }
    if (_activeManagedDownloadModelIds.contains(model.modelId)) {
      return;
    }
    final partialBytes = await _partialDownloadBytes(tempPath);
    if (partialBytes > 0) {
      if (model.installState != AiModelInstallState.failed ||
          model.downloadedBytes != partialBytes ||
          model.installedPath != null) {
        await repository.setModelInstalled(
          modelId: model.modelId,
          installState: AiModelInstallState.failed,
          installedPath: null,
          installedAt: null,
          downloadedBytes: Value(partialBytes),
          downloadTotalBytes: Value(
            model.downloadTotalBytes ?? model.expectedSizeBytes,
          ),
          downloadTaskId: const Value(null),
          downloadStagingPath: Value(tempPath),
          downloadStatusDetail: Value(
            model.downloadStatusDetail ?? 'download_interrupted',
          ),
        );
        final failedModel =
            await repository.getModelById(model.modelId) ?? model;
        if (await _maybeAutoRetryManagedDownload(
          failedModel,
          failureDetail:
              failedModel.downloadStatusDetail ?? 'download_interrupted',
        )) {
          return;
        }
      }
      return;
    }
    if (AiModelInstallState.isReady(model.installState) ||
        AiModelInstallState.isBusy(model.installState) ||
        model.installedPath != null ||
        (model.downloadedBytes ?? 0) > 0) {
      await repository.setModelInstalled(
        modelId: model.modelId,
        installState: AiModelInstallState.notDownloaded,
        installedPath: null,
        installedAt: null,
        downloadedBytes: const Value(null),
        downloadTotalBytes: const Value(null),
        downloadTaskId: const Value(null),
        downloadStagingPath: const Value(null),
        downloadStatusDetail: const Value(null),
        downloadRetryCount: const Value(0),
      );
    }
  }

  Future<void> _startManagedModelDownload(
    AiManagedModel model, {
    required int retryAttempt,
    bool allowMetered = false,
  }) async {
    _throwIfAiDisabled();
    requireManagedModelSha256(model.checksum);
    if (model.expectedSizeBytes <= 0) {
      throw const ManagedModelIntegrityException(
        'size_metadata_invalid',
        'This managed AI model is missing a valid expected size.',
      );
    }
    final bridge = _managedDownloadBridge;
    if (bridge == null) {
      await _prepareModelLocalCopy(model, updateInstallState: true);
      return;
    }
    final uri = await defaultAiManagedModelDownloadUriResolver(model);
    if (uri == null) {
      throw StateError(
        'No download source is configured for ${model.displayName}. Provide a download URI for ${model.modelId} before shipping this build. See $mindFlowGemma31bModelInfoUrl for the Gemma 1B model page.',
      );
    }
    requireSecureManagedModelDownloadUri(uri);
    await _deleteManagedDownloadArtifacts(
      model.modelFileName,
      downloadTaskId: model.downloadTaskId,
      downloadStagingPath: model.downloadStagingPath,
    );
    await repository.recordEvent(
      deviceKey: deviceKey,
      modelId: model.modelId,
      eventType: 'model_download_started',
      details: 'App-managed model download started for ${model.displayName}.',
    );
    final queued = await bridge.enqueueDownload(
      modelId: model.modelId,
      displayName: model.displayName,
      downloadUrl: uri.toString(),
      fileName: model.modelFileName,
      allowMetered: allowMetered,
    );
    if (queued == null) {
      await _prepareModelLocalCopy(model, updateInstallState: true);
      return;
    }
    await repository.setModelDownloadQueued(
      modelId: model.modelId,
      downloadTaskId: queued.downloadId,
      stagingPath: queued.stagingPath,
      downloadStatusDetail: 'queued',
      downloadRetryCount: retryAttempt,
    );
    await _syncManagedDownloadPollingState();
  }

  Future<bool> _refreshAndroidManagedDownload(AiManagedModel model) async {
    final bridge = _managedDownloadBridge;
    final downloadTaskId = model.downloadTaskId;
    if (bridge == null || downloadTaskId == null) {
      return false;
    }
    final status = await bridge.queryDownload(downloadTaskId);
    if (status == null) {
      return false;
    }
    if (status.state == AndroidManagedModelDownloadState.notFound) {
      return _recoverCompletedManagedDownloadFromStaging(model);
    }

    switch (status.state) {
      case AndroidManagedModelDownloadState.pending:
      case AndroidManagedModelDownloadState.running:
      case AndroidManagedModelDownloadState.paused:
        await repository.setModelInstalled(
          modelId: model.modelId,
          installState: AiModelInstallState.downloading,
          installedPath: null,
          installedAt: model.installedAt,
          downloadedBytes: Value(status.downloadedBytes),
          downloadTotalBytes: Value(
            status.totalBytes > 0 ? status.totalBytes : null,
          ),
          downloadTaskId: Value(downloadTaskId),
          downloadStagingPath: Value(
            status.localPath ?? model.downloadStagingPath,
          ),
          downloadStatusDetail: Value(
            status.statusDetail ?? model.downloadStatusDetail,
          ),
        );
        return true;
      case AndroidManagedModelDownloadState.successful:
        final existingFinalPath = await _expectedLocalModelPath(
          model.modelFileName,
        );
        if (await _matchesExpectedInstalledModelFile(
          model,
          existingFinalPath,
        )) {
          await _markManagedModelReady(
            model,
            installedPath: existingFinalPath,
          );
          return true;
        }
        final trustedFinalPath = await _trustedInstalledModelPath(model);
        if (trustedFinalPath != null &&
            await _matchesExpectedInstalledModelFile(
              model,
              trustedFinalPath,
            )) {
          await _markManagedModelReady(
            model,
            installedPath: trustedFinalPath,
          );
          return true;
        }
        final stagedPath =
            status.localPath ?? model.downloadStagingPath?.trim();
        if (stagedPath == null || stagedPath.isEmpty) {
          await repository.setModelInstalled(
            modelId: model.modelId,
            installState: AiModelInstallState.failed,
            installedPath: null,
            installedAt: null,
            downloadedBytes: Value(status.downloadedBytes),
            downloadTotalBytes: Value(
              status.totalBytes > 0 ? status.totalBytes : null,
            ),
            downloadTaskId: const Value(null),
            downloadStagingPath: const Value(null),
            downloadStatusDetail:
                const Value('download_failed_missing_staging'),
          );
          final failedModel =
              await repository.getModelById(model.modelId) ?? model;
          await _maybeAutoRetryManagedDownload(
            failedModel,
            failureDetail: 'download_failed_missing_staging',
          );
          return true;
        }
        try {
          await repository.setModelInstalled(
            modelId: model.modelId,
            installState: AiModelInstallState.verifying,
            installedPath: null,
            installedAt: model.installedAt,
            downloadedBytes: Value(
              status.totalBytes > 0
                  ? status.totalBytes
                  : status.downloadedBytes,
            ),
            downloadTotalBytes: Value(
              status.totalBytes > 0 ? status.totalBytes : null,
            ),
            downloadTaskId: const Value(null),
            downloadStagingPath: Value(stagedPath),
            downloadStatusDetail: const Value('finishing_setup'),
          );
          final finalPath = await _promoteManagedDownloadArtifact(
            model,
            stagedPath: stagedPath,
          );
          await _markManagedModelReady(
            model,
            installedPath: finalPath,
          );
          await repository.recordEvent(
            deviceKey: deviceKey,
            modelId: model.modelId,
            eventType: 'model_download_verified',
            details:
                'App-managed model download verified and staged for ${model.displayName}.',
          );
        } catch (error) {
          await repository.setModelInstalled(
            modelId: model.modelId,
            installState: AiModelInstallState.failed,
            installedPath: null,
            installedAt: null,
            downloadedBytes: Value(status.downloadedBytes),
            downloadTotalBytes: Value(
              status.totalBytes > 0 ? status.totalBytes : null,
            ),
            downloadTaskId: const Value(null),
            downloadStagingPath: Value(stagedPath),
            downloadStatusDetail: const Value('finishing_failed'),
          );
          await repository.recordEvent(
            deviceKey: deviceKey,
            modelId: model.modelId,
            eventType: 'model_download_failed',
            details:
                'App-managed model download verification failed for ${model.displayName}.',
            failureReason: _redactedModelInstallFailure(error),
          );
          final failedModel =
              await repository.getModelById(model.modelId) ?? model;
          await _maybeAutoRetryManagedDownload(
            failedModel,
            failureDetail: 'finishing_failed',
            failureReason: _redactedModelInstallFailure(error),
          );
        }
        return true;
      case AndroidManagedModelDownloadState.failed:
      case AndroidManagedModelDownloadState.canceled:
        await repository.setModelInstalled(
          modelId: model.modelId,
          installState: AiModelInstallState.failed,
          installedPath: null,
          installedAt: null,
          downloadedBytes: Value(status.downloadedBytes > 0
              ? status.downloadedBytes
              : model.downloadedBytes),
          downloadTotalBytes: Value(
            status.totalBytes > 0
                ? status.totalBytes
                : model.downloadTotalBytes,
          ),
          downloadTaskId: const Value(null),
          downloadStagingPath: Value(
            status.localPath ?? model.downloadStagingPath,
          ),
          downloadStatusDetail: Value(
            status.statusDetail ??
                (status.state == AndroidManagedModelDownloadState.canceled
                    ? 'download_canceled'
                    : model.downloadStatusDetail),
          ),
        );
        await repository.recordEvent(
          deviceKey: deviceKey,
          modelId: model.modelId,
          eventType: 'model_download_failed',
          details:
              'App-managed model download failed for ${model.displayName}.',
          failureReason: status.failureReason,
        );
        final failedModel =
            await repository.getModelById(model.modelId) ?? model;
        await _maybeAutoRetryManagedDownload(
          failedModel,
          failureDetail: status.statusDetail,
          failureReason: status.failureReason,
        );
        return true;
      case AndroidManagedModelDownloadState.notFound:
        return _recoverCompletedManagedDownloadFromStaging(model);
    }
  }

  Future<bool> _maybeAutoRetryManagedDownload(
    AiManagedModel model, {
    String? failureDetail,
    String? failureReason,
  }) async {
    if (!_aiEnabledResolver()) {
      unawaited(
        _diagnostics.logEvent(
          scope: 'ai.runtime',
          event: 'managed_download_retry_skipped',
          data: <String, Object?>{
            'reason': 'ai_disabled',
            'modelId': model.modelId,
          },
        ),
      );
      return false;
    }
    final stagedPath = model.downloadStagingPath;
    if (failureDetail == 'finishing_failed' &&
        stagedPath != null &&
        await _partialDownloadBytes(stagedPath) == model.expectedSizeBytes) {
      // Retry local finalization on refresh instead of discarding completed bytes.
      return false;
    }
    if (await _hasPreparedLocalCopy(model) ||
        !_isRetryableManagedDownloadFailure(
          failureDetail: failureDetail,
          failureReason: failureReason,
        ) ||
        model.downloadRetryCount >= _managedDownloadAutomaticRetryLimit) {
      return false;
    }
    final latestModel = await repository.getModelById(model.modelId) ?? model;
    await repository.recordEvent(
      deviceKey: deviceKey,
      modelId: latestModel.modelId,
      eventType: 'model_download_retry_scheduled',
      details:
          'Retrying ${latestModel.displayName} automatically after a transient managed download failure.',
      failureReason: failureReason ?? failureDetail,
    );
    try {
      await _startManagedModelDownload(
        latestModel,
        retryAttempt: latestModel.downloadRetryCount + 1,
      );
      return true;
    } catch (error) {
      await repository.recordEvent(
        deviceKey: deviceKey,
        modelId: latestModel.modelId,
        eventType: 'model_download_retry_failed',
        details:
            'Automatic retry could not restart ${latestModel.displayName}.',
        failureReason: _redactedModelInstallFailure(error),
      );
      return false;
    }
  }

  bool _isRetryableManagedDownloadFailure({
    String? failureDetail,
    String? failureReason,
  }) {
    final detail = failureDetail?.trim();
    final reason = failureReason?.trim();
    return detail == 'download_failed_http' ||
        detail == 'download_failed_unknown' ||
        detail == 'download_failed_cannot_resume' ||
        detail == 'download_interrupted' ||
        (detail == 'finishing_failed' &&
            reason != null &&
            reason.isNotEmpty &&
            !reason.contains('insufficient_space'));
  }

  Future<String> _downloadManagedModel(AiManagedModel model) async {
    await repository.setModelInstalled(
      modelId: model.modelId,
      installState: AiModelInstallState.downloading,
      installedPath: null,
      installedAt: model.installedAt,
      downloadedBytes: const Value(0),
      downloadTaskId: const Value(null),
      downloadStagingPath: const Value(null),
      downloadRetryCount: const Value(0),
    );
    await repository.recordEvent(
      deviceKey: deviceKey,
      modelId: model.modelId,
      eventType: 'model_download_started',
      details: 'App-managed model download started for ${model.displayName}.',
    );
    final targetPath = await _expectedLocalModelPath(model.modelFileName);
    _activeManagedDownloadModelIds.add(model.modelId);
    try {
      final downloadedPath = await _managedModelDownloader.downloadModel(
        model: model,
        targetPath: targetPath,
        onProgress: ({
          required int downloadedBytes,
          required int totalBytes,
        }) async {
          await repository.setModelDownloadProgress(
            modelId: model.modelId,
            downloadedBytes: downloadedBytes,
            downloadTotalBytes: totalBytes,
            downloadStatusDetail: 'downloading',
          );
        },
      );
      await _requireVerifiedManagedModelFile(
        model,
        downloadedPath,
        reuseCachedVerification: false,
        deleteInvalidArtifact: true,
      );
      await repository.setModelInstalled(
        modelId: model.modelId,
        installState: AiModelInstallState.verifying,
        installedPath: downloadedPath,
        installedAt: model.installedAt ?? DateTime.now(),
        downloadedBytes: Value(model.expectedSizeBytes),
        downloadTotalBytes: Value(model.expectedSizeBytes),
        downloadTaskId: const Value(null),
        downloadStagingPath: const Value(null),
        downloadStatusDetail: const Value('finishing_setup'),
        downloadRetryCount: const Value(0),
      );
      await repository.recordEvent(
        deviceKey: deviceKey,
        modelId: model.modelId,
        eventType: 'model_download_verified',
        details:
            'App-managed model download verified and staged for ${model.displayName}.',
      );
      return downloadedPath;
    } catch (error) {
      final partialBytes = await _partialDownloadBytes(
        _downloadTempPath(targetPath),
      );
      await repository.setModelInstalled(
        modelId: model.modelId,
        installState: AiModelInstallState.failed,
        installedPath: null,
        installedAt: null,
        downloadedBytes: Value(partialBytes > 0 ? partialBytes : null),
        downloadTotalBytes: Value(model.expectedSizeBytes),
        downloadTaskId: const Value(null),
        downloadStagingPath: Value(_downloadTempPath(targetPath)),
        downloadStatusDetail: const Value('download_failed'),
      );
      await repository.recordEvent(
        deviceKey: deviceKey,
        modelId: model.modelId,
        eventType: 'model_download_failed',
        details: 'App-managed model download failed for ${model.displayName}.',
        failureReason: _redactedModelInstallFailure(error),
      );
      rethrow;
    } finally {
      _activeManagedDownloadModelIds.remove(model.modelId);
    }
  }

  Future<bool> _recoverCompletedManagedDownloadFromStaging(
    AiManagedModel model,
  ) async {
    final existingFinalPath =
        await _expectedLocalModelPath(model.modelFileName);
    if (await _matchesExpectedInstalledModelFile(
      model,
      existingFinalPath,
    )) {
      await _markManagedModelReady(
        model,
        installedPath: existingFinalPath,
      );
      return true;
    }
    final trustedFinalPath = await _trustedInstalledModelPath(model);
    if (trustedFinalPath != null &&
        await _matchesExpectedInstalledModelFile(
          model,
          trustedFinalPath,
        )) {
      await _markManagedModelReady(
        model,
        installedPath: trustedFinalPath,
      );
      return true;
    }
    final stagedPath = model.downloadStagingPath?.trim();
    if (stagedPath == null || stagedPath.isEmpty) {
      return false;
    }
    try {
      final stagedFile = File(stagedPath);
      if (!await stagedFile.exists() ||
          (_modelFileMatcherOverride == null &&
              await stagedFile.length() != model.expectedSizeBytes)) {
        return false;
      }
      await repository.setModelInstalled(
        modelId: model.modelId,
        installState: AiModelInstallState.verifying,
        installedPath: null,
        installedAt: model.installedAt,
        downloadedBytes: Value(model.expectedSizeBytes),
        downloadTotalBytes: Value(model.expectedSizeBytes),
        downloadTaskId: const Value(null),
        downloadStagingPath: Value(stagedPath),
        downloadStatusDetail: const Value('finishing_setup'),
      );
      final finalPath = await _promoteManagedDownloadArtifact(
        model,
        stagedPath: stagedPath,
      );
      await _markManagedModelReady(
        model,
        installedPath: finalPath,
      );
      await repository.recordEvent(
        deviceKey: deviceKey,
        modelId: model.modelId,
        eventType: 'model_download_recovered_after_restart',
        details:
            'Recovered a completed managed download for ${model.displayName} from the staging file after app restart.',
      );
      return true;
    } catch (error) {
      await repository.setModelInstalled(
        modelId: model.modelId,
        installState: AiModelInstallState.failed,
        installedPath: null,
        installedAt: null,
        downloadedBytes: Value(model.expectedSizeBytes),
        downloadTotalBytes: Value(model.expectedSizeBytes),
        downloadTaskId: const Value(null),
        downloadStagingPath: Value(stagedPath),
        downloadStatusDetail: const Value('finishing_failed'),
      );
      await repository.recordEvent(
        deviceKey: deviceKey,
        modelId: model.modelId,
        eventType: 'model_download_failed',
        details:
            'Recovering a completed managed download failed for ${model.displayName}.',
        failureReason: _redactedModelInstallFailure(error),
      );
      final failedModel = await repository.getModelById(model.modelId) ?? model;
      await _maybeAutoRetryManagedDownload(
        failedModel,
        failureDetail: 'finishing_failed',
        failureReason: _redactedModelInstallFailure(error),
      );
      return true;
    }
  }

  Future<void> _refreshManualLocalModels() async {
    final models = await repository.getModels();
    for (final model in models) {
      if (model.installSource != AiModelInstallSource.manualLocalFile) {
        continue;
      }
      final detectedPath = await _detectManualLocalModelPath(model);
      if (detectedPath != null) {
        if (!AiModelInstallState.isReady(model.installState) ||
            model.installedPath != detectedPath) {
          await repository.setModelInstalled(
            modelId: model.modelId,
            installState: AiModelInstallState.ready,
            installedPath: detectedPath,
            installedAt: model.installedAt ?? DateTime.now(),
            downloadedBytes: const Value(null),
            downloadTaskId: const Value(null),
            downloadStagingPath: const Value(null),
          );
        }
        continue;
      }
      if (AiModelInstallState.isReady(model.installState) ||
          model.installedPath != null) {
        await repository.setModelInstalled(
          modelId: model.modelId,
          installState: AiModelInstallState.notDownloaded,
          installedPath: null,
          installedAt: null,
          downloadedBytes: const Value(null),
          downloadTotalBytes: const Value(null),
          downloadTaskId: const Value(null),
          downloadStagingPath: const Value(null),
          downloadStatusDetail: const Value(null),
        );
      }
    }
  }

  Future<String> _ensureManualLocalModelPath(AiManagedModel model) async {
    final detectedPath = await _detectManualLocalModelPath(model);
    if (detectedPath != null) {
      return detectedPath;
    }
    final expectedPath = await _expectedLocalModelPath(model.modelFileName);
    throw StateError(
      'Local model file not found for ${model.displayName}. Copy ${model.modelFileName} to $expectedPath and tap Verify in AI Settings.',
    );
  }

  Future<String?> _detectManualLocalModelPath(AiManagedModel model) async {
    final detectorOverride = _manualLocalModelDetector;
    if (detectorOverride != null) {
      return detectorOverride(model);
    }
    if (Platform.isWindows) {
      final devPath = _expectedWindowsDevModelPath(model.modelFileName);
      if (await _matchesExpectedModelFile(devPath, model.expectedSizeBytes)) {
        return devPath;
      }
    }
    final expectedPath = await _expectedLocalModelPath(model.modelFileName);
    if (await _matchesExpectedModelFile(
      expectedPath,
      model.expectedSizeBytes,
    )) {
      return expectedPath;
    }
    return null;
  }

  Future<String?> _trustedInstalledModelPath(AiManagedModel model) async {
    final installedPath = model.installedPath?.trim();
    if (installedPath == null || installedPath.isEmpty) {
      return null;
    }

    final expectedPath = await _expectedLocalModelPath(model.modelFileName);
    if (_pathsMatch(installedPath, expectedPath)) {
      return expectedPath;
    }

    if (model.installSource == AiModelInstallSource.appManagedDownload) {
      return null;
    }

    if (Platform.isWindows) {
      final devPath = _expectedWindowsDevModelPath(model.modelFileName);
      if (_pathsMatch(installedPath, devPath)) {
        return devPath;
      }
    }

    try {
      final installedFile = File(installedPath);
      if (await installedFile.exists() &&
          p.basename(installedPath) == model.modelFileName) {
        return installedPath;
      }
    } catch (_) {
      return null;
    }

    return null;
  }

  bool _trustReadyPlaceholderInstalledPath(AiManagedModel model) {
    return _trustAppManagedReadyPlaceholderFiles &&
        model.installSource == AiModelInstallSource.appManagedDownload &&
        AiModelInstallState.isReady(model.installState) &&
        (model.installedPath?.trim().isNotEmpty ?? false);
  }

  String _expectedWindowsDevModelPath(String modelFileName) {
    return p.join(r'C:\NoteAppProject\assets\models', modelFileName);
  }

  bool _pathsMatch(String left, String right) {
    return _normalizeManagedModelPath(left) ==
        _normalizeManagedModelPath(right);
  }

  String _normalizeManagedModelPath(String path) {
    final normalized = p.normalize(path.trim());
    return Platform.isWindows ? normalized.toLowerCase() : normalized;
  }

  String _redactedModelInstallFailure(Object error) {
    if (error is ManagedModelIntegrityException) {
      return error.code;
    }
    final message = error.toString().toLowerCase();
    if (message.contains('no download source is configured')) {
      return 'download_source_unavailable';
    }
    if (message.contains('sha-256')) {
      return 'checksum_mismatch';
    }
    if (message.contains('expected model size')) {
      return 'size_mismatch';
    }
    if (message.contains('local model file not found')) {
      return 'local_model_missing';
    }
    if (message.contains('could not be trusted')) {
      return 'untrusted_installed_path';
    }
    return error.runtimeType.toString();
  }

  Future<File> _experimentalGemmaVulkanStateFile(String modelId) async {
    final baseDir = await getApplicationDocumentsDirectory();
    final runtimeStateDir = Directory(
      p.join(baseDir.path, 'ai_runtime_state', 'gpu_policy'),
    );
    if (!runtimeStateDir.existsSync()) {
      runtimeStateDir.createSync(recursive: true);
    }
    return File(p.join(runtimeStateDir.path, '$modelId.json'));
  }

  Future<Map<String, dynamic>> _readExperimentalGemmaVulkanState(
    String modelId,
  ) async {
    final stateFile = await _experimentalGemmaVulkanStateFile(modelId);
    if (!stateFile.existsSync()) {
      return <String, dynamic>{};
    }
    try {
      final decoded = jsonDecode(await stateFile.readAsString());
      if (decoded is Map<String, dynamic>) {
        return decoded;
      }
    } catch (_) {
      // Treat invalid state files as empty and overwrite on next write.
    }
    return <String, dynamic>{};
  }

  Future<void> _writeExperimentalGemmaVulkanState(
    String modelId,
    Map<String, dynamic> state,
  ) async {
    final stateFile = await _experimentalGemmaVulkanStateFile(modelId);
    await stateFile.writeAsString(jsonEncode(state));
  }

  bool _isExperimentalGemmaVulkanEnabledSync(String modelId) {
    return _experimentalGemmaVulkanEnabledCache[modelId] == true;
  }

  Set<AiBackendType> _decodeAutoDisabledRiskyBackends(
    String modelId,
    Map<String, dynamic> state,
  ) {
    final raw = state['autoDisabledRiskyBackends'];
    if (raw is! Iterable) {
      return <AiBackendType>{};
    }
    final disabled = <AiBackendType>{};
    for (final item in raw) {
      final backendType = _decodePersistedBackendOrNull(
        item?.toString(),
        modelId: modelId,
        event: 'invalid_auto_disabled_backend_value',
      );
      if (backendType == null || backendType.isCpuFallback) {
        continue;
      }
      disabled.add(backendType);
    }
    return disabled;
  }

  Future<Set<AiBackendType>> _loadAutoDisabledRiskyBackends(
    String modelId,
  ) async {
    final cached = _autoDisabledRiskyBackendsCache[modelId];
    if (cached != null) {
      return cached;
    }
    final state = await _readExperimentalGemmaVulkanState(modelId);
    final disabled = _decodeAutoDisabledRiskyBackends(modelId, state);
    _autoDisabledRiskyBackendsCache[modelId] = disabled;
    return disabled;
  }

  bool _isRiskyBackendAutoDisabledSync(
    String modelId,
    AiBackendType backendType,
  ) {
    return _autoDisabledRiskyBackendsCache[modelId]?.contains(backendType) ==
        true;
  }

  String _autoDisabledRiskyBackendReason(AiBackendType backendType) {
    return switch (backendType) {
      AiBackendType.llamaVulkan => _gemma4VulkanAutoDisabledReason,
      AiBackendType.androidQnnNpu => _gemma4QnnAutoDisabledReason,
      _ => _experimentalGemmaVulkanAutoDisabledReason,
    };
  }

  Future<bool> _loadExperimentalGemmaVulkanEnabled(String modelId) async {
    if (_experimentalGemmaVulkanEnabledCache.containsKey(modelId)) {
      return _experimentalGemmaVulkanEnabledCache[modelId] == true;
    }
    final state = await _readExperimentalGemmaVulkanState(modelId);
    final enabled = state['allowExperimentalGemmaVulkan'] == true;
    _experimentalGemmaVulkanEnabledCache[modelId] = enabled;
    return enabled;
  }

  Future<void> _persistExperimentalGemmaVulkanEnabled(
    String modelId,
    bool enabled,
  ) async {
    final state = await _readExperimentalGemmaVulkanState(modelId);
    state['allowExperimentalGemmaVulkan'] = enabled;
    state['updatedAt'] = DateTime.now().toIso8601String();
    if (!enabled) {
      state.remove('pendingBackend');
      state.remove('pendingStartedAt');
    }
    await _writeExperimentalGemmaVulkanState(modelId, state);
    _experimentalGemmaVulkanEnabledCache[modelId] = enabled;
  }

  AiBackendType _decodePersistedBackendOrCpu(
    String? rawValue, {
    required String modelId,
    required String event,
  }) {
    final decoded = _decodePersistedBackendOrNull(
      rawValue,
      modelId: modelId,
      event: event,
    );
    return decoded == null
        ? _defaultBackendForModelId(modelId)
        : _repairBackendForModelId(modelId, decoded);
  }

  AiBackendType? _decodePersistedBackendOrNull(
    String? rawValue, {
    required String modelId,
    required String event,
  }) {
    final normalized = rawValue?.trim();
    if (normalized == null || normalized.isEmpty) {
      return null;
    }
    final decoded = AiBackendType.tryFromValue(normalized);
    if (decoded != null) {
      return decoded;
    }
    unawaited(
      AppDiagnosticsService.instance.logEvent(
        scope: 'ai.runtime',
        event: event,
        data: <String, Object?>{
          'modelId': modelId,
          'rawBackendValue': normalized,
          'fallbackBackend': _defaultBackendForModelId(modelId).value,
        },
      ),
    );
    return null;
  }

  bool _shouldGuardRiskyGemmaBackend({
    required String modelId,
    required AiBackendType backendType,
  }) {
    return Platform.isAndroid &&
        modelId == _gemma4ModelId &&
        !backendType.isCpuFallback &&
        !_isRiskyBackendAutoDisabledSync(modelId, backendType);
  }

  Future<void> _armExperimentalGpuRiskMarker(
    String modelId,
    AiBackendType backendType,
  ) async {
    if (!_shouldGuardRiskyGemmaBackend(
      modelId: modelId,
      backendType: backendType,
    )) {
      return;
    }
    final state = await _readExperimentalGemmaVulkanState(modelId);
    state['pendingBackend'] = backendType.value;
    state['pendingStartedAt'] = DateTime.now().toIso8601String();
    await _writeExperimentalGemmaVulkanState(modelId, state);
  }

  Future<void> _clearExperimentalGpuRiskMarker(String modelId) async {
    final state = await _readExperimentalGemmaVulkanState(modelId);
    if (!state.containsKey('pendingBackend') &&
        !state.containsKey('pendingStartedAt')) {
      return;
    }
    state.remove('pendingBackend');
    state.remove('pendingStartedAt');
    await _writeExperimentalGemmaVulkanState(modelId, state);
  }

  Future<bool> _recoverUnfinishedRiskyBackendSession(String modelId) async {
    if (modelId != _gemma4ModelId) {
      return false;
    }
    final state = await _readExperimentalGemmaVulkanState(modelId);
    final pendingBackendValue = state['pendingBackend']?.toString();
    final pendingBackend = pendingBackendValue == null
        ? null
        : _decodePersistedBackendOrNull(
            pendingBackendValue,
            modelId: modelId,
            event: 'invalid_pending_backend_value',
          );
    final experimentalEnabled = state['allowExperimentalGemmaVulkan'] == true;
    _experimentalGemmaVulkanEnabledCache[modelId] = experimentalEnabled;
    final disabledBackends = _decodeAutoDisabledRiskyBackends(modelId, state);
    _autoDisabledRiskyBackendsCache[modelId] = disabledBackends;
    if (pendingBackend == null || pendingBackend.isCpuFallback) {
      return false;
    }

    disabledBackends.add(pendingBackend);
    state['autoDisabledRiskyBackends'] =
        disabledBackends.map((item) => item.value).toList(growable: false);
    if (pendingBackend == AiBackendType.llamaVulkan && experimentalEnabled) {
      state['allowExperimentalGemmaVulkan'] = false;
    }
    state.remove('pendingBackend');
    state.remove('pendingStartedAt');
    state['updatedAt'] = DateTime.now().toIso8601String();
    await _writeExperimentalGemmaVulkanState(modelId, state);
    if (pendingBackend == AiBackendType.llamaVulkan && experimentalEnabled) {
      _experimentalGemmaVulkanEnabledCache[modelId] = false;
    }
    _autoDisabledRiskyBackendsCache[modelId] = disabledBackends;

    final failureReason =
        pendingBackend == AiBackendType.llamaVulkan && experimentalEnabled
            ? _experimentalGemmaVulkanAutoDisabledReason
            : _autoDisabledRiskyBackendReason(pendingBackend);

    await repository.recordEvent(
      deviceKey: deviceKey,
      modelId: modelId,
      backendType: pendingBackend,
      eventType: 'risky_backend_auto_disabled',
      details: failureReason,
      failureReason: failureReason,
    );
    unawaited(
      AppDiagnosticsService.instance.logEvent(
        scope: 'ai.runtime',
        event: 'risky_backend_auto_disabled',
        data: <String, Object?>{
          'modelId': modelId,
          'backend': pendingBackend.value,
          'reason': failureReason,
        },
      ),
    );
    return true;
  }

  Future<AiRuntimeSelectionRecord> _forceCpuSelectionAfterRiskyBackendRecovery(
    String modelId,
  ) async {
    await repository.deleteProfilesForModel(
      deviceKey: deviceKey,
      modelId: modelId,
    );
    final existing = await repository.getSelection(
      deviceKey: deviceKey,
      modelId: modelId,
    );
    final performanceMode = existing == null
        ? AiPerformanceMode.balanced
        : AiPerformanceMode.fromValue(existing.performanceMode);
    final disabledBackends = await _loadAutoDisabledRiskyBackends(modelId);
    final failureReason = disabledBackends.contains(AiBackendType.llamaVulkan)
        ? _gemma4VulkanAutoDisabledReason
        : disabledBackends.contains(AiBackendType.androidQnnNpu)
            ? _gemma4QnnAutoDisabledReason
            : _experimentalGemmaVulkanAutoDisabledReason;
    await _persistSelection(
      modelId: modelId,
      selectedBackend: AiBackendType.llamaCpu,
      rankedBackends: const <AiBackendType>[AiBackendType.llamaCpu],
      selectionReason: failureReason,
      calibrationState: AiCalibrationState.neverRun,
      performanceMode: performanceMode,
      manualOverrideBackend: null,
      lastFallbackReason: failureReason,
      lastBenchAt: existing?.lastBenchAt,
      lastWarmAt: existing?.lastWarmAt,
    );
    return (await repository.getSelection(
      deviceKey: deviceKey,
      modelId: modelId,
    ))!;
  }

  Future<T> _runWithExperimentalGpuGuard<T>({
    required String modelId,
    required AiBackendType backendType,
    required Future<T> Function() operation,
  }) async {
    final shouldGuard = _shouldGuardRiskyGemmaBackend(
      modelId: modelId,
      backendType: backendType,
    );
    if (!shouldGuard) {
      return operation();
    }
    await _armExperimentalGpuRiskMarker(modelId, backendType);
    try {
      final result = await operation();
      await _clearExperimentalGpuRiskMarker(modelId);
      return result;
    } catch (_) {
      await _clearExperimentalGpuRiskMarker(modelId);
      rethrow;
    }
  }

  Future<String> _expectedLocalModelPath(String modelFileName) async {
    final supportDir = await getApplicationSupportDirectory();
    return p.join(supportDir.path, 'models', modelFileName);
  }

  AndroidManagedModelDownloadBridge? get _managedDownloadBridge {
    final bridge = _androidManagedModelDownloadBridge;
    if (bridge == null || !bridge.supportsPlatform || !_isAndroidRuntime) {
      return null;
    }
    return bridge;
  }

  bool get _shouldUseAndroidManagedDownloadBridge =>
      _managedDownloadBridge != null;

  String _downloadTempPath(String modelPath) => '$modelPath.download';

  Future<int> _partialDownloadBytes(String tempPath) async {
    final file = File(tempPath);
    if (!await file.exists()) {
      return 0;
    }
    return file.length();
  }

  Future<void> _deleteManagedModelFiles(
    String modelFileName, {
    int? downloadTaskId,
    String? downloadStagingPath,
  }) async {
    final targetPath = await _expectedLocalModelPath(modelFileName);
    final tempPath = _downloadTempPath(targetPath);
    final bridge = _managedDownloadBridge;
    if (bridge != null && downloadTaskId != null) {
      await bridge.cancelDownload(
        downloadId: downloadTaskId,
        stagingPath: downloadStagingPath,
      );
    } else if (bridge != null && downloadStagingPath != null) {
      await bridge.deleteStagingArtifact(downloadStagingPath);
    }
    await orchestrator.removeLocalModelCopy(modelFileName);
    final tempFile = File(tempPath);
    if (await tempFile.exists()) {
      await tempFile.delete();
    }
  }

  Future<void> _deleteManagedDownloadArtifacts(
    String modelFileName, {
    int? downloadTaskId,
    String? downloadStagingPath,
  }) async {
    final targetPath = await _expectedLocalModelPath(modelFileName);
    final tempPath = _downloadTempPath(targetPath);
    final bridge = _managedDownloadBridge;
    if (bridge != null && downloadTaskId != null) {
      await bridge.cancelDownload(
        downloadId: downloadTaskId,
        stagingPath: downloadStagingPath,
      );
    } else if (bridge != null && downloadStagingPath != null) {
      await bridge.deleteStagingArtifact(downloadStagingPath);
    }
    final tempFile = File(tempPath);
    if (await tempFile.exists()) {
      await tempFile.delete();
    }
  }

  Future<String> _promoteManagedDownloadArtifact(
    AiManagedModel model, {
    required String stagedPath,
  }) async {
    final stagedFile = File(stagedPath);
    if (!await stagedFile.exists()) {
      throw StateError(
        'Downloaded ${model.displayName}, but the staged artifact was missing.',
      );
    }
    final elapsed = Stopwatch()..start();
    await _setManagedModelInstallStage(model, 'verifying_download', elapsed);
    var verification = await _requireVerifiedManagedModelFile(
      model,
      stagedPath,
      allowStagingPath: true,
      reuseCachedVerification: false,
      deleteInvalidArtifact: true,
    );
    final targetPath = await _expectedLocalModelPath(model.modelFileName);
    final targetFile = File(targetPath);
    await targetFile.parent.create(recursive: true);
    var copied = false;
    try {
      await stagedFile.rename(targetPath);
    } on FileSystemException {
      final tempPath = _downloadTempPath(targetPath);
      if (p.equals(p.normalize(stagedPath), p.normalize(tempPath))) {
        rethrow;
      }
      await _setManagedModelInstallStage(model, 'copying_model', elapsed);
      await copyManagedModelFile(
        stagedPath,
        tempPath,
        onProgress: (bytes) {
          unawaited(_diagnostics.logEvent(
            scope: 'ai.runtime',
            event: 'managed_model_copy_progress',
            data: <String, Object?>{
              'modelId': model.modelId,
              'copiedBytes': bytes,
              'totalBytes': model.expectedSizeBytes,
              'elapsedMs': elapsed.elapsedMilliseconds,
            },
          ));
        },
      );
      await _setManagedModelInstallStage(model, 'verifying_copy', elapsed);
      verification = await _requireVerifiedManagedModelFile(
        model,
        tempPath,
        allowStagingPath: true,
        reuseCachedVerification: false,
        deleteInvalidArtifact: true,
      );
      await File(tempPath).rename(targetPath);
      copied = true;
    }
    if (_modelFileMatcherOverride == null) {
      await _managedModelArtifactVerifier.persistVerifiedDigest(
        spec: _managedModelArtifactSpec(model),
        filePath: targetPath,
        trustedRootPaths: await _managedModelTrustedRootPaths(),
        verifiedSha256: verification.sha256,
      );
    }
    if (copied) {
      try {
        await stagedFile.delete();
      } on FileSystemException {
        // The verified final artifact can recover ready state after restart.
      }
    }
    await _diagnostics.logEvent(
      scope: 'ai.runtime',
      event: 'managed_model_install_complete',
      data: <String, Object?>{
        'modelId': model.modelId,
        'elapsedMs': elapsed.elapsedMilliseconds,
        'copiedAcrossStorage': copied,
      },
    );
    return p.normalize(targetPath);
  }

  Future<void> _setManagedModelInstallStage(
    AiManagedModel model,
    String stage,
    Stopwatch elapsed,
  ) async {
    await repository.setModelInstalled(
      modelId: model.modelId,
      installState: AiModelInstallState.verifying,
      installedAt: model.installedAt,
      downloadStatusDetail: Value(stage),
    );
    await _diagnostics.logEvent(
      scope: 'ai.runtime',
      event: 'managed_model_install_stage',
      data: <String, Object?>{
        'modelId': model.modelId,
        'stage': stage,
        'totalBytes': model.expectedSizeBytes,
        'elapsedMs': elapsed.elapsedMilliseconds,
      },
    );
  }

  Future<void> _markManagedModelReady(
    AiManagedModel model, {
    required String installedPath,
  }) async {
    await _requireVerifiedManagedModelFile(model, installedPath);
    await repository.setModelInstalled(
      modelId: model.modelId,
      installState: AiModelInstallState.ready,
      installedPath: installedPath,
      installedAt: model.installedAt ?? DateTime.now(),
      downloadedBytes: const Value(null),
      downloadTotalBytes: const Value(null),
      downloadTaskId: const Value(null),
      downloadStagingPath: const Value(null),
      downloadStatusDetail: const Value(null),
      downloadRetryCount: const Value(0),
    );
  }

  Future<void> _syncManagedDownloadPollingState() async {
    if (_isDisposed) {
      _managedDownloadPollTimer?.cancel();
      _managedDownloadPollTimer = null;
      return;
    }
    if (!_shouldUseAndroidManagedDownloadBridge) {
      _managedDownloadPollTimer?.cancel();
      _managedDownloadPollTimer = null;
      return;
    }
    final models = await repository.getModels();
    final hasQueuedDownloads = models.any(
      (model) =>
          model.installSource == AiModelInstallSource.appManagedDownload &&
          model.downloadTaskId != null &&
          AiModelInstallState.isBusy(model.installState),
    );
    if (!hasQueuedDownloads) {
      _managedDownloadPollTimer?.cancel();
      _managedDownloadPollTimer = null;
      return;
    }
    _managedDownloadPollTimer ??= Timer.periodic(
      _managedDownloadPollInterval,
      (_) {
        if (_isDisposed) {
          _managedDownloadPollTimer?.cancel();
          _managedDownloadPollTimer = null;
          return;
        }
        unawaited(
          _aiEnabledResolver()
              ? refreshInstalledModelStates()
              : reconcileActiveManagedDownloadsWhileDisabled(),
        );
      },
    );
  }

  void dispose() {
    if (_isDisposed) {
      return;
    }
    _isDisposed = true;
    _managedDownloadPollTimer?.cancel();
    _managedDownloadPollTimer = null;
  }

  Future<void> _ensureModelSupportedByCurrentRuntime(
    AiManagedModel model,
  ) async {
    final unsupportedReason = unsupportedReasonForModelIdInCurrentRuntime(
      modelId: model.modelId,
      nativeRuntimeInfo: _nativeRuntimeInfo,
    );
    if (unsupportedReason == null) {
      return;
    }
    await repository.recordEvent(
      deviceKey: deviceKey,
      modelId: model.modelId,
      eventType: 'model_runtime_unsupported',
      details:
          '${model.displayName} is blocked because the current native runtime does not support it.',
      failureReason: unsupportedReason,
    );
    throw StateError(unsupportedReason);
  }

  ManagedModelArtifactSpec _managedModelArtifactSpec(AiManagedModel model) {
    return ManagedModelArtifactSpec(
      modelId: model.modelId,
      fileName: model.modelFileName,
      runtimeCompatibilityVersion: model.runtimeCompatibilityVersion,
      expectedSizeBytes: model.expectedSizeBytes,
      checksum: model.checksum,
    );
  }

  Future<List<String>> _managedModelTrustedRootPaths() async {
    final expectedModelPath = await _expectedLocalModelPath('managed.model');
    final roots = <String>{p.dirname(expectedModelPath)};
    if (_isAndroidRuntime) {
      try {
        final externalRoot = await getExternalStorageDirectory();
        if (externalRoot != null) {
          roots.add(
            p.join(externalRoot.path, 'Download', 'managed_models'),
          );
        }
      } catch (_) {
        // The app-private support root remains available.
      }
      try {
        final cacheRoot = await getTemporaryDirectory();
        roots.add(p.join(cacheRoot.path, 'managed_models'));
      } catch (_) {
        // DownloadManager cannot use the cache fallback if it is unavailable.
      }
    }
    return roots.toList(growable: false);
  }

  Future<VerifiedManagedModelArtifact> _requireVerifiedManagedModelFile(
    AiManagedModel model,
    String filePath, {
    bool allowStagingPath = false,
    bool reuseCachedVerification = true,
    bool deleteInvalidArtifact = false,
  }) async {
    final baseName = p.basename(filePath);
    final matchesName = allowStagingPath
        ? RegExp(
              '^${RegExp.escape(model.modelFileName)}(?:-[1-9][0-9]*)?\\.download\$',
            ).stringMatch(baseName) ==
            baseName
        : baseName == model.modelFileName;
    if (!matchesName) {
      throw const ManagedModelIntegrityException(
        'path_untrusted',
        'The managed AI model artifact is outside app-owned storage.',
      );
    }
    final matcherOverride = _modelFileMatcherOverride;
    if (matcherOverride != null) {
      final matched = await matcherOverride(filePath, model.expectedSizeBytes);
      if (!matched) {
        throw const ManagedModelIntegrityException(
          'size_mismatch',
          'The managed AI model artifact has an unexpected size.',
        );
      }
      return const VerifiedManagedModelArtifact(
        sha256: 'test-verifier-override',
        sizeBytes: 0,
        modifiedMilliseconds: 0,
        usedCachedVerification: false,
      );
    }
    return _managedModelArtifactVerifier.verify(
      spec: _managedModelArtifactSpec(model),
      filePath: filePath,
      trustedRootPaths: await _managedModelTrustedRootPaths(),
      reuseCachedVerification: reuseCachedVerification,
      deleteInvalidArtifact: deleteInvalidArtifact,
    );
  }

  Future<bool> _matchesExpectedInstalledModelFile(
    AiManagedModel model,
    String filePath,
  ) async {
    if (model.installSource != AiModelInstallSource.appManagedDownload) {
      return _matchesExpectedModelFile(filePath, model.expectedSizeBytes);
    }
    try {
      await _requireVerifiedManagedModelFile(
        model,
        filePath,
        deleteInvalidArtifact: true,
      );
      return true;
    } on ManagedModelIntegrityException catch (error) {
      if (error.code != 'artifact_missing') {
        await repository.recordEvent(
          deviceKey: deviceKey,
          modelId: model.modelId,
          eventType: 'model_integrity_failed',
          details:
              'The app-managed model was blocked because integrity verification failed.',
          failureReason: error.code,
        );
      }
      return false;
    } catch (_) {
      await repository.recordEvent(
        deviceKey: deviceKey,
        modelId: model.modelId,
        eventType: 'model_integrity_failed',
        details:
            'The app-managed model was blocked because integrity verification could not finish.',
        failureReason: 'verification_io_failed',
      );
      return false;
    }
  }

  Future<bool> _matchesExpectedModelFile(
    String filePath,
    int expectedSize,
  ) async {
    final matcherOverride = _modelFileMatcherOverride;
    if (matcherOverride != null) {
      return matcherOverride(filePath, expectedSize);
    }
    final file = File(filePath);
    if (!await file.exists()) {
      return false;
    }
    if (expectedSize <= 0) {
      return true;
    }
    final actualSize = await file.length();
    return matchesExpectedOrAcceptedAiModelSize(
      modelFileName: p.basename(filePath),
      actualSize: actualSize,
      expectedSize: expectedSize,
    );
  }

  Future<void> _runCalibrationInternal({
    required AiCalibrationTrigger trigger,
    String? targetModelId,
    required bool probeOnly,
    required bool allowFullBenchmark,
    required AiRuntimeBenchmarkScope benchmarkScope,
    int? jobGeneration,
  }) async {
    final calibrationGeneration = jobGeneration ?? _runtimeJobGeneration;
    await repository.ensureBundledModelsSeeded();
    final activeModel = targetModelId == null
        ? await _ensureActiveModelInstalled()
        : await _ensureInstalledModelById(targetModelId);
    if (trigger == AiCalibrationTrigger.manualRerun) {
      _clearTemporaryBackendBlocksForModel(activeModel.modelId);
    }
    if (_isRuntimeJobStale(calibrationGeneration)) {
      return;
    }
    final selection = await _getOrCreateSelection(activeModel.modelId);
    final performanceMode = AiPerformanceMode.fromValue(
      selection.performanceMode,
    );
    final manualOverride = selection.manualOverrideBackend == null
        ? null
        : AiBackendType.fromValue(selection.manualOverrideBackend!);
    final effectiveProbeOnly = probeOnly ||
        (!allowFullBenchmark &&
            _shouldPreferProbeOnlyCalibration(activeModel.modelId));
    final standardRuntimeProfile = _buildRuntimeProfileForRequest(
      baseProfile: _standardRuntimeProfile,
      modelFileName: activeModel.modelFileName,
      selection: selection,
    );
    unawaited(
      AppDiagnosticsService.instance.logEvent(
        scope: 'ai.calibration',
        event: 'start',
        data: <String, Object?>{
          'trigger': trigger.value,
          'probeOnly': effectiveProbeOnly,
          'requestedProbeOnly': probeOnly,
          'allowFullBenchmark': allowFullBenchmark,
          'benchmarkScope': benchmarkScope.name,
          'modelId': activeModel.modelId,
          'modelFileName': activeModel.modelFileName,
          'performanceMode': performanceMode.value,
          'manualOverride': manualOverride?.value,
        },
      ),
    );

    final selectedBackend = _defaultBackendForModelId(activeModel.modelId);
    await _persistSelection(
      modelId: activeModel.modelId,
      selectedBackend: selectedBackend,
      rankedBackends: <AiBackendType>[selectedBackend],
      selectionReason: 'AI optimizing in background.',
      calibrationState: AiCalibrationState.running,
      performanceMode: performanceMode,
      manualOverrideBackend: manualOverride,
      lastBenchAt: selection.lastBenchAt,
      lastWarmAt: selection.lastWarmAt,
    );

    final profiles = <_ProfileSnapshot>[];
    final currentProfiles = {
      for (final profile in await _currentProfiles(activeModel.modelId))
        profile.backendType: profile,
    };
    final artifactManifest = repository.decodeArtifactManifest(activeModel);

    for (final backend in _candidateBackendsForModel(activeModel.modelId)) {
      final blockedReason = _blockedBackendReason(
        modelId: activeModel.modelId,
        backendType: backend,
      );
      if (blockedReason != null) {
        final blockedProfile = _ProfileSnapshot(
          backendType: backend,
          available: true,
          compatible: false,
          successful: false,
          loadMs: 0,
          promptMs: 0,
          firstTokenMs: 0,
          decodeMsPerToken: 0,
          realisticCaseMs: 0,
          memoryMb: 0,
          stabilityPenalty: 0,
          thermalPenalty: 0,
          score: _unusableBackendScore,
          failureReason: blockedReason,
        );
        profiles.add(blockedProfile);
        await _persistProfile(activeModel.modelId, blockedProfile);
        unawaited(
          AppDiagnosticsService.instance.logEvent(
            scope: 'ai.calibration',
            event: 'backend_blocked',
            data: <String, Object?>{
              'modelId': activeModel.modelId,
              'modelDisplayName': activeModel.displayName,
              'backend': backend.value,
              'reason': blockedReason,
            },
          ),
        );
        continue;
      }

      final artifactAsset = artifactManifest[backend];
      final artifactFileName = _resolveArtifactFileName(
        fallbackModelFileName: activeModel.modelFileName,
        artifactAssetPath: artifactAsset,
        installSource: activeModel.installSource,
      );

      if (artifactFileName == null) {
        final unavailableProfile = _ProfileSnapshot(
          backendType: backend,
          available: false,
          compatible: false,
          successful: false,
          loadMs: 0,
          promptMs: 0,
          firstTokenMs: 0,
          decodeMsPerToken: 0,
          realisticCaseMs: 0,
          memoryMb: 0,
          stabilityPenalty: 0,
          thermalPenalty: 0,
          score: _unusableBackendScore,
          failureReason: _missingBackendReason(backend),
        );
        profiles.add(unavailableProfile);
        await _persistProfile(activeModel.modelId, unavailableProfile);
        continue;
      }

      final probe = await _runMaintenance(
        AiWorkType.benchmark,
        () => orchestrator.probeBackend(
          modelFileName: artifactFileName,
          backendType: backend,
          runtimeProfileOverride: standardRuntimeProfile,
        ),
      );
      if (_isRuntimeJobStale(calibrationGeneration)) {
        return;
      }
      unawaited(
        AppDiagnosticsService.instance.logEvent(
          scope: 'ai.calibration',
          event: 'probe_result',
          data: <String, Object?>{
            'modelId': activeModel.modelId,
            'backend': backend.value,
            'artifactFileName': artifactFileName,
            'detectedGpuFamily': detectAndroidGpuFamilyFromProbe(probe).name,
            'probe': probe,
          },
        ),
      );
      final available = probe['available'] == true;
      final compatible = probe['compatible'] == true;
      final failureReason = backendProbeFailureReason(
        backendType: backend,
        probe: probe,
      );
      final requestedRuntimeExecutor = liteRtRuntimeExecutorFromProfile(
        backendType: backend,
        runtimeProfile: standardRuntimeProfile,
      );
      final profileRuntimeProfile = backend == AiBackendType.androidLiteRtLm
          ? standardRuntimeProfile
          : null;
      final actualRuntimeExecutor = normalizeLiteRtRuntimeExecutor(
        probe['selectedRuntimeBackend'],
      );
      final lowerFailureReason = failureReason.toLowerCase();
      final probeSucceeded = probe['successful'] == true;
      final hardLiteRtEngineCreateFailure =
          backend == AiBackendType.androidLiteRtLm &&
              !probeSucceeded &&
              _looksLikeLiteRtEngineCreateFailureText(lowerFailureReason);

      if (!available || !compatible) {
        if (hardLiteRtEngineCreateFailure) {
          await _temporarilyBlockBackend(
            modelId: activeModel.modelId,
            backendType: backend,
            reason: failureReason,
          );
        }
        final effectiveFailureReason = hardLiteRtEngineCreateFailure
            ? _blockedBackendReason(
                  modelId: activeModel.modelId,
                  backendType: backend,
                ) ??
                failureReason
            : failureReason;
        final profile = _ProfileSnapshot(
          backendType: backend,
          runtimeExecutor: requestedRuntimeExecutor,
          runtimeProfile: profileRuntimeProfile,
          requestedRuntimeExecutor: requestedRuntimeExecutor,
          actualRuntimeExecutor: actualRuntimeExecutor,
          available: available,
          compatible: compatible,
          successful: false,
          loadMs: 0,
          promptMs: 0,
          firstTokenMs: 0,
          decodeMsPerToken: 0,
          realisticCaseMs: 0,
          memoryMb: _asDouble(probe['memoryMb']),
          stabilityPenalty: 0,
          thermalPenalty: 0,
          score: _unusableBackendScore,
          failureReason: effectiveFailureReason,
        );
        profiles.add(profile);
        await _persistProfile(activeModel.modelId, profile);
        continue;
      }

      if (hardLiteRtEngineCreateFailure) {
        await _temporarilyBlockBackend(
          modelId: activeModel.modelId,
          backendType: backend,
          reason: failureReason,
        );
        final blockedReason = _blockedBackendReason(
              modelId: activeModel.modelId,
              backendType: backend,
            ) ??
            failureReason;
        final profile = _ProfileSnapshot(
          backendType: backend,
          runtimeExecutor: requestedRuntimeExecutor,
          runtimeProfile: profileRuntimeProfile,
          requestedRuntimeExecutor: requestedRuntimeExecutor,
          actualRuntimeExecutor: actualRuntimeExecutor,
          available: true,
          compatible: false,
          successful: false,
          loadMs: 0,
          promptMs: 0,
          firstTokenMs: 0,
          decodeMsPerToken: 0,
          realisticCaseMs: 0,
          memoryMb: _asDouble(probe['memoryMb']),
          stabilityPenalty: 0,
          thermalPenalty: 0,
          score: _unusableBackendScore,
          failureReason: blockedReason,
        );
        profiles.add(profile);
        await _persistProfile(activeModel.modelId, profile);
        continue;
      }

      final probeBlockedReason = _probeBlockedBackendReason(
        modelId: activeModel.modelId,
        backendType: backend,
        probe: probe,
      );
      if (probeBlockedReason != null) {
        final profile = _ProfileSnapshot(
          backendType: backend,
          runtimeExecutor: requestedRuntimeExecutor,
          runtimeProfile: profileRuntimeProfile,
          requestedRuntimeExecutor: requestedRuntimeExecutor,
          actualRuntimeExecutor: actualRuntimeExecutor,
          available: true,
          compatible: false,
          successful: false,
          loadMs: 0,
          promptMs: 0,
          firstTokenMs: 0,
          decodeMsPerToken: 0,
          realisticCaseMs: 0,
          memoryMb: _asDouble(probe['memoryMb']),
          stabilityPenalty: 0,
          thermalPenalty: 0,
          score: _unusableBackendScore,
          failureReason: probeBlockedReason,
        );
        profiles.add(profile);
        await _persistProfile(activeModel.modelId, profile);
        unawaited(
          AppDiagnosticsService.instance.logEvent(
            scope: 'ai.calibration',
            event: 'backend_family_blocked',
            data: <String, Object?>{
              'modelId': activeModel.modelId,
              'modelDisplayName': activeModel.displayName,
              'backend': backend.value,
              'reason': probeBlockedReason,
              'detectedGpuFamily': detectAndroidGpuFamilyFromProbe(probe).name,
              'probe': probe,
            },
          ),
        );
        continue;
      }

      if (effectiveProbeOnly) {
        final existing = currentProfiles[backend];
        final profile = _ProfileSnapshot(
          backendType: backend,
          runtimeExecutor: actualRuntimeExecutor ??
              existing?.runtimeExecutor ??
              requestedRuntimeExecutor,
          runtimeProfile: existing?.runtimeProfile ?? profileRuntimeProfile,
          requestedRuntimeExecutor:
              existing?.requestedRuntimeExecutor ?? requestedRuntimeExecutor,
          actualRuntimeExecutor:
              actualRuntimeExecutor ?? existing?.actualRuntimeExecutor,
          available: true,
          compatible: true,
          successful: existing?.successful ?? false,
          loadMs: existing?.loadMs ?? 0,
          promptMs: existing?.promptMs ?? 0,
          firstTokenMs: existing?.firstTokenMs ?? 0,
          decodeMsPerToken: existing?.decodeMsPerToken ?? 0,
          realisticCaseMs: existing?.realisticCaseMs ?? 0,
          memoryMb: existing?.memoryMb ?? _asDouble(probe['memoryMb']),
          stabilityPenalty: existing?.stabilityPenalty ?? 0,
          thermalPenalty: existing?.thermalPenalty ?? 0,
          score: existing?.score ?? _unusableBackendScore,
          failureReason: existing?.failureReason,
        );
        final rescored = profile.copyWith(
          score: _scoreProfile(profile, performanceMode),
        );
        profiles.add(rescored);
        await _persistProfile(activeModel.modelId, rescored);
        continue;
      }

      if (backend == AiBackendType.androidLiteRtLm &&
          benchmarkScope == AiRuntimeBenchmarkScope.quick) {
        for (final executor in _liteRtBenchmarkExecutorsForModel(
          activeModel.modelId,
        )) {
          final executorRuntimeProfile = overrideLiteRtExecutorInRuntimeProfile(
            standardRuntimeProfile,
            executor,
          );
          final measured = await _benchmarkCandidate(
            modelId: activeModel.modelId,
            modelFileName: artifactFileName,
            backendType: backend,
            performanceMode: performanceMode,
            runtimeProfileOverride: executorRuntimeProfile,
            probeMemoryMb: _asDouble(probe['memoryMb']),
            expectedModelSizeBytes: activeModel.expectedSizeBytes,
            benchmarkScope: benchmarkScope,
            bestSuccessfulProfileSoFar: _bestSuccessfulProfileFromSnapshots(
              profiles,
            ),
          );
          if (_isRuntimeJobStale(calibrationGeneration)) {
            return;
          }
          profiles.add(measured);
        }
        continue;
      }

      final measured = await _benchmarkCandidate(
        modelId: activeModel.modelId,
        modelFileName: artifactFileName,
        backendType: backend,
        performanceMode: performanceMode,
        runtimeProfileOverride: standardRuntimeProfile,
        probeMemoryMb: _asDouble(probe['memoryMb']),
        expectedModelSizeBytes: activeModel.expectedSizeBytes,
        benchmarkScope: benchmarkScope,
        bestSuccessfulProfileSoFar: _bestSuccessfulProfileFromSnapshots(
          profiles,
        ),
      );
      if (_isRuntimeJobStale(calibrationGeneration)) {
        return;
      }
      profiles.add(measured);
    }

    if (_isRuntimeJobStale(calibrationGeneration)) {
      return;
    }

    final allProfilesUnusable = profiles.isNotEmpty &&
        profiles.every(
          (profile) => !profile.available || !profile.compatible,
        );
    final blockedDefaultBackendReason = _blockedBackendReason(
      modelId: activeModel.modelId,
      backendType: _defaultBackendForModelId(activeModel.modelId),
    );
    if (allProfilesUnusable &&
        blockedDefaultBackendReason != null &&
        await _switchActiveModelAfterLiteRtFailure(
          failedModelId: activeModel.modelId,
          reason: blockedDefaultBackendReason,
          source: 'calibration',
        )) {
      return;
    }

    final decision = _chooseBackend(
      modelId: activeModel.modelId,
      profiles: profiles,
      performanceMode: performanceMode,
      manualOverride: manualOverride,
    );
    final decisionBlockedReason = _blockedBackendReason(
      modelId: activeModel.modelId,
      backendType: decision.selectedBackend,
    );
    final benchAt = DateTime.now();
    await _persistSelection(
      modelId: activeModel.modelId,
      selectedBackend: decision.selectedBackend,
      rankedBackends: decision.rankedBackends,
      selectionReason: decisionBlockedReason ?? decision.reason,
      calibrationState: AiCalibrationState.ready,
      performanceMode: performanceMode,
      manualOverrideBackend: decision.manualOverrideBackend,
      selectedRuntimeExecutor: decision.selectedRuntimeExecutor,
      lastFallbackReason: decisionBlockedReason,
      lastBenchAt: benchAt,
      lastWarmAt: selection.lastWarmAt,
    );
    await _clearPersistedNoteRoutePolicy(
      modelId: activeModel.modelId,
      reason: effectiveProbeOnly
          ? 'Successful compatibility recheck cleared the saved note route override.'
          : 'Successful benchmark calibration cleared the saved note route override.',
    );
    await _updateParallelSupport(activeModel, decision.selectedBackend);

    await repository.recordEvent(
      deviceKey: deviceKey,
      modelId: activeModel.modelId,
      backendType: decision.selectedBackend,
      eventType: 'calibration',
      details: effectiveProbeOnly
          ? 'Compatibility recheck finished after ${trigger.value}.'
          : '${benchmarkScopeLabel(benchmarkScope)} finished after ${trigger.value}.',
    );
    unawaited(
      AppDiagnosticsService.instance.logEvent(
        scope: 'ai.calibration',
        event: 'done',
        data: <String, Object?>{
          'trigger': trigger.value,
          'probeOnly': effectiveProbeOnly,
          'requestedProbeOnly': probeOnly,
          'allowFullBenchmark': allowFullBenchmark,
          'benchmarkScope': benchmarkScope.name,
          'modelId': activeModel.modelId,
          'selectedBackend': decision.selectedBackend.value,
          'rankedBackends': decision.rankedBackends
              .map((item) => item.value)
              .toList(growable: false),
          'selectionReason': decision.reason,
        },
      ),
    );

    if (decisionBlockedReason == null &&
        _activeInferenceCount == 0 &&
        !_isRuntimeJobStale(calibrationGeneration)) {
      await _warmBackend(
        modelFileName: activeModel.modelFileName,
        backendType: decision.selectedBackend,
      );
    }
  }

  Future<_ProfileSnapshot> _benchmarkCandidate({
    required String modelId,
    required String modelFileName,
    required AiBackendType backendType,
    required AiPerformanceMode performanceMode,
    required String runtimeProfileOverride,
    required double probeMemoryMb,
    required int expectedModelSizeBytes,
    required AiRuntimeBenchmarkScope benchmarkScope,
    required _ProfileSnapshot? bestSuccessfulProfileSoFar,
  }) async {
    final benchmarkPlan = buildAiRuntimeBenchmarkPlan(
      expectedModelSizeBytes: expectedModelSizeBytes,
      scope: benchmarkScope,
    );
    final requestedRuntimeExecutor = liteRtRuntimeExecutorFromProfile(
      backendType: backendType,
      runtimeProfile: runtimeProfileOverride,
    );
    final profileRuntimeProfile = backendType == AiBackendType.androidLiteRtLm
        ? runtimeProfileOverride
        : null;
    final skippedBenchmarkReason = benchmarkPlan.kind ==
            AiRuntimeBenchmarkPlanKind.core
        ? 'Skipped in the quick speed benchmark plan for very large models.'
        : 'Skipped in the current ${benchmarkPlan.scopeLabel.toLowerCase()} plan.';
    await _runMaintenance(AiWorkType.benchmark, _unloadAllRuntimeModels);
    final loadWatch = Stopwatch()..start();
    final warmed = await _runWithExperimentalGpuGuard(
      modelId: modelId,
      backendType: backendType,
      operation: () => _runMaintenance(
        AiWorkType.warmup,
        () => orchestrator.warmModel(
          modelFileName: modelFileName,
          backendType: backendType,
          runtimeProfileOverride: runtimeProfileOverride,
        ),
      ),
    );
    loadWatch.stop();
    if (!warmed) {
      final failedProfile = _ProfileSnapshot(
        backendType: backendType,
        runtimeExecutor: requestedRuntimeExecutor,
        runtimeProfile: profileRuntimeProfile,
        requestedRuntimeExecutor: requestedRuntimeExecutor,
        actualRuntimeExecutor: null,
        available: true,
        compatible: true,
        successful: false,
        loadMs: loadWatch.elapsedMilliseconds,
        promptMs: 0,
        firstTokenMs: 0,
        decodeMsPerToken: 0,
        realisticCaseMs: 0,
        memoryMb: probeMemoryMb,
        stabilityPenalty: 1,
        thermalPenalty: 0,
        score: _unusableBackendScore,
        failureReason: 'The backend could not load the model.',
      );
      await _persistProfile(modelId, failedProfile);
      return failedProfile;
    }

    if (backendType == AiBackendType.androidLiteRtLm &&
        benchmarkScope == AiRuntimeBenchmarkScope.quick) {
      return _benchmarkLiteRtQuickCandidate(
        modelId: modelId,
        modelFileName: modelFileName,
        backendType: backendType,
        performanceMode: performanceMode,
        runtimeProfileOverride: runtimeProfileOverride,
        probeMemoryMb: probeMemoryMb,
        loadMs: loadWatch.elapsedMilliseconds,
      );
    }

    final tinyRefineMaxTokens = _benchmarkMaxTokens(
      defaultTokens: _tinyRefineBenchmarkCase.maxGenTokens,
      expectedModelSizeBytes: expectedModelSizeBytes,
      veryLargeCap: 16,
      largeCap: 20,
      benchmarkScope: benchmarkScope,
    );
    final passiveRefineMaxTokens = _benchmarkMaxTokens(
      defaultTokens: _passiveRefineBenchmarkCase.maxGenTokens,
      expectedModelSizeBytes: expectedModelSizeBytes,
      veryLargeCap: 24,
      largeCap: 32,
      benchmarkScope: benchmarkScope,
    );
    final actionableRefineMaxTokens = _benchmarkMaxTokens(
      defaultTokens: _actionableRefineBenchmarkCase.maxGenTokens,
      expectedModelSizeBytes: expectedModelSizeBytes,
      veryLargeCap: 16,
      largeCap: 24,
      benchmarkScope: benchmarkScope,
    );
    final chatMaxTokens = _benchmarkMaxTokens(
      defaultTokens: _chatFirstTokenBenchmarkCase.maxGenTokens,
      expectedModelSizeBytes: expectedModelSizeBytes,
      veryLargeCap: 12,
      largeCap: 16,
      benchmarkScope: benchmarkScope,
    );
    final actionExtractMaxTokens = _benchmarkMaxTokens(
      defaultTokens: _actionExtractBenchmarkCase.maxGenTokens,
      expectedModelSizeBytes: expectedModelSizeBytes,
      veryLargeCap: 24,
      largeCap: 32,
      benchmarkScope: benchmarkScope,
    );
    final ocrActionExtractMaxTokens = _benchmarkMaxTokens(
      defaultTokens: _ocrActionExtractBenchmarkCase.maxGenTokens,
      expectedModelSizeBytes: expectedModelSizeBytes,
      veryLargeCap: 40,
      largeCap: 56,
      benchmarkScope: benchmarkScope,
    );

    final tinyRefineResult = benchmarkPlan.includeTinyRefine
        ? await _runWithExperimentalGpuGuard(
            modelId: modelId,
            backendType: backendType,
            operation: () => _runMaintenance(
              AiWorkType.benchmark,
              () => orchestrator.benchmarkBackend(
                modelFileName: modelFileName,
                backendType: backendType,
                operationMode: _tinyRefineBenchmarkCase.operationMode,
                prompt: _tinyRefineBenchmarkCase.prompt,
                maxGenTokens: tinyRefineMaxTokens,
                runtimeProfileOverride: runtimeProfileOverride,
              ),
            ),
          )
        : buildSkippedBenchmarkPayload(
            benchmarkCase: _tinyRefineBenchmarkCase,
            reason: skippedBenchmarkReason,
          );
    final passiveRefineResult = benchmarkPlan.includePassiveRefine
        ? await _runWithExperimentalGpuGuard(
            modelId: modelId,
            backendType: backendType,
            operation: () => _runMaintenance(
              AiWorkType.benchmark,
              () => orchestrator.benchmarkBackend(
                modelFileName: modelFileName,
                backendType: backendType,
                operationMode: _passiveRefineBenchmarkCase.operationMode,
                prompt: _passiveRefineBenchmarkCase.prompt,
                maxGenTokens: passiveRefineMaxTokens,
                runtimeProfileOverride: runtimeProfileOverride,
              ),
            ),
          )
        : buildSkippedBenchmarkPayload(
            benchmarkCase: _passiveRefineBenchmarkCase,
            reason: skippedBenchmarkReason,
          );
    final actionableRefineResult = benchmarkPlan.includeActionableRefine
        ? await _runWithExperimentalGpuGuard(
            modelId: modelId,
            backendType: backendType,
            operation: () => _runMaintenance(
              AiWorkType.benchmark,
              () => orchestrator.benchmarkBackend(
                modelFileName: modelFileName,
                backendType: backendType,
                operationMode: _actionableRefineBenchmarkCase.operationMode,
                prompt: _actionableRefineBenchmarkCase.prompt,
                maxGenTokens: actionableRefineMaxTokens,
                runtimeProfileOverride: runtimeProfileOverride,
              ),
            ),
          )
        : buildSkippedBenchmarkPayload(
            benchmarkCase: _actionableRefineBenchmarkCase,
            reason: skippedBenchmarkReason,
          );
    final chatFirstTokenResult = benchmarkPlan.includeChatFirstToken
        ? await _runWithExperimentalGpuGuard(
            modelId: modelId,
            backendType: backendType,
            operation: () => _runMaintenance(
              AiWorkType.benchmark,
              () => orchestrator.benchmarkBackend(
                modelFileName: modelFileName,
                backendType: backendType,
                operationMode: _chatFirstTokenBenchmarkCase.operationMode,
                prompt: _chatFirstTokenBenchmarkCase.prompt,
                maxGenTokens: chatMaxTokens,
                runtimeProfileOverride: runtimeProfileOverride,
              ),
            ),
          )
        : buildSkippedBenchmarkPayload(
            benchmarkCase: _chatFirstTokenBenchmarkCase,
            reason: skippedBenchmarkReason,
          );
    final preExtractMemoryMb = _largestDouble(<double>[
      probeMemoryMb,
      _asDouble(tinyRefineResult['memoryMb']),
      _asDouble(passiveRefineResult['memoryMb']),
      _asDouble(actionableRefineResult['memoryMb']),
      _asDouble(chatFirstTokenResult['memoryMb']),
    ]);
    final shortenQuickBenchmark = benchmarkPlan.includeActionExtract &&
        bestSuccessfulProfileSoFar != null &&
        shouldStopQuickBenchmarkEarly(
          benchmarkScope: benchmarkScope,
          performanceMode: performanceMode,
          incumbentScore: bestSuccessfulProfileSoFar.score,
          loadMs: loadWatch.elapsedMilliseconds,
          firstTokenMs: _asInt(chatFirstTokenResult['firstTokenMs']),
          decodeMsPerToken: _asDouble(chatFirstTokenResult['decodeMsPerToken']),
          memoryMb: preExtractMemoryMb,
        );
    final actionExtractResult = benchmarkPlan.includeActionExtract
        ? shortenQuickBenchmark
            ? buildProxyBenchmarkPayload(
                benchmarkCase: _actionExtractBenchmarkCase,
                reason: buildQuickBenchmarkShortenedNote(),
                proxyTotalMs: _asInt(actionableRefineResult['totalMs']),
                memoryMb: preExtractMemoryMb,
              )
            : await _runWithExperimentalGpuGuard(
                modelId: modelId,
                backendType: backendType,
                operation: () => _runMaintenance(
                  AiWorkType.benchmark,
                  () => orchestrator.benchmarkBackend(
                    modelFileName: modelFileName,
                    backendType: backendType,
                    operationMode: _actionExtractBenchmarkCase.operationMode,
                    prompt: _actionExtractBenchmarkCase.prompt,
                    maxGenTokens: actionExtractMaxTokens,
                    runtimeProfileOverride: runtimeProfileOverride,
                  ),
                ),
              )
        : buildSkippedBenchmarkPayload(
            benchmarkCase: _actionExtractBenchmarkCase,
            reason: skippedBenchmarkReason,
          );
    final ocrActionExtractResult = benchmarkPlan.includeOcrActionExtract
        ? await _runWithExperimentalGpuGuard(
            modelId: modelId,
            backendType: backendType,
            operation: () => _runMaintenance(
              AiWorkType.benchmark,
              () => orchestrator.benchmarkBackend(
                modelFileName: modelFileName,
                backendType: backendType,
                operationMode: _ocrActionExtractBenchmarkCase.operationMode,
                prompt: _ocrActionExtractBenchmarkCase.prompt,
                maxGenTokens: ocrActionExtractMaxTokens,
                runtimeProfileOverride: runtimeProfileOverride,
              ),
            ),
          )
        : buildSkippedBenchmarkPayload(
            benchmarkCase: _ocrActionExtractBenchmarkCase,
            reason: skippedBenchmarkReason,
          );
    final timingResult = selectBenchmarkTimingPayloadForProfile(
      tinyRefineResult: tinyRefineResult,
      passiveRefineResult: passiveRefineResult,
      actionableRefineResult: actionableRefineResult,
      chatFirstTokenResult: chatFirstTokenResult,
      actionExtractResult: actionExtractResult,
      ocrActionExtractResult: ocrActionExtractResult,
    );
    final timingSource = benchmarkTimingPayloadSourceForProfile(
      tinyRefineResult: tinyRefineResult,
      passiveRefineResult: passiveRefineResult,
      actionableRefineResult: actionableRefineResult,
      chatFirstTokenResult: chatFirstTokenResult,
      actionExtractResult: actionExtractResult,
      ocrActionExtractResult: ocrActionExtractResult,
    );
    unawaited(
      AppDiagnosticsService.instance.logEvent(
        scope: 'ai.calibration',
        event: 'benchmark_case_results',
        data: <String, Object?>{
          'modelId': modelId,
          'backend': backendType.value,
          'benchmarkScope': benchmarkScope.name,
          'benchmarkPlan': benchmarkPlan.kind.name,
          'benchmarkCaseCount': benchmarkPlan.caseCount,
          'skippedCases': benchmarkPlan.skippedCaseIds,
          'actionExtractSkipReason': actionExtractResult['skipReason'],
          'ocrActionExtractSkipReason': ocrActionExtractResult['skipReason'],
          'loadMs': loadWatch.elapsedMilliseconds,
          'tinyRefineResult': tinyRefineResult,
          'passiveRefineResult': passiveRefineResult,
          'actionableRefineResult': actionableRefineResult,
          'chatFirstTokenResult': chatFirstTokenResult,
          'actionExtractResult': actionExtractResult,
          'ocrActionExtractResult': ocrActionExtractResult,
          'timingSource': timingSource,
          'timingGeneratedTokens': timingResult == null
              ? 0
              : benchmarkGeneratedTokenCount(timingResult),
        },
      ),
    );

    final failedPayload = _firstFailedBenchmark(
      tinyRefineResult,
      passiveRefineResult,
      actionableRefineResult,
      chatFirstTokenResult,
      actionExtractResult,
      ocrActionExtractResult,
    );
    if (failedPayload != null) {
      final failedActualRuntimeExecutor = normalizeLiteRtRuntimeExecutor(
        failedPayload['selectedRuntimeBackend'],
      );
      await _recordBenchmarkCaseSummary(
        modelId: modelId,
        backendType: backendType,
        tinyRefineResult: tinyRefineResult,
        passiveRefineResult: passiveRefineResult,
        actionableRefineResult: actionableRefineResult,
        chatFirstTokenResult: chatFirstTokenResult,
        actionExtractResult: actionExtractResult,
        ocrActionExtractResult: ocrActionExtractResult,
        benchmarkPlan: benchmarkPlan,
        timingSource: timingSource,
        timingGeneratedTokens: timingResult == null
            ? 0
            : benchmarkGeneratedTokenCount(timingResult),
      );
      final failedTimingResult = timingResult ?? chatFirstTokenResult;
      return _ProfileSnapshot(
        backendType: backendType,
        runtimeExecutor:
            failedActualRuntimeExecutor ?? requestedRuntimeExecutor,
        runtimeProfile: profileRuntimeProfile,
        requestedRuntimeExecutor: requestedRuntimeExecutor,
        actualRuntimeExecutor: failedActualRuntimeExecutor,
        available: true,
        compatible: true,
        successful: false,
        loadMs: loadWatch.elapsedMilliseconds,
        promptMs: _asInt(actionableRefineResult['totalMs']),
        firstTokenMs: _asInt(failedTimingResult['firstTokenMs']),
        decodeMsPerToken: _asDouble(failedTimingResult['decodeMsPerToken']),
        realisticCaseMs: _asInt(actionExtractResult['totalMs']),
        memoryMb: _largestDouble(<double>[
          probeMemoryMb,
          _asDouble(tinyRefineResult['memoryMb']),
          _asDouble(passiveRefineResult['memoryMb']),
          _asDouble(actionableRefineResult['memoryMb']),
          _asDouble(chatFirstTokenResult['memoryMb']),
          _asDouble(actionExtractResult['memoryMb']),
          _asDouble(ocrActionExtractResult['memoryMb']),
        ]),
        stabilityPenalty: 1,
        thermalPenalty: 0,
        score: _unusableBackendScore,
        failureReason:
            failedPayload['error']?.toString() ?? 'Benchmark execution failed.',
      );
    }

    if (timingResult == null) {
      await _recordBenchmarkCaseSummary(
        modelId: modelId,
        backendType: backendType,
        tinyRefineResult: tinyRefineResult,
        passiveRefineResult: passiveRefineResult,
        actionableRefineResult: actionableRefineResult,
        chatFirstTokenResult: chatFirstTokenResult,
        actionExtractResult: actionExtractResult,
        ocrActionExtractResult: ocrActionExtractResult,
        benchmarkPlan: benchmarkPlan,
        timingSource: null,
        timingGeneratedTokens: 0,
      );
      final profile = _ProfileSnapshot(
        backendType: backendType,
        runtimeExecutor: requestedRuntimeExecutor,
        runtimeProfile: profileRuntimeProfile,
        requestedRuntimeExecutor: requestedRuntimeExecutor,
        actualRuntimeExecutor: null,
        available: true,
        compatible: true,
        successful: false,
        loadMs: loadWatch.elapsedMilliseconds,
        promptMs: _asInt(actionableRefineResult['totalMs']),
        firstTokenMs: 0,
        decodeMsPerToken: 0,
        realisticCaseMs: _asInt(actionExtractResult['totalMs']),
        memoryMb: _largestDouble(<double>[
          probeMemoryMb,
          _asDouble(tinyRefineResult['memoryMb']),
          _asDouble(passiveRefineResult['memoryMb']),
          _asDouble(actionableRefineResult['memoryMb']),
          _asDouble(chatFirstTokenResult['memoryMb']),
          _asDouble(actionExtractResult['memoryMb']),
          _asDouble(ocrActionExtractResult['memoryMb']),
        ]),
        stabilityPenalty: 1,
        thermalPenalty: 0,
        score: _unusableBackendScore,
        failureReason:
            'Benchmark finished without generated tokens, so timing is not valid.',
      );
      await _persistProfile(modelId, profile);
      return profile;
    }

    final successfulActualRuntimeExecutor = normalizeLiteRtRuntimeExecutor(
      timingResult['selectedRuntimeBackend'],
    );
    final profile = _ProfileSnapshot(
      backendType: backendType,
      runtimeExecutor:
          successfulActualRuntimeExecutor ?? requestedRuntimeExecutor,
      runtimeProfile: profileRuntimeProfile,
      requestedRuntimeExecutor: requestedRuntimeExecutor,
      actualRuntimeExecutor: successfulActualRuntimeExecutor,
      available: true,
      compatible: true,
      successful: true,
      loadMs: loadWatch.elapsedMilliseconds,
      promptMs: _asInt(actionableRefineResult['totalMs']),
      firstTokenMs: _asInt(timingResult['firstTokenMs']),
      decodeMsPerToken: _asDouble(timingResult['decodeMsPerToken']),
      realisticCaseMs: _asInt(actionExtractResult['totalMs']),
      memoryMb: _largestDouble(<double>[
        probeMemoryMb,
        _asDouble(tinyRefineResult['memoryMb']),
        _asDouble(passiveRefineResult['memoryMb']),
        _asDouble(actionableRefineResult['memoryMb']),
        _asDouble(chatFirstTokenResult['memoryMb']),
        _asDouble(actionExtractResult['memoryMb']),
        _asDouble(ocrActionExtractResult['memoryMb']),
      ]),
      stabilityPenalty: 0,
      thermalPenalty: 0,
      score: 0,
      failureReason:
          shortenQuickBenchmark ? buildQuickBenchmarkShortenedNote() : null,
    );
    final rescored = profile.copyWith(
      score: _scoreProfile(profile, performanceMode),
    );
    await _recordBenchmarkCaseSummary(
      modelId: modelId,
      backendType: backendType,
      tinyRefineResult: tinyRefineResult,
      passiveRefineResult: passiveRefineResult,
      actionableRefineResult: actionableRefineResult,
      chatFirstTokenResult: chatFirstTokenResult,
      actionExtractResult: actionExtractResult,
      ocrActionExtractResult: ocrActionExtractResult,
      benchmarkPlan: benchmarkPlan,
      timingSource: timingSource,
      timingGeneratedTokens: benchmarkGeneratedTokenCount(timingResult),
    );
    await _persistProfile(modelId, rescored);
    return rescored;
  }

  List<AiLiteRtExecutorPreference> _liteRtBenchmarkExecutorsForModel(
    String modelId,
  ) {
    if (modelId == 'gemma-3-1b-it-litert-lm') {
      return const <AiLiteRtExecutorPreference>[
        AiLiteRtExecutorPreference.cpu,
      ];
    }
    return const <AiLiteRtExecutorPreference>[
      AiLiteRtExecutorPreference.cpu,
      AiLiteRtExecutorPreference.gpu,
    ];
  }

  Future<_ProfileSnapshot> _benchmarkLiteRtQuickCandidate({
    required String modelId,
    required String modelFileName,
    required AiBackendType backendType,
    required AiPerformanceMode performanceMode,
    required String runtimeProfileOverride,
    required double probeMemoryMb,
    required int loadMs,
  }) async {
    final requestedRuntimeExecutor = liteRtRuntimeExecutorFromProfile(
      backendType: backendType,
      runtimeProfile: runtimeProfileOverride,
    );
    final chatResult = await _runWithExperimentalGpuGuard(
      modelId: modelId,
      backendType: backendType,
      operation: () => _runMaintenance(
        AiWorkType.benchmark,
        () => orchestrator.benchmarkBackend(
          modelFileName: modelFileName,
          backendType: backendType,
          operationMode: 'chat',
          prompt: _liteRtQuickBenchmarkPrompt,
          maxGenTokens: _liteRtQuickBenchmarkMaxTokens,
          runtimeProfileOverride: runtimeProfileOverride,
        ),
      ),
    );
    final actualRuntimeExecutor = normalizeLiteRtRuntimeExecutor(
      chatResult['selectedRuntimeBackend'],
    );
    final totalMs = _asInt(chatResult['totalMs']);
    final promptMs = _asInt(chatResult['promptMs']);
    final firstTokenMs = _asInt(chatResult['firstTokenMs']);
    final decodeMsPerToken = _asDouble(chatResult['decodeMsPerToken']);
    final success = chatResult['success'] == true;
    final generatedTokens = benchmarkGeneratedTokenCount(chatResult);

    if (!success) {
      final failedProfile = _ProfileSnapshot(
        backendType: backendType,
        runtimeExecutor: actualRuntimeExecutor ?? requestedRuntimeExecutor,
        runtimeProfile: runtimeProfileOverride,
        requestedRuntimeExecutor: requestedRuntimeExecutor,
        actualRuntimeExecutor: actualRuntimeExecutor,
        available: true,
        compatible: true,
        successful: false,
        loadMs: loadMs,
        promptMs: promptMs > 0 ? promptMs : totalMs,
        firstTokenMs: firstTokenMs,
        decodeMsPerToken: decodeMsPerToken,
        realisticCaseMs: totalMs,
        memoryMb: _largestDouble(<double>[
          probeMemoryMb,
          _asDouble(chatResult['memoryMb']),
        ]),
        stabilityPenalty: 1,
        thermalPenalty: 0,
        score: _unusableBackendScore,
        failureReason:
            chatResult['error']?.toString() ?? 'Benchmark execution failed.',
      );
      await _persistProfile(modelId, failedProfile);
      return failedProfile;
    }

    if (!benchmarkHasUsableTiming(chatResult)) {
      final invalidProfile = _ProfileSnapshot(
        backendType: backendType,
        runtimeExecutor: actualRuntimeExecutor ?? requestedRuntimeExecutor,
        runtimeProfile: runtimeProfileOverride,
        requestedRuntimeExecutor: requestedRuntimeExecutor,
        actualRuntimeExecutor: actualRuntimeExecutor,
        available: true,
        compatible: true,
        successful: false,
        loadMs: loadMs,
        promptMs: promptMs > 0 ? promptMs : totalMs,
        firstTokenMs: firstTokenMs,
        decodeMsPerToken: decodeMsPerToken,
        realisticCaseMs: totalMs,
        memoryMb: _largestDouble(<double>[
          probeMemoryMb,
          _asDouble(chatResult['memoryMb']),
        ]),
        stabilityPenalty: 1,
        thermalPenalty: 0,
        score: _unusableBackendScore,
        failureReason:
            'Benchmark finished without usable timing tokens for the LiteRT quick chat case.',
      );
      await _persistProfile(modelId, invalidProfile);
      return invalidProfile;
    }

    if (generatedTokens <= 0) {
      final proxyProfile = _ProfileSnapshot(
        backendType: backendType,
        runtimeExecutor: actualRuntimeExecutor ?? requestedRuntimeExecutor,
        runtimeProfile: runtimeProfileOverride,
        requestedRuntimeExecutor: requestedRuntimeExecutor,
        actualRuntimeExecutor: actualRuntimeExecutor,
        available: true,
        compatible: true,
        successful: true,
        loadMs: loadMs,
        promptMs: promptMs > 0 ? promptMs : totalMs,
        firstTokenMs: firstTokenMs > 0 ? firstTokenMs : totalMs,
        decodeMsPerToken: decodeMsPerToken > 0
            ? decodeMsPerToken
            : totalMs <= 0
                ? 0
                : totalMs.toDouble() /
                    _liteRtQuickBenchmarkMaxTokens.clamp(1, 999),
        realisticCaseMs: totalMs,
        memoryMb: _largestDouble(<double>[
          probeMemoryMb,
          _asDouble(chatResult['memoryMb']),
        ]),
        stabilityPenalty: 0.35,
        thermalPenalty: 0,
        score: 0,
        failureReason:
            '${_proxyTimingFailurePrefix}LiteRT quick chat finished without generated token telemetry. Timing is approximate.',
      );
      final rescored = proxyProfile.copyWith(
        score: _scoreProfile(proxyProfile, performanceMode),
      );
      await _persistProfile(modelId, rescored);
      return rescored;
    }

    final profile = _ProfileSnapshot(
      backendType: backendType,
      runtimeExecutor: actualRuntimeExecutor ?? requestedRuntimeExecutor,
      runtimeProfile: runtimeProfileOverride,
      requestedRuntimeExecutor: requestedRuntimeExecutor,
      actualRuntimeExecutor: actualRuntimeExecutor,
      available: true,
      compatible: true,
      successful: true,
      loadMs: loadMs,
      promptMs: promptMs > 0 ? promptMs : totalMs,
      firstTokenMs: firstTokenMs,
      decodeMsPerToken: decodeMsPerToken,
      realisticCaseMs: totalMs,
      memoryMb: _largestDouble(<double>[
        probeMemoryMb,
        _asDouble(chatResult['memoryMb']),
      ]),
      stabilityPenalty: 0,
      thermalPenalty: 0,
      score: 0,
      failureReason: null,
    );
    final rescored = profile.copyWith(
      score: _scoreProfile(profile, performanceMode),
    );
    await _persistProfile(modelId, rescored);
    return rescored;
  }

  Future<void> _recordBenchmarkCaseSummary({
    required String modelId,
    required AiBackendType backendType,
    required Map<String, dynamic> tinyRefineResult,
    required Map<String, dynamic> passiveRefineResult,
    required Map<String, dynamic> actionableRefineResult,
    required Map<String, dynamic> chatFirstTokenResult,
    required Map<String, dynamic> actionExtractResult,
    required Map<String, dynamic> ocrActionExtractResult,
    required AiRuntimeBenchmarkPlan benchmarkPlan,
    required String? timingSource,
    required int timingGeneratedTokens,
  }) {
    final details = jsonEncode(<String, Object?>{
      'benchmark_scope': benchmarkPlan.scope.name,
      'benchmark_label': benchmarkPlan.scopeLabel,
      'benchmark_plan': benchmarkPlan.kind.name,
      'benchmark_case_count': benchmarkPlan.caseCount,
      'benchmark_skipped_cases': benchmarkPlan.skippedCaseIds,
      'action_extract_skip_reason': actionExtractResult['skipReason'],
      'ocr_action_extract_skip_reason': ocrActionExtractResult['skipReason'],
      'tiny_refine_total_ms': tinyRefineResult['totalMs'],
      'tiny_refine_generated_tokens':
          benchmarkGeneratedTokenCount(tinyRefineResult),
      'tiny_refine_prompt_chars': tinyRefineResult['promptChars'],
      'passive_refine_total_ms': passiveRefineResult['totalMs'],
      'passive_refine_generated_tokens':
          benchmarkGeneratedTokenCount(passiveRefineResult),
      'passive_refine_prompt_chars': passiveRefineResult['promptChars'],
      'actionable_refine_total_ms': actionableRefineResult['totalMs'],
      'actionable_refine_generated_tokens':
          benchmarkGeneratedTokenCount(actionableRefineResult),
      'actionable_refine_prompt_chars': actionableRefineResult['promptChars'],
      'chat_first_token_ms': chatFirstTokenResult['firstTokenMs'],
      'chat_decode_ms_per_token': chatFirstTokenResult['decodeMsPerToken'],
      'chat_total_ms': chatFirstTokenResult['totalMs'],
      'chat_generated_tokens':
          benchmarkGeneratedTokenCount(chatFirstTokenResult),
      'chat_prompt_chars': chatFirstTokenResult['promptChars'],
      'action_extract_total_ms': actionExtractResult['totalMs'],
      'action_extract_generated_tokens':
          benchmarkGeneratedTokenCount(actionExtractResult),
      'action_extract_prompt_chars': actionExtractResult['promptChars'],
      'ocr_action_extract_total_ms': ocrActionExtractResult['totalMs'],
      'ocr_action_extract_generated_tokens':
          benchmarkGeneratedTokenCount(ocrActionExtractResult),
      'ocr_action_extract_prompt_chars': ocrActionExtractResult['promptChars'],
      'profile_timing_source': timingSource,
      'profile_timing_generated_tokens': timingGeneratedTokens,
    });
    return repository.recordEvent(
      deviceKey: deviceKey,
      modelId: modelId,
      backendType: backendType,
      eventType: 'benchmark_cases',
      details: details,
    );
  }

  int _benchmarkMaxTokens({
    required int defaultTokens,
    required int expectedModelSizeBytes,
    required int veryLargeCap,
    required int largeCap,
    required AiRuntimeBenchmarkScope benchmarkScope,
  }) {
    if (benchmarkScope == AiRuntimeBenchmarkScope.deep) {
      return defaultTokens;
    }
    if (expectedModelSizeBytes >= _veryLargeModelBenchmarkThresholdBytes) {
      return defaultTokens < veryLargeCap ? defaultTokens : veryLargeCap;
    }
    if (expectedModelSizeBytes >= _largeModelBenchmarkThresholdBytes) {
      return defaultTokens < largeCap ? defaultTokens : largeCap;
    }
    return defaultTokens;
  }

  Future<List<_ProfileSnapshot>> _currentProfiles(String modelId) async {
    final rows = await repository.getProfiles(
      deviceKey: deviceKey,
      modelId: modelId,
    );
    return rows
        .where(
          (row) =>
              row.appRuntimeVersion == aiRuntimeCalibrationVersion &&
              row.osVersion == osVersion,
        )
        .map(_ProfileSnapshot.fromRecord)
        .toList(growable: false);
  }

  Future<List<_ProfileSnapshot>> _rescoreProfiles({
    required String modelId,
    required List<_ProfileSnapshot> profiles,
    required AiPerformanceMode performanceMode,
  }) async {
    final rescored = profiles
        .map(
          (profile) =>
              profile.copyWith(score: _scoreProfile(profile, performanceMode)),
        )
        .toList(growable: false);
    for (final profile in rescored) {
      await _persistProfile(modelId, profile);
    }
    return rescored;
  }

  Future<void> _persistProfile(String modelId, _ProfileSnapshot profile) {
    return repository.upsertProfile(
      AiRuntimeProfilesCompanion.insert(
        deviceKey: deviceKey,
        modelId: modelId,
        appRuntimeVersion: aiRuntimeCalibrationVersion,
        osVersion: osVersion,
        backendType: profile.backendType.value,
        runtimeExecutor: Value(profile.runtimeExecutor),
        runtimeProfile: Value(profile.runtimeProfile),
        requestedRuntimeExecutor: Value(profile.requestedRuntimeExecutor),
        actualRuntimeExecutor: Value(profile.actualRuntimeExecutor),
        available: Value(profile.available),
        compatible: Value(profile.compatible),
        successful: Value(profile.successful),
        loadMs: Value(profile.loadMs),
        promptMs: Value(profile.promptMs),
        firstTokenMs: Value(profile.firstTokenMs),
        decodeMsPerToken: Value(profile.decodeMsPerToken),
        realisticCaseMs: Value(profile.realisticCaseMs),
        memoryMb: Value(profile.memoryMb),
        stabilityPenalty: Value(profile.stabilityPenalty),
        thermalPenalty: Value(profile.thermalPenalty),
        score: Value(profile.score),
        failureReason: Value(profile.failureReason),
        lastBenchAt: Value(DateTime.now()),
      ),
    );
  }

  _AiRuntimeDecision _chooseBackend({
    required String modelId,
    required List<_ProfileSnapshot> profiles,
    required AiPerformanceMode performanceMode,
    required AiBackendType? manualOverride,
  }) {
    final cpuFallbackReason = cpuFallbackSelectionReasonFromFailures(
      <AiBackendType, String?>{
        for (final profile in profiles)
          profile.backendType: profile.failureReason?.trim(),
      },
    );
    final rankedProfiles = _rankUsableProfiles(modelId, profiles);
    final hasConcreteAcceleratorReason =
        cpuFallbackReason != _cpuFallbackNoAcceleratorReason;
    final rankedBackends = rankedProfiles.isEmpty
        ? _defaultRankedBackendsForModel(modelId)
        : rankedProfiles
            .map((item) => item.backendType)
            .toList(growable: false);

    if (manualOverride != null) {
      final blockedReason = _blockedBackendReason(
        modelId: modelId,
        backendType: manualOverride,
      );
      final fallbackBackend = _defaultBackendForModelId(modelId);
      if (blockedReason != null) {
        return _AiRuntimeDecision(
          selectedBackend: fallbackBackend,
          rankedBackends: <AiBackendType>[fallbackBackend],
          reason:
              '${fallbackBackend.label} stays active because ${manualOverride.label} cannot be used. $blockedReason',
          manualOverrideBackend: null,
          selectedRuntimeExecutor: null,
        );
      }
      _ProfileSnapshot? overrideProfile;
      for (final profile in rankedProfiles) {
        if (profile.backendType == manualOverride) {
          overrideProfile = profile;
          break;
        }
      }
      if (overrideProfile != null) {
        return _AiRuntimeDecision(
          selectedBackend: manualOverride,
          rankedBackends: rankedBackends,
          reason: overrideProfile.successful
              ? 'Manual override keeps ${manualOverride.label} active for ${performanceMode.label.toLowerCase()}.'
              : 'Manual override keeps ${manualOverride.label} active from the device compatibility check while benchmark timing is still missing.',
          manualOverrideBackend: manualOverride,
          selectedRuntimeExecutor: _selectedLiteRtExecutorForProfile(
            overrideProfile,
          ),
        );
      }
    }

    if (rankedProfiles.isEmpty) {
      final fallbackBackend = _defaultBackendForModelId(modelId);
      return _AiRuntimeDecision(
        selectedBackend: fallbackBackend,
        rankedBackends: <AiBackendType>[fallbackBackend],
        reason: fallbackBackend.isCpuFallback
            ? cpuFallbackReason
            : 'Using ${fallbackBackend.label} until compatibility data is available.',
        manualOverrideBackend: null,
        selectedRuntimeExecutor: null,
      );
    }

    final winner = rankedProfiles.first;
    return _AiRuntimeDecision(
      selectedBackend: winner.backendType,
      rankedBackends: rankedBackends,
      reason: winner.backendType.isCpuFallback
          ? winner.successful
              ? hasConcreteAcceleratorReason
                  ? 'CPU ranked first for ${performanceMode.label.toLowerCase()} on this device. $cpuFallbackReason'
                  : 'CPU ranked first for ${performanceMode.label.toLowerCase()} on this device.'
              : cpuFallbackReason
          : winner.successful
              ? '${winner.backendType.label} ranked first for ${performanceMode.label.toLowerCase()} on this device.'
              : '${winner.backendType.label} is already compatible on this device, so auto mode keeps acceleration active even before benchmark timing is saved.',
      manualOverrideBackend: null,
      selectedRuntimeExecutor: _selectedLiteRtExecutorForProfile(winner),
    );
  }

  AiLiteRtExecutorPreference? _selectedLiteRtExecutorForProfile(
    _ProfileSnapshot? profile,
  ) {
    if (profile == null ||
        profile.backendType != AiBackendType.androidLiteRtLm) {
      return null;
    }
    final executor = normalizeLiteRtRuntimeExecutor(
      profile.actualRuntimeExecutor ??
          profile.runtimeExecutor ??
          profile.requestedRuntimeExecutor,
    );
    if (executor == null) {
      return null;
    }
    return AiLiteRtExecutorPreferenceX.fromValue(executor);
  }

  List<AiBackendType> _rankBackends(
    String modelId,
    List<_ProfileSnapshot> profiles,
  ) {
    final viable = _rankUsableProfiles(
      modelId,
      profiles,
    ).map((item) => item.backendType).toList(growable: false);
    if (viable.isEmpty) {
      return _defaultRankedBackendsForModel(modelId);
    }
    return viable;
  }

  double _scoreProfile(_ProfileSnapshot profile, AiPerformanceMode mode) {
    if (!profile.available || !profile.compatible || !profile.successful) {
      return _unusableBackendScore;
    }
    return scoreRuntimeMeasurements(
      mode: mode,
      loadMs: profile.loadMs,
      firstTokenMs: profile.firstTokenMs,
      decodeMsPerToken: profile.decodeMsPerToken,
      realisticCaseMs: profile.realisticCaseMs,
      memoryMb: profile.memoryMb,
      stabilityPenalty: profile.stabilityPenalty,
      thermalPenalty: profile.thermalPenalty,
    );
  }

  _ProfileSnapshot? _bestSuccessfulProfileFromSnapshots(
    List<_ProfileSnapshot> profiles,
  ) {
    final successful = profiles
        .where(
          (profile) =>
              profile.available && profile.compatible && profile.successful,
        )
        .toList(growable: false);
    if (successful.isEmpty) {
      return null;
    }
    successful.sort((left, right) => left.score.compareTo(right.score));
    return successful.first;
  }

  List<_ProfileSnapshot> _rankUsableProfiles(
    String modelId,
    List<_ProfileSnapshot> profiles,
  ) {
    final usableProfiles = profiles
        .where(
          (profile) => _isUsableProfile(modelId: modelId, profile: profile),
        )
        .toList(growable: false);
    usableProfiles.sort((left, right) {
      final leftTier = runtimeProfileSelectionTier(
        backendType: left.backendType,
        successful: left.successful,
      );
      final rightTier = runtimeProfileSelectionTier(
        backendType: right.backendType,
        successful: right.successful,
      );
      final tierComparison = leftTier.compareTo(rightTier);
      if (tierComparison != 0) {
        return tierComparison;
      }
      if (leftTier == 1) {
        return _probeCompatibleBackendPriority(
          left.backendType,
        ).compareTo(_probeCompatibleBackendPriority(right.backendType));
      }
      return left.score.compareTo(right.score);
    });
    return usableProfiles;
  }

  bool _isUsableProfile({
    required String modelId,
    required _ProfileSnapshot profile,
  }) {
    if (_blockedBackendReason(
          modelId: modelId,
          backendType: profile.backendType,
        ) !=
        null) {
      return false;
    }
    return isBackendUsableFromCompatibilityCheck(
      modelId: modelId,
      isAndroidPlatform: Platform.isAndroid,
      backendType: profile.backendType,
      available: profile.available,
      compatible: profile.compatible,
      successful: profile.successful,
    );
  }

  int _probeCompatibleBackendPriority(AiBackendType backendType) {
    return switch (backendType) {
      AiBackendType.androidQnnNpu => 0,
      AiBackendType.llamaVulkan => 1,
      _ => 9,
    };
  }

  Future<_AiRuntimeRoute> _resolveRoute({
    String? requestedModelFileName,
    AiBackendType? requestedBackendType,
  }) async {
    if (requestedModelFileName != null || requestedBackendType != null) {
      final resolvedFileName =
          requestedModelFileName ?? await getActiveModelFileName();
      final resolvedDefinition = managedModelDefinitionByFileName(
        resolvedFileName,
      );
      final resolvedModelId = resolvedDefinition?.modelId ?? 'manual';
      final defaultBackend = resolvedModelId == 'manual'
          ? defaultBackendForModelFileName(resolvedFileName)
          : _defaultBackendForModelId(resolvedModelId);
      final requestedBackend = requestedBackendType ?? defaultBackend;
      final resolvedProfiles = resolvedModelId == 'manual'
          ? const <_ProfileSnapshot>[]
          : await _currentProfiles(resolvedModelId);
      final compatibleBackend = resolvedModelId == 'manual'
          ? repairBackendForModelFileName(
              modelFileName: resolvedFileName,
              currentBackend: requestedBackend,
            )
          : _repairBackendForModelId(resolvedModelId, requestedBackend);
      final resolvedBackend = requestedBackendType == null ||
              resolvedModelId == 'manual' ||
              _canRouteToRequestedBackend(
                modelId: resolvedModelId,
                backendType: compatibleBackend,
                profiles: resolvedProfiles,
              )
          ? compatibleBackend
          : defaultBackend;
      final blockedReason = _blockedBackendReason(
        modelId: resolvedModelId,
        backendType: resolvedBackend,
      );
      if (blockedReason != null) {
        throw StateError(blockedReason);
      }
      return _AiRuntimeRoute(
        modelId: resolvedModelId,
        modelDisplayName: resolvedDefinition?.displayName ??
            p.basenameWithoutExtension(resolvedFileName),
        modelFileName: resolvedFileName,
        backendType: resolvedBackend,
        sessionKey: '$resolvedFileName:${resolvedBackend.value}',
      );
    }

    final activeModel = await _ensureActiveModelInstalled();
    final selection = await _getOrCreateSelection(activeModel.modelId);
    final performanceMode = AiPerformanceMode.fromValue(
      selection.performanceMode,
    );
    final currentProfiles = await _currentProfiles(activeModel.modelId);
    var backendType = effectiveSelectedBackendForCurrentRuntime(
      modelId: activeModel.modelId,
      selection: selection,
      currentProfileCount: currentProfiles.length,
      nativeRuntimeInfo: _nativeRuntimeInfo,
    );
    final blockedReason = _blockedBackendReason(
      modelId: activeModel.modelId,
      backendType: backendType,
    );
    if (blockedReason != null) {
      final decision = _chooseBackend(
        modelId: activeModel.modelId,
        profiles: currentProfiles,
        performanceMode: performanceMode,
        manualOverride: null,
      );
      backendType = decision.selectedBackend;
      await _persistSelection(
        modelId: activeModel.modelId,
        selectedBackend: backendType,
        rankedBackends: decision.rankedBackends,
        selectionReason: '${decision.reason} $blockedReason',
        calibrationState: AiCalibrationState.fromValue(
          selection.calibrationState,
        ),
        performanceMode: performanceMode,
        manualOverrideBackend: null,
        lastFallbackReason: blockedReason,
        lastBenchAt: selection.lastBenchAt,
        lastWarmAt: selection.lastWarmAt,
      );
    }
    await _updateParallelSupport(activeModel, backendType);
    final reroutedBlockedReason = _blockedBackendReason(
      modelId: activeModel.modelId,
      backendType: backendType,
    );
    if (reroutedBlockedReason != null) {
      throw StateError(reroutedBlockedReason);
    }
    return _AiRuntimeRoute(
      modelId: activeModel.modelId,
      modelDisplayName: activeModel.displayName,
      modelFileName: activeModel.modelFileName,
      backendType: backendType,
      sessionKey: '${activeModel.modelId}:${backendType.value}',
    );
  }

  AiProcessResult _annotateRoutedNoteFailure(
    _AiRuntimeRoute route,
    AiProcessResult result,
  ) {
    if (result.isSuccess) {
      return result;
    }
    if (result.stage != 'timeout' && result.stage != 'cancelled') {
      return result;
    }
    final currentError = result.error?.trim();
    if (currentError == null || currentError.isEmpty) {
      return result.copyWith(
        error: _routeFailureTag(route),
      );
    }
    if (currentError.contains('[route=')) {
      return result;
    }
    return result.copyWith(
      error: '$currentError ${_routeFailureTag(route)}',
    );
  }

  String _routeFailureTag(_AiRuntimeRoute route) {
    final lane =
        route.sessionKey.endsWith(':background') ? 'background' : 'interactive';
    return '[route=${route.backendType.value}; lane=$lane; model=${route.modelId}]';
  }

  Future<void> _handleNoteFailure({
    required _AiRuntimeRoute route,
    required AiProcessResult result,
  }) async {
    final reason = result.error ?? 'AI note processing failed.';
    if (aiNoteFailureCountsAsRuntimeFailure(result)) {
      return _recordNoteRuntimeFailure(
        route: route,
        reason: reason,
        stage: result.stage,
      );
    }
    if (result.stage == 'parse') {
      await repository.recordEvent(
        deviceKey: deviceKey,
        modelId: route.modelId,
        backendType: route.backendType,
        eventType: 'note_invalid_output',
        details: reason,
        failureReason: reason,
      );
      unawaited(
        AppDiagnosticsService.instance.logEvent(
          scope: 'ai.runtime',
          event: 'note_invalid_output',
          data: <String, Object?>{
            'modelId': route.modelId,
            'modelDisplayName': route.modelDisplayName,
            'backend': route.backendType.value,
            'sessionKey': route.sessionKey,
            'stage': result.stage,
            'reason': reason,
          },
        ),
      );
      return;
    }
    await repository.recordEvent(
      deviceKey: deviceKey,
      modelId: route.modelId,
      backendType: route.backendType,
      eventType: 'note_output_issue',
      details: reason,
      failureReason: reason,
    );
    unawaited(
      AppDiagnosticsService.instance.logEvent(
        scope: 'ai.runtime',
        event: 'note_output_issue',
        data: <String, Object?>{
          'modelId': route.modelId,
          'modelDisplayName': route.modelDisplayName,
          'backend': route.backendType.value,
          'sessionKey': route.sessionKey,
          'stage': result.stage,
          'reason': reason,
        },
      ),
    );
  }

  Future<void> _recordNoteRuntimeFailure({
    required _AiRuntimeRoute route,
    required String reason,
    required String stage,
  }) async {
    final nextCount = (_noteRuntimeFailureCounts[route.sessionKey] ?? 0) + 1;
    _noteRuntimeFailureCounts[route.sessionKey] = nextCount;

    await repository.recordEvent(
      deviceKey: deviceKey,
      modelId: route.modelId,
      backendType: route.backendType,
      eventType: 'note_runtime_failure',
      details: 'Stage $stage failed on note route.',
      failureReason: reason,
    );
    unawaited(
      AppDiagnosticsService.instance.logEvent(
        scope: 'ai.runtime',
        event: 'note_runtime_failure',
        data: <String, Object?>{
          'modelId': route.modelId,
          'modelDisplayName': route.modelDisplayName,
          'backend': route.backendType.value,
          'sessionKey': route.sessionKey,
          'stage': stage,
          'reason': reason,
          'failureCount': nextCount,
        },
      ),
    );

    if (!aiNoteRuntimeFailureCountIsDegraded(nextCount) ||
        nextCount != _noteRuntimeDegradedThreshold) {
      return;
    }

    await repository.recordEvent(
      deviceKey: deviceKey,
      modelId: route.modelId,
      backendType: route.backendType,
      eventType: 'note_runtime_degraded',
      details: 'Repeated note runtime failures left this note route unhealthy.',
      failureReason: reason,
    );
    unawaited(
      AppDiagnosticsService.instance.logEvent(
        scope: 'ai.runtime',
        event: 'note_runtime_degraded',
        data: <String, Object?>{
          'modelId': route.modelId,
          'modelDisplayName': route.modelDisplayName,
          'backend': route.backendType.value,
          'sessionKey': route.sessionKey,
          'stage': stage,
          'reason': reason,
          'failureCount': nextCount,
        },
      ),
    );

    await _persistNoteRouteContainment(route: route, reason: reason);
  }

  Future<void> _recordBackendFailure({
    required _AiRuntimeRoute route,
    required String reason,
    required bool invalidOutput,
  }) async {
    final failureMap =
        invalidOutput ? _invalidOutputCounts : _loadFailureCounts;
    final nextCount = (failureMap[route.sessionKey] ?? 0) + 1;
    failureMap[route.sessionKey] = nextCount;

    await repository.recordEvent(
      deviceKey: deviceKey,
      modelId: route.modelId,
      backendType: route.backendType,
      eventType: invalidOutput ? 'invalid_output' : 'backend_failure',
      details: reason,
      failureReason: reason,
    );
    unawaited(
      AppDiagnosticsService.instance.logEvent(
        scope: 'ai.runtime',
        event: invalidOutput ? 'invalid_output' : 'backend_failure',
        data: <String, Object?>{
          'modelId': route.modelId,
          'modelDisplayName': route.modelDisplayName,
          'backend': route.backendType.value,
          'sessionKey': route.sessionKey,
          'reason': reason,
          'failureCount': nextCount,
        },
      ),
    );

    if (nextCount < 2) {
      return;
    }

    await _demoteBackend(route: route, reason: reason);
    _clearFailureCounts(route.sessionKey);
  }

  Future<void> _demoteBackend({
    required _AiRuntimeRoute route,
    required String reason,
  }) async {
    if (route.modelId == 'manual') {
      return;
    }

    final selection = await _getOrCreateSelection(route.modelId);
    final profiles = await _currentProfiles(route.modelId);
    final ranked = _rankBackends(route.modelId, profiles);
    final currentIndex = ranked.indexOf(route.backendType);
    final fallbackBackend =
        currentIndex >= 0 && currentIndex + 1 < ranked.length
            ? ranked[currentIndex + 1]
            : _defaultBackendForModelId(route.modelId);
    final performanceMode = AiPerformanceMode.fromValue(
      selection.performanceMode,
    );

    await _persistSelection(
      modelId: route.modelId,
      selectedBackend: fallbackBackend,
      rankedBackends: ranked,
      selectionReason:
          'Switched to ${fallbackBackend.label} after repeated backend failures.',
      calibrationState: AiCalibrationState.ready,
      performanceMode: performanceMode,
      manualOverrideBackend: null,
      lastFallbackReason: reason,
      lastBenchAt: selection.lastBenchAt,
      lastWarmAt: selection.lastWarmAt,
    );
    final model = await repository.getModelById(route.modelId);
    if (model != null) {
      await _updateParallelSupport(model, fallbackBackend);
    }
    await repository.recordEvent(
      deviceKey: deviceKey,
      modelId: route.modelId,
      backendType: fallbackBackend,
      eventType: 'fallback',
      details: 'Fallback activated after repeated failures.',
      failureReason: reason,
    );
    unawaited(
      AppDiagnosticsService.instance.logEvent(
        scope: 'ai.runtime',
        event: 'fallback_activated',
        data: <String, Object?>{
          'modelId': route.modelId,
          'modelDisplayName': route.modelDisplayName,
          'fromBackend': route.backendType.value,
          'toBackend': fallbackBackend.value,
          'reason': reason,
        },
      ),
    );

    if (_activeInferenceCount == 0) {
      if (model != null) {
        await _warmBackend(
          modelFileName: model.modelFileName,
          backendType: fallbackBackend,
        );
      }
    }
  }

  Future<bool> _warmBackend({
    required String modelFileName,
    required AiBackendType backendType,
  }) async {
    final activeModelDefinition = managedModelDefinitionByFileName(
      modelFileName,
    );
    final activeModelId = activeModelDefinition?.modelId ?? 'manual';
    final selection = activeModelDefinition == null
        ? null
        : await repository.getSelection(
            deviceKey: deviceKey,
            modelId: activeModelDefinition.modelId,
          );
    final standardRuntimeProfile = _buildRuntimeProfileForRequest(
      baseProfile: _standardRuntimeProfile,
      modelFileName: modelFileName,
      selection: selection,
    );
    final backgroundRuntimeProfile = _buildRuntimeProfileForRequest(
      baseProfile: _backgroundLowImpactRuntimeProfile,
      modelFileName: modelFileName,
      selection: selection,
    );
    final warmed = await _runWithExperimentalGpuGuard(
      modelId: activeModelId,
      backendType: backendType,
      operation: () => _runMaintenance(
        AiWorkType.warmup,
        () => orchestrator.warmModel(
          modelFileName: modelFileName,
          backendType: backendType,
          runtimeProfileOverride: standardRuntimeProfile,
        ),
      ),
    );
    final activeModel = activeModelDefinition == null
        ? null
        : await repository.getModelById(activeModelDefinition.modelId);
    if (warmed && activeModel != null) {
      final backgroundBackend = backgroundNoteBackendForSelection(
        modelId: activeModel.modelId,
        selectedBackend: backendType,
        androidVulkanBf16ShadersEnabled: nativeAndroidVulkanBf16ShadersEnabled(
          _nativeRuntimeInfo,
        ),
      );
      final shouldWarmBackground =
          activeModel.modelId != _gemma3LiteRtModelId &&
              await _supportsParallelRuntime(
                activeModel,
                backgroundBackend,
              );
      if (shouldWarmBackground) {
        await _setBackgroundRuntimeProfile(backgroundRuntimeProfile);
        late final Future<void> warmFuture;
        warmFuture = _backgroundEngine
            .warmModel(
              modelFileName: modelFileName,
              backendType: backgroundBackend,
              runtimeProfileOverride: backgroundRuntimeProfile,
            )
            .then<void>((_) {})
            .whenComplete(() {
          if (identical(_backgroundWarmFuture, warmFuture)) {
            _backgroundWarmFuture = null;
          }
        });
        _backgroundWarmFuture = warmFuture;
        unawaited(warmFuture);
      }
    }
    if (warmed && activeModelDefinition != null) {
      if (selection != null) {
        await _persistSelection(
          modelId: activeModelDefinition.modelId,
          selectedBackend: AiBackendType.fromValue(selection.selectedBackend),
          rankedBackends: _decodeRankedBackends(selection.rankedBackendsJson),
          selectionReason: selection.selectionReason,
          calibrationState: AiCalibrationState.fromValue(
            selection.calibrationState,
          ),
          performanceMode: AiPerformanceMode.fromValue(
            selection.performanceMode,
          ),
          selectedRuntimeExecutor: _isLiteRtModelId(
            activeModelDefinition.modelId,
          )
              ? _decodeLiteRtExecutorOrDefault(
                  modelId: activeModelDefinition.modelId,
                  rawValue: selection.selectedRuntimeExecutor,
                  event: 'invalid_selected_runtime_executor_value',
                )
              : null,
          manualOverrideBackend: selection.manualOverrideBackend == null
              ? null
              : AiBackendType.fromValue(selection.manualOverrideBackend!),
          lastFallbackReason: selection.lastFallbackReason,
          lastBenchAt: selection.lastBenchAt,
          lastWarmAt: DateTime.now(),
        );
      }
    }
    if (warmed) {
      _runtimeWarmCount++;
      _setRuntimeResidency(AiRuntimeResidency.loaded);
    } else {
      _setRuntimeResidency(AiRuntimeResidency.unloaded);
    }
    return warmed;
  }

  Future<_AiRuntimeRoute> _applyPersistedNoteRoutePolicy(
    _AiRuntimeRoute route,
  ) async {
    final policy = await repository.getLatestNoteRoutePolicy(
      deviceKey: deviceKey,
      modelId: route.modelId,
    );
    if (policy == null || policy.overrideBackend == route.backendType) {
      return route;
    }
    if (!isBackendCompatibleWithRuntimeFamily(
      runtimeFamilyForModelIdOrThrow(route.modelId),
      policy.overrideBackend,
    )) {
      unawaited(
        _clearPersistedNoteRoutePolicy(
          modelId: route.modelId,
          reason:
              'Ignored an outdated note-route override that no longer matches this model runtime family.',
        ),
      );
      return route;
    }
    if (route.backendType == AiBackendType.llamaCpu &&
        policy.overrideBackend != AiBackendType.llamaCpu) {
      unawaited(
        _clearPersistedNoteRoutePolicy(
          modelId: route.modelId,
          reason:
              'Ignored an outdated note-route override that would promote CPU note work to an accelerator.',
        ),
      );
      unawaited(
        AppDiagnosticsService.instance.logEvent(
          scope: 'ai.runtime',
          event: 'note_route_policy_ignored',
          data: <String, Object?>{
            'modelId': route.modelId,
            'modelDisplayName': route.modelDisplayName,
            'fromBackend': route.backendType.value,
            'ignoredOverrideBackend': policy.overrideBackend.value,
            'reason': 'cpu_note_route_locked',
          },
        ),
      );
      return route;
    }
    final overridden = _copyRouteWithBackend(route, policy.overrideBackend);
    unawaited(
      AppDiagnosticsService.instance.logEvent(
        scope: 'ai.runtime',
        event: 'note_route_policy_applied',
        data: <String, Object?>{
          'modelId': route.modelId,
          'modelDisplayName': route.modelDisplayName,
          'fromBackend': route.backendType.value,
          'toBackend': policy.overrideBackend.value,
          'sessionKey': overridden.sessionKey,
          'reason': policy.reason,
        },
      ),
    );
    return overridden;
  }

  Future<_AiRuntimeRoute> _applyNoteRoutingPolicies(
      _AiRuntimeRoute route) async {
    final routeWithPersistedPolicy =
        await _applyPersistedNoteRoutePolicy(route);
    return _applyScenarioNoteBackendLock(routeWithPersistedPolicy);
  }

  _AiRuntimeRoute _applyScenarioNoteBackendLock(_AiRuntimeRoute route) {
    final lock = _scenarioNoteBackendLock;
    if (lock == null || lock.backendType == route.backendType) {
      return route;
    }
    final locked = _copyRouteWithBackend(route, lock.backendType);
    unawaited(
      AppDiagnosticsService.instance.logEvent(
        scope: 'ai.runtime',
        event: 'scenario_note_route_lock_applied',
        data: <String, Object?>{
          'modelId': route.modelId,
          'modelDisplayName': route.modelDisplayName,
          'fromBackend': route.backendType.value,
          'toBackend': lock.backendType.value,
          'reason': lock.reason,
        },
      ),
    );
    return locked;
  }

  Future<void> _setScenarioNoteBackendLock({
    required AiBackendType backendType,
    required String reason,
    required String source,
  }) async {
    final previous = _scenarioNoteBackendLock;
    if (previous?.backendType == backendType && previous?.reason == reason) {
      return;
    }
    _scenarioNoteBackendLock = _ScenarioNoteBackendLock(
      backendType: backendType,
      reason: reason,
    );
    unawaited(
      AppDiagnosticsService.instance.logEvent(
        scope: 'ai.runtime',
        event: 'scenario_note_route_lock_set',
        data: <String, Object?>{
          'source': source,
          'fromBackend': previous?.backendType.value,
          'toBackend': backendType.value,
          'reason': reason,
        },
      ),
    );
  }

  Future<void> _persistNoteRouteContainment({
    required _AiRuntimeRoute route,
    required String reason,
  }) async {
    final selection = await _getOrCreateSelection(route.modelId);
    final rankedBackends = _decodeRankedBackends(selection.rankedBackendsJson);
    final fallbackBackend = noteRouteFallbackBackendForFailure(
      modelId: route.modelId,
      failingBackend: route.backendType,
      rankedBackends: rankedBackends,
      isAndroidPlatform: Platform.isAndroid,
      androidVulkanBf16ShadersEnabled: nativeAndroidVulkanBf16ShadersEnabled(
        _nativeRuntimeInfo,
      ),
    );
    if (fallbackBackend == route.backendType) {
      return;
    }
    final policyReason =
        'Repeated note runtime failures moved note work to ${fallbackBackend.label}.';
    final changed = await repository.setNoteRoutePolicy(
      deviceKey: deviceKey,
      modelId: route.modelId,
      sourceBackend: route.backendType,
      overrideBackend: fallbackBackend,
      reason: policyReason,
    );
    if (!changed) {
      return;
    }
    _clearNoteFailureStateForModel(route.modelId);
    await repository.recordEvent(
      deviceKey: deviceKey,
      modelId: route.modelId,
      backendType: fallbackBackend,
      eventType: 'note_route_fallback',
      details: policyReason,
      failureReason: reason,
    );
    unawaited(
      AppDiagnosticsService.instance.logEvent(
        scope: 'ai.runtime',
        event: 'note_route_policy_set',
        data: <String, Object?>{
          'modelId': route.modelId,
          'modelDisplayName': route.modelDisplayName,
          'fromBackend': route.backendType.value,
          'toBackend': fallbackBackend.value,
          'reason': policyReason,
          'failureReason': reason,
        },
      ),
    );
  }

  AiRuntimeEngine get _backgroundEngine => _backgroundOrchestrator ??=
      AiOrchestrator.detached(debugLabel: 'background');

  _AiRuntimeRoute _routeForWork(AiWorkType workType, _AiRuntimeRoute route) {
    if (workType.priority != AiWorkPriority.background) {
      return route;
    }
    final backgroundBackend = backgroundNoteBackendForSelection(
      modelId: route.modelId,
      selectedBackend: route.backendType,
      androidVulkanBf16ShadersEnabled: nativeAndroidVulkanBf16ShadersEnabled(
        _nativeRuntimeInfo,
      ),
      forceCpuOnAndroidHidden: _hiddenBackgroundDrainActive,
    );
    if (backgroundBackend == route.backendType &&
        !_workScheduler.isParallelSupported) {
      return route;
    }
    if (backgroundBackend == route.backendType) {
      return route;
    }
    return _AiRuntimeRoute(
      modelId: route.modelId,
      modelDisplayName: route.modelDisplayName,
      modelFileName: route.modelFileName,
      backendType: backgroundBackend,
      sessionKey: '${route.modelId}:${backgroundBackend.value}:background',
    );
  }

  _AiRuntimeRoute _forceCpuRouteForHiddenBackgroundDrain(
      _AiRuntimeRoute route) {
    if (!_hiddenBackgroundDrainActive ||
        !_isAndroidRuntime ||
        runtimeFamilyForModelId(route.modelId) != aiRuntimeFamilyLlamaCppGguf ||
        route.backendType == AiBackendType.llamaCpu) {
      return route;
    }
    final forced = _copyRouteWithBackend(route, AiBackendType.llamaCpu);
    unawaited(
      AppDiagnosticsService.instance.logEvent(
        scope: 'ai.runtime',
        event: 'hidden_background_drain_cpu_route_forced',
        data: <String, Object?>{
          'modelId': route.modelId,
          'modelDisplayName': route.modelDisplayName,
          'fromBackend': route.backendType.value,
          'toBackend': forced.backendType.value,
          'reason': _hiddenBackgroundDrainReason,
        },
      ),
    );
    return forced;
  }

  AiRuntimeEngine _engineForWork(AiWorkType workType, _AiRuntimeRoute route) {
    if (workType.priority == AiWorkPriority.background &&
        _workScheduler.isParallelSupported) {
      return _backgroundEngine;
    }
    return orchestrator;
  }

  Future<bool> _supportsParallelRuntime(
    AiManagedModel model,
    AiBackendType backendType,
  ) async {
    if (shouldForceSingleLaneGemmaRuntime(modelId: model.modelId)) {
      return false;
    }
    _ProfileSnapshot? matchingProfile;
    final profiles = await _currentProfiles(model.modelId);
    for (final profile in profiles) {
      if (profile.backendType == backendType) {
        matchingProfile = profile;
        break;
      }
    }
    return shouldEnableParallelAiLanes(
      expectedSizeBytes: model.expectedSizeBytes,
      backendType: backendType,
      measuredFirstTokenMs: matchingProfile?.firstTokenMs,
      measuredDecodeMsPerToken: matchingProfile?.decodeMsPerToken,
      measuredMemoryMb: matchingProfile?.memoryMb,
    );
  }

  Future<void> _updateParallelSupport(
    AiManagedModel model,
    AiBackendType backendType,
  ) async {
    _workScheduler.updateParallelSupport(
      await _supportsParallelRuntime(model, backendType),
    );
  }

  bool _isLiteRtModelId(String modelId) {
    try {
      return runtimeFamilyForModelIdOrThrow(modelId) == aiRuntimeFamilyLiteRtLm;
    } catch (_) {
      return false;
    }
  }

  AiLiteRtExecutorPreference _defaultLiteRtExecutorForModel(String modelId) {
    return AiLiteRtExecutorPreference.cpu;
  }

  AiLiteRtExecutorPreference _decodeLiteRtExecutorOrDefault({
    required String modelId,
    required String? rawValue,
    required String event,
  }) {
    final normalized = rawValue?.trim();
    if (normalized == null || normalized.isEmpty) {
      return _defaultLiteRtExecutorForModel(modelId);
    }
    if (normalized == AiLiteRtExecutorPreference.cpu.value) {
      return AiLiteRtExecutorPreference.cpu;
    }
    if (normalized == AiLiteRtExecutorPreference.gpu.value) {
      return AiLiteRtExecutorPreference.gpu;
    }
    if (normalized == AiLiteRtExecutorPreference.auto.value) {
      return AiLiteRtExecutorPreference.auto;
    }
    final fallback = _defaultLiteRtExecutorForModel(modelId);
    unawaited(
      AppDiagnosticsService.instance.logEvent(
        scope: 'ai.runtime',
        event: event,
        data: <String, Object?>{
          'modelId': modelId,
          'rawExecutor': normalized,
          'fallbackExecutor': fallback.value,
        },
      ),
    );
    return fallback;
  }

  AiLiteRtExecutorPreference _effectiveLiteRtExecutorForBaseProfile({
    required String modelId,
    required String baseProfile,
    required AiLiteRtExecutorPreference preference,
  }) {
    if (baseProfile.contains(_backgroundLowImpactRuntimeProfile)) {
      return AiLiteRtExecutorPreference.cpu;
    }
    return preference;
  }

  String _buildRuntimeProfileForRequest({
    required String baseProfile,
    required String modelFileName,
    AiRuntimeSelectionRecord? selection,
  }) {
    final definition = managedModelDefinitionByFileName(modelFileName);
    if (definition == null ||
        definition.runtimeFamily != aiRuntimeFamilyLiteRtLm) {
      return baseProfile;
    }
    final preference = _decodeLiteRtExecutorOrDefault(
      modelId: definition.modelId,
      rawValue: selection?.selectedRuntimeExecutor,
      event: 'invalid_selected_runtime_executor_value',
    );
    final effectivePreference = _effectiveLiteRtExecutorForBaseProfile(
      modelId: definition.modelId,
      baseProfile: baseProfile,
      preference: preference,
    );
    return '$baseProfile;litert_executor=${effectivePreference.value}';
  }

  bool _shouldUseLowImpactNoteRuntimeProfile({
    required bool usingBackgroundEngine,
  }) {
    if (usingBackgroundEngine) {
      return true;
    }
    return !_workScheduler.isParallelSupported;
  }

  static Future<AiMultimodalRequest> _buildDefaultVisionProbeRequest() async {
    final supportDir = await getApplicationSupportDirectory();
    final probeDir = Directory(p.join(supportDir.path, 'ai', 'probes'));
    await probeDir.create(recursive: true);
    final probePath = p.join(probeDir.path, _visionProbeFileName);
    final probeFile = File(probePath);
    if (!await probeFile.exists()) {
      final assetBytes = await rootBundle.load(_visionProbeAssetPath);
      await probeFile.writeAsBytes(
        assetBytes.buffer.asUint8List(),
        flush: true,
      );
    }
    return AiMultimodalRequest(
      textPayload: _visionProbePrompt,
      images: <AiImageInput>[
        AiImageInput(
          path: probePath,
          bytes: await probeFile.readAsBytes(),
          mimeType: 'image/png',
          width: 0,
          height: 0,
        ),
      ],
    );
  }

  String _buildNoteVisionProbePayload() {
    return jsonEncode(<String, Object?>{
      'operation_mode': 'refine_only_note',
      'command_intent': 'none',
      'note_intent_class': 'passive_note',
      'note_source_mode': 'image_only',
      'requested_title': _noteVisionProbeTitle,
      'prompt_version': aiPromptVersion,
      'timezone_offset_minutes': DateTime.now().timeZoneOffset.inMinutes,
      'now_iso': DateTime.now().toIso8601String(),
      'input_text':
          'Write one compact note sentence that names only the main icon category visible in the image.',
    });
  }

  bool _visionProbeReplyMatches(String response) {
    final normalized = response.trim().toLowerCase();
    if (normalized == _visionProbeExpectedAnswer) {
      return true;
    }
    return normalized.startsWith('$_visionProbeExpectedAnswer ');
  }

  bool _noteVisionProbeReplyMatches(String response) {
    final normalized = response.trim().toLowerCase();
    return normalized.contains(_visionProbeExpectedAnswer);
  }

  String _classifyVisionProbeError(String rawError) {
    final normalized = rawError.toLowerCase();
    if (normalized.contains('code 13') ||
        normalized.contains('code=13') ||
        normalized.contains('generate_content')) {
      return 'generate_content_failed';
    }
    if (normalized.contains('code 12') || normalized.contains('code=12')) {
      return 'image_schema_rejected';
    }
    if (normalized.contains('multimodal') ||
        normalized.contains('image') ||
        normalized.contains('vision')) {
      return 'multimodal_runtime_error';
    }
    return 'runtime_error';
  }

  String _classifyNoteVisionProbeFailure(AiProcessResult result) {
    if (result.stage == 'parse') {
      return 'parse_failure';
    }
    final error = result.error;
    if (error == null || error.trim().isEmpty) {
      return 'invalid_note_result';
    }
    return _classifyVisionProbeError(error);
  }

  String? _truncateVisionProbeResponse(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      return null;
    }
    if (trimmed.length <= 80) {
      return trimmed;
    }
    return '${trimmed.substring(0, 80)}...';
  }

  void _armNoteIdleReleaseIfNeeded({required String reason}) {
    final schedulerStatus = _workScheduler.currentStatus;
    if (_noteIdleReleaseDelay <= Duration.zero ||
        _activeInferenceCount > 0 ||
        _activeInteractiveInferenceCount > 0 ||
        _runtimeResidency != AiRuntimeResidency.loaded ||
        _memoryPressureReleasePending ||
        schedulerStatus.pendingBackground > 0 ||
        _scenarioNoteBackendLock != null) {
      return;
    }
    final generation = ++_noteIdleReleaseGeneration;
    _noteIdleReleaseTimer?.cancel();
    _noteIdleReleaseTimer = Timer(_noteIdleReleaseDelay, () async {
      final latestSchedulerStatus = _workScheduler.currentStatus;
      if (generation != _noteIdleReleaseGeneration ||
          _activeInferenceCount > 0 ||
          _activeInteractiveInferenceCount > 0 ||
          _runtimeResidency != AiRuntimeResidency.loaded ||
          latestSchedulerStatus.pendingBackground > 0 ||
          _scenarioNoteBackendLock != null) {
        return;
      }
      _noteIdleReleaseCount++;
      await _unloadAllRuntimeModels();
      unawaited(
        AppDiagnosticsService.instance.logEvent(
          scope: 'ai.runtime',
          event: 'note_runtime_idle_released',
          data: <String, Object?>{
            'reason': reason,
          },
        ),
      );
    });
  }

  void _cancelNoteIdleReleaseTimer() {
    _noteIdleReleaseGeneration++;
    _noteIdleReleaseTimer?.cancel();
    _noteIdleReleaseTimer = null;
  }

  Future<void> _setBackgroundRuntimeProfile(String runtimeProfile) async {
    final background = _backgroundOrchestrator;
    if (background == null) {
      return;
    }
    await background.setRuntimeProfile(runtimeProfile);
  }

  Future<void> _unloadAllRuntimeModels() async {
    _cancelNoteIdleReleaseTimer();
    await orchestrator.unloadCurrentModel();
    final background = _backgroundOrchestrator;
    if (background != null) {
      await background.unloadCurrentModel();
    }
    _setRuntimeResidency(AiRuntimeResidency.unloaded);
  }

  Future<void> _persistSelection({
    required String modelId,
    required AiBackendType selectedBackend,
    required List<AiBackendType> rankedBackends,
    required String selectionReason,
    required AiCalibrationState calibrationState,
    required AiPerformanceMode performanceMode,
    required AiBackendType? manualOverrideBackend,
    AiLiteRtExecutorPreference? selectedRuntimeExecutor,
    String? lastFallbackReason,
    DateTime? lastBenchAt,
    DateTime? lastWarmAt,
  }) async {
    final effectiveSelectedRuntimeExecutor = !_isLiteRtModelId(modelId)
        ? null
        : selectedRuntimeExecutor ??
            _decodeLiteRtExecutorOrDefault(
              modelId: modelId,
              rawValue: (await repository.getSelection(
                deviceKey: deviceKey,
                modelId: modelId,
              ))
                  ?.selectedRuntimeExecutor,
              event: 'invalid_selected_runtime_executor_value',
            );
    await repository.upsertSelection(
      deviceKey: deviceKey,
      modelId: modelId,
      selectedBackend: selectedBackend,
      rankedBackends: rankedBackends,
      selectionReason: selectionReason,
      calibrationState: calibrationState,
      calibrationVersion: aiRuntimeCalibrationVersion,
      performanceMode: performanceMode,
      selectedRuntimeExecutor: effectiveSelectedRuntimeExecutor,
      manualOverrideBackend: manualOverrideBackend,
      lastFallbackReason: lastFallbackReason,
      lastBenchAt: lastBenchAt,
      lastWarmAt: lastWarmAt,
    );
    unawaited(
      AppDiagnosticsService.instance.logEvent(
        scope: 'ai.runtime',
        event: 'selection_persisted',
        data: <String, Object?>{
          'modelId': modelId,
          'modelDisplayName':
              managedModelDefinitionById(modelId)?.displayName ?? modelId,
          'modelFileName':
              managedModelDefinitionById(modelId)?.fileName ?? modelId,
          'selectedBackend': selectedBackend.value,
          'rankedBackends':
              rankedBackends.map((item) => item.value).toList(growable: false),
          'selectionReason': selectionReason,
          'calibrationState': calibrationState.value,
          'performanceMode': performanceMode.value,
          'selectedRuntimeExecutor': effectiveSelectedRuntimeExecutor?.value,
          'manualOverrideBackend': manualOverrideBackend?.value,
          'lastFallbackReason': lastFallbackReason,
          'lastBenchAt': lastBenchAt?.toIso8601String(),
          'lastWarmAt': lastWarmAt?.toIso8601String(),
        },
      ),
    );
  }

  Future<void> _clearPersistedNoteRoutePolicy({
    required String modelId,
    required String reason,
  }) async {
    final cleared = await repository.clearNoteRoutePolicy(
      deviceKey: deviceKey,
      modelId: modelId,
      reason: reason,
    );
    if (!cleared) {
      return;
    }
    _clearNoteFailureStateForModel(modelId);
    unawaited(
      AppDiagnosticsService.instance.logEvent(
        scope: 'ai.runtime',
        event: 'note_route_policy_cleared',
        data: <String, Object?>{
          'modelId': modelId,
          'reason': reason,
        },
      ),
    );
  }

  Map<String, dynamic>? _decodeFailurePayload(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic> &&
          decoded['stage'] is String &&
          decoded['error'] is String) {
        return decoded;
      }
    } catch (_) {
      return null;
    }
    return null;
  }

  void _clearFailureCounts(String sessionKey) {
    _loadFailureCounts.remove(sessionKey);
    _invalidOutputCounts.remove(sessionKey);
  }

  void _clearNoteFailureStateForModel(String modelId) {
    final prefix = '$modelId:';
    _noteRuntimeFailureCounts.removeWhere(
      (sessionKey, _) => sessionKey.startsWith(prefix),
    );
  }

  void _clearNoteFailureCounts(String sessionKey) {
    _noteRuntimeFailureCounts.remove(sessionKey);
  }

  _AiRuntimeRoute _copyRouteWithBackend(
    _AiRuntimeRoute route,
    AiBackendType backendType,
  ) {
    final lane =
        route.sessionKey.endsWith(':background') ? 'background' : 'interactive';
    return _AiRuntimeRoute(
      modelId: route.modelId,
      modelDisplayName: route.modelDisplayName,
      modelFileName: route.modelFileName,
      backendType: backendType,
      sessionKey: '${route.modelId}:${backendType.value}:$lane',
    );
  }

  AiBackendType _defaultBackendForModelId(String modelId) {
    return defaultBackendForModelId(modelId);
  }

  List<AiBackendType> _defaultRankedBackendsForModel(String modelId) {
    return <AiBackendType>[_defaultBackendForModelId(modelId)];
  }

  AiBackendType _repairBackendForModelId(
    String modelId,
    AiBackendType backendType,
  ) {
    return repairBackendForModelId(
      modelId: modelId,
      currentBackend: backendType,
    );
  }

  List<AiBackendType> _repairRankedBackendsForModel(
    String modelId,
    Iterable<AiBackendType> rankedBackends,
  ) {
    final repaired = <AiBackendType>[];
    for (final backend in rankedBackends) {
      if (!isBackendCompatibleWithRuntimeFamily(
        runtimeFamilyForModelIdOrThrow(modelId),
        backend,
      )) {
        continue;
      }
      if (!repaired.contains(backend)) {
        repaired.add(backend);
      }
    }
    if (repaired.isEmpty) {
      repaired.add(_defaultBackendForModelId(modelId));
    }
    return repaired;
  }

  AiBackendType? _repairManualOverrideForModel(
    String modelId,
    AiBackendType? backendType,
  ) {
    if (backendType == null) {
      return null;
    }
    try {
      ensureBackendMatchesModelId(
        modelId: modelId,
        backend: backendType,
      );
      return backendType;
    } catch (_) {
      return null;
    }
  }

  List<AiBackendType> _candidateBackendsForModel(String modelId) {
    return backendsForModelIdInCurrentRuntime(
      modelId: modelId,
      nativeRuntimeInfo: _nativeRuntimeInfo,
      isAndroidPlatform: _isAndroidRuntime,
      isIosPlatform: _isIosRuntime,
    );
  }

  String _buildDeviceKey() {
    final normalizedVersion = Platform.operatingSystemVersion
        .replaceAll(RegExp(r'[^a-zA-Z0-9]+'), '_')
        .replaceAll(RegExp(r'_+'), '_')
        .trim();
    return '${Platform.operatingSystem}-${Platform.numberOfProcessors}-$normalizedVersion';
  }

  String? _resolveArtifactFileName({
    required String fallbackModelFileName,
    required String? artifactAssetPath,
    required String installSource,
  }) {
    final normalized = artifactAssetPath?.trim();
    if (normalized == null || normalized.isEmpty) {
      return installSource == AiModelInstallSource.manualLocalFile ||
              installSource == AiModelInstallSource.appManagedDownload
          ? fallbackModelFileName
          : null;
    }
    final resolvedBaseName = p.basename(normalized);
    if (resolvedBaseName.trim().isEmpty) {
      return fallbackModelFileName;
    }
    return resolvedBaseName;
  }

  double _asDouble(Object? value) {
    if (value is num) {
      return value.toDouble();
    }
    if (value is String) {
      return double.tryParse(value) ?? 0;
    }
    return 0;
  }

  int _asInt(Object? value) {
    if (value is num) {
      return value.toInt();
    }
    if (value is String) {
      return int.tryParse(value) ?? 0;
    }
    return 0;
  }

  double _largestDouble(List<double> values) {
    if (values.isEmpty) {
      return 0;
    }
    var current = values.first;
    for (final value in values.skip(1)) {
      if (value > current) {
        current = value;
      }
    }
    return current;
  }

  Map<String, dynamic>? _firstFailedBenchmark(
    Map<String, dynamic> tinyRefine,
    Map<String, dynamic> passiveRefine,
    Map<String, dynamic> actionableRefine,
    Map<String, dynamic> chatFirstToken,
    Map<String, dynamic> actionExtract,
    Map<String, dynamic> ocrActionExtract,
  ) {
    for (final payload in <Map<String, dynamic>>[
      tinyRefine,
      passiveRefine,
      actionableRefine,
      chatFirstToken,
      actionExtract,
      ocrActionExtract,
    ]) {
      if (payload['success'] != true) {
        return payload;
      }
    }
    return null;
  }

  String? _blockedBackendReason({
    required String modelId,
    required AiBackendType backendType,
  }) {
    final temporaryBlockedReason = _temporaryBlockedBackendReason(
      modelId: modelId,
      backendType: backendType,
    );
    if (temporaryBlockedReason != null) {
      return temporaryBlockedReason;
    }
    if (!Platform.isAndroid || modelId != _gemma4ModelId) {
      return null;
    }
    if (_isRiskyBackendAutoDisabledSync(modelId, backendType)) {
      return _autoDisabledRiskyBackendReason(backendType);
    }
    return null;
  }

  String? _probeBlockedBackendReason({
    required String modelId,
    required AiBackendType backendType,
    required Map<String, dynamic> probe,
  }) {
    final staticBlockedReason = _blockedBackendReason(
      modelId: modelId,
      backendType: backendType,
    );
    if (staticBlockedReason != null) {
      return staticBlockedReason;
    }
    if (modelId == _gemma4ModelId &&
        backendType == AiBackendType.llamaVulkan &&
        _isExperimentalGemmaVulkanEnabledSync(modelId)) {
      final gpuFamily = detectAndroidGpuFamilyFromProbe(probe);
      if (gpuFamily == AiAndroidGpuFamily.unknown ||
          gpuFamily == AiAndroidGpuFamily.other ||
          gpuFamily == AiAndroidGpuFamily.powervr) {
        return null;
      }
    }
    return gemma4AndroidVulkanFamilyBlockReason(
      modelId: modelId,
      isAndroidPlatform: Platform.isAndroid,
      backendType: backendType,
      probe: probe,
    );
  }

  bool _canRouteToRequestedBackend({
    required String modelId,
    required AiBackendType backendType,
    required List<_ProfileSnapshot> profiles,
  }) {
    if (backendType.isCpuFallback) {
      return true;
    }
    if (_blockedBackendReason(modelId: modelId, backendType: backendType) !=
        null) {
      return false;
    }
    for (final profile in profiles) {
      if (profile.backendType == backendType) {
        return isBackendUsableFromCompatibilityCheck(
          modelId: modelId,
          isAndroidPlatform: Platform.isAndroid,
          backendType: backendType,
          available: profile.available,
          compatible: profile.compatible,
          successful: profile.successful,
        );
      }
    }
    return false;
  }

  bool _shouldPreferProbeOnlyCalibration(String modelId) {
    return Platform.isAndroid && modelId == _gemma4ModelId;
  }

  String _temporaryBackendBlockKey({
    required String modelId,
    required AiBackendType backendType,
  }) {
    return '$modelId:${backendType.value}';
  }

  String? _temporaryBlockedBackendReason({
    required String modelId,
    required AiBackendType backendType,
  }) {
    final key = _temporaryBackendBlockKey(
      modelId: modelId,
      backendType: backendType,
    );
    final block = _temporaryBackendBlocks[key];
    if (block == null) {
      return null;
    }
    if (DateTime.now().isAfter(block.until)) {
      _temporaryBackendBlocks.remove(key);
      return null;
    }
    return block.reason;
  }

  void _clearTemporaryBackendBlocksForModel(String modelId) {
    _temporaryBackendBlocks.removeWhere(
      (key, _) => key.startsWith('$modelId:'),
    );
  }

  Future<void> _temporarilyBlockBackend({
    required String modelId,
    required AiBackendType backendType,
    required String reason,
  }) async {
    final normalizedReason = reason.trim().isEmpty
        ? '${backendType.label} is temporarily blocked after a failed engine creation attempt.'
        : '${backendType.label} is temporarily blocked after a failed engine creation attempt. $reason';
    final until = DateTime.now().add(_temporaryBackendBlockDuration);
    final key = _temporaryBackendBlockKey(
      modelId: modelId,
      backendType: backendType,
    );
    _temporaryBackendBlocks[key] = _TemporaryBackendBlock(
      until: until,
      reason: normalizedReason,
    );
    unawaited(
      _diagnostics.logEvent(
        scope: 'ai.runtime',
        event: 'backend_temporarily_blocked',
        data: <String, Object?>{
          'modelId': modelId,
          'backend': backendType.value,
          'until': until.toIso8601String(),
          'reason': normalizedReason,
        },
      ),
    );
  }

  int _fallbackModelPriority(AiManagedModel model) {
    final runtimeFamily = runtimeFamilyForModelId(model.modelId);
    final installSource = model.installSource;
    if (runtimeFamily == aiRuntimeFamilyLlamaCppGguf &&
        installSource == AiModelInstallSource.bundledAsset) {
      return 0;
    }
    if (runtimeFamily == aiRuntimeFamilyLlamaCppGguf &&
        AiModelInstallState.isReady(model.installState)) {
      return 1;
    }
    if (installSource == AiModelInstallSource.bundledAsset) {
      return 2;
    }
    if (AiModelInstallState.isReady(model.installState)) {
      return 3;
    }
    return 4;
  }

  bool _canAttemptImmediateFallbackModel(AiManagedModel model) {
    if (model.installSource == AiModelInstallSource.bundledAsset) {
      return true;
    }
    return AiModelInstallState.isReady(model.installState);
  }

  Future<AiManagedModel?> _prepareFallbackModelAfterLiteRtFailure(
    String failedModelId,
  ) async {
    final models = await repository.getModels();
    final candidates = <AiManagedModel>[
      for (final model in models)
        if (model.modelId != failedModelId &&
            unsupportedReasonForModelIdInCurrentRuntime(
                  modelId: model.modelId,
                  nativeRuntimeInfo: _nativeRuntimeInfo,
                ) ==
                null &&
            _canAttemptImmediateFallbackModel(model))
          model,
    ]..sort((left, right) {
        final byPriority = _fallbackModelPriority(left)
            .compareTo(_fallbackModelPriority(right));
        if (byPriority != 0) {
          return byPriority;
        }
        return left.displayName.compareTo(right.displayName);
      });
    for (final candidate in candidates) {
      try {
        return await _ensureInstalledModelById(candidate.modelId);
      } catch (_) {
        continue;
      }
    }
    return null;
  }

  Future<bool> _switchActiveModelAfterLiteRtFailure({
    required String failedModelId,
    required String reason,
    required String source,
  }) async {
    final activeModel = await repository.getActiveModel();
    if (activeModel == null || activeModel.modelId != failedModelId) {
      return false;
    }
    final fallbackModel = await _prepareFallbackModelAfterLiteRtFailure(
      failedModelId,
    );
    if (fallbackModel == null) {
      return false;
    }
    await repository.setActiveModel(fallbackModel.modelId);
    final fallbackBackend = _defaultBackendForModelId(fallbackModel.modelId);
    final recoveryReason =
        'Switched to ${fallbackModel.displayName} because ${activeModel.displayName} failed to initialize on this phone. $reason';
    await _persistSelection(
      modelId: fallbackModel.modelId,
      selectedBackend: fallbackBackend,
      rankedBackends: <AiBackendType>[fallbackBackend],
      selectionReason: recoveryReason,
      calibrationState: AiCalibrationState.ready,
      performanceMode: AiPerformanceMode.balanced,
      manualOverrideBackend: null,
      lastFallbackReason: recoveryReason,
    );
    await repository.recordEvent(
      deviceKey: deviceKey,
      modelId: fallbackModel.modelId,
      backendType: fallbackBackend,
      eventType: 'model_auto_switched_after_runtime_failure',
      details:
          'Activated ${fallbackModel.displayName} after ${activeModel.displayName} failed during $source.',
      failureReason: reason,
    );
    unawaited(
      _diagnostics.logEvent(
        scope: 'ai.runtime',
        event: 'model_auto_switched_after_runtime_failure',
        data: <String, Object?>{
          'source': source,
          'failedModelId': activeModel.modelId,
          'failedModelDisplayName': activeModel.displayName,
          'fallbackModelId': fallbackModel.modelId,
          'fallbackModelDisplayName': fallbackModel.displayName,
          'fallbackBackend': fallbackBackend.value,
          'reason': reason,
        },
      ),
    );
    return true;
  }

  Future<void> _handleLiteRtEngineCreateFailure({
    required _AiRuntimeRoute route,
    required String reason,
  }) async {
    if (route.backendType != AiBackendType.androidLiteRtLm) {
      return;
    }
    final lowerReason = reason.toLowerCase();
    if (!_looksLikeLiteRtEngineCreateFailureText(lowerReason)) {
      return;
    }
    await _temporarilyBlockBackend(
      modelId: route.modelId,
      backendType: route.backendType,
      reason: reason,
    );
    _clearFailureCounts(route.sessionKey);
    await _unloadAllRuntimeModels();
    await _switchActiveModelAfterLiteRtFailure(
      failedModelId: route.modelId,
      reason: reason,
      source: 'runtime_request',
    );
  }

  String _missingBackendReason(AiBackendType backend) {
    return switch (backend) {
      AiBackendType.llamaVulkan =>
        'No Vulkan runtime artifact is registered for this model.',
      AiBackendType.androidLiteRtLm =>
        'No LiteRT-LM runtime artifact is registered for this model.',
      AiBackendType.androidQnnNpu =>
        'No Android NPU runtime artifact is registered for this model.',
      AiBackendType.iosCoreMlCpuOnly ||
      AiBackendType.iosCoreMlCpuGpu ||
      AiBackendType.iosCoreMlCpuNe ||
      AiBackendType.iosCoreMlAll =>
        'This app build does not include Core ML inference yet.',
      AiBackendType.llamaCpu => 'CPU inference is available.',
    };
  }

  List<AiBackendType> _decodeRankedBackends(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        final backends = decoded
            .whereType<String>()
            .map(AiBackendType.tryFromValue)
            .whereType<AiBackendType>()
            .toList(growable: false);
        if (backends.isNotEmpty) {
          return backends;
        }
      }
    } catch (_) {
      // Fall back to CPU below.
    }
    return const <AiBackendType>[AiBackendType.llamaCpu];
  }
}

class _AiRuntimeRoute {
  const _AiRuntimeRoute({
    required this.modelId,
    required this.modelDisplayName,
    required this.modelFileName,
    required this.backendType,
    required this.sessionKey,
  });

  final String modelId;
  final String modelDisplayName;
  final String modelFileName;
  final AiBackendType backendType;
  final String sessionKey;
}

class _TemporaryBackendBlock {
  const _TemporaryBackendBlock({
    required this.until,
    required this.reason,
  });

  final DateTime until;
  final String reason;
}

class _DefaultAiThermalGuardService extends ThermalGuardService {
  static const _snapshot = DeviceThermalSnapshot(
    level: DeviceThermalLevel.normal,
    source: 'manager_default_fallback',
    supportsNativeThermal: false,
  );

  @override
  Future<DeviceThermalSnapshot> getSnapshot() async => _snapshot;

  @override
  Stream<DeviceThermalSnapshot> watch() async* {
    yield _snapshot;
  }
}

class _AiRuntimeDecision {
  const _AiRuntimeDecision({
    required this.selectedBackend,
    required this.rankedBackends,
    required this.reason,
    required this.manualOverrideBackend,
    required this.selectedRuntimeExecutor,
  });

  final AiBackendType selectedBackend;
  final List<AiBackendType> rankedBackends;
  final String reason;
  final AiBackendType? manualOverrideBackend;
  final AiLiteRtExecutorPreference? selectedRuntimeExecutor;
}

class _ScenarioNoteBackendLock {
  const _ScenarioNoteBackendLock({
    required this.backendType,
    required this.reason,
  });

  final AiBackendType backendType;
  final String reason;
}

class _ProfileSnapshot {
  const _ProfileSnapshot({
    required this.backendType,
    this.runtimeExecutor,
    this.runtimeProfile,
    this.requestedRuntimeExecutor,
    this.actualRuntimeExecutor,
    required this.available,
    required this.compatible,
    required this.successful,
    required this.loadMs,
    required this.promptMs,
    required this.firstTokenMs,
    required this.decodeMsPerToken,
    required this.realisticCaseMs,
    required this.memoryMb,
    required this.stabilityPenalty,
    required this.thermalPenalty,
    required this.score,
    required this.failureReason,
  });

  factory _ProfileSnapshot.fromRecord(AiRuntimeProfileRecord record) {
    return _ProfileSnapshot(
      backendType: AiBackendType.fromValue(record.backendType),
      runtimeExecutor: record.runtimeExecutor,
      runtimeProfile: record.runtimeProfile,
      requestedRuntimeExecutor: record.requestedRuntimeExecutor,
      actualRuntimeExecutor: record.actualRuntimeExecutor,
      available: record.available,
      compatible: record.compatible,
      successful: record.successful,
      loadMs: record.loadMs,
      promptMs: record.promptMs,
      firstTokenMs: record.firstTokenMs,
      decodeMsPerToken: record.decodeMsPerToken,
      realisticCaseMs: record.realisticCaseMs,
      memoryMb: record.memoryMb,
      stabilityPenalty: record.stabilityPenalty,
      thermalPenalty: record.thermalPenalty,
      score: record.score,
      failureReason: record.failureReason,
    );
  }

  final AiBackendType backendType;
  final String? runtimeExecutor;
  final String? runtimeProfile;
  final String? requestedRuntimeExecutor;
  final String? actualRuntimeExecutor;
  final bool available;
  final bool compatible;
  final bool successful;
  final int loadMs;
  final int promptMs;
  final int firstTokenMs;
  final double decodeMsPerToken;
  final int realisticCaseMs;
  final double memoryMb;
  final double stabilityPenalty;
  final double thermalPenalty;
  final double score;
  final String? failureReason;

  _ProfileSnapshot copyWith({
    bool? available,
    bool? compatible,
    bool? successful,
    int? loadMs,
    int? promptMs,
    int? firstTokenMs,
    double? decodeMsPerToken,
    int? realisticCaseMs,
    double? memoryMb,
    double? stabilityPenalty,
    double? thermalPenalty,
    double? score,
    String? failureReason,
  }) {
    return _ProfileSnapshot(
      backendType: backendType,
      runtimeExecutor: runtimeExecutor,
      runtimeProfile: runtimeProfile,
      requestedRuntimeExecutor: requestedRuntimeExecutor,
      actualRuntimeExecutor: actualRuntimeExecutor,
      available: available ?? this.available,
      compatible: compatible ?? this.compatible,
      successful: successful ?? this.successful,
      loadMs: loadMs ?? this.loadMs,
      promptMs: promptMs ?? this.promptMs,
      firstTokenMs: firstTokenMs ?? this.firstTokenMs,
      decodeMsPerToken: decodeMsPerToken ?? this.decodeMsPerToken,
      realisticCaseMs: realisticCaseMs ?? this.realisticCaseMs,
      memoryMb: memoryMb ?? this.memoryMb,
      stabilityPenalty: stabilityPenalty ?? this.stabilityPenalty,
      thermalPenalty: thermalPenalty ?? this.thermalPenalty,
      score: score ?? this.score,
      failureReason: failureReason ?? this.failureReason,
    );
  }
}
