import 'package:mind_flow/ai/domain/entities/ai_backend_type.dart';
import 'package:mind_flow/ai/model_library_catalog.dart';

class AiModelRuntimePolicyError extends StateError {
  AiModelRuntimePolicyError(super.message);
}

AiManagedModelDefinition managedModelDefinitionByIdOrThrow(String modelId) {
  final definition = managedModelDefinitionById(modelId);
  if (definition == null) {
    throw AiModelRuntimePolicyError('Unknown AI model id: $modelId');
  }
  return definition;
}

AiManagedModelDefinition managedModelDefinitionByFileNameOrThrow(
  String fileName,
) {
  final definition = managedModelDefinitionByFileName(fileName);
  if (definition == null) {
    throw AiModelRuntimePolicyError('Unknown AI model file name: $fileName');
  }
  return definition;
}

String runtimeFamilyForModelIdOrThrow(String modelId) {
  return managedModelDefinitionByIdOrThrow(modelId).runtimeFamily;
}

String runtimeFamilyForModelFileNameOrThrow(String fileName) {
  return managedModelDefinitionByFileNameOrThrow(fileName).runtimeFamily;
}

AiBackendType defaultBackendForModelId(String modelId) {
  final runtimeFamily = runtimeFamilyForModelIdOrThrow(modelId);

  switch (runtimeFamily) {
    case aiRuntimeFamilyLiteRtLm:
      return AiBackendType.androidLiteRtLm;
    case aiRuntimeFamilyLlamaCppGguf:
      return AiBackendType.llamaCpu;
    default:
      throw AiModelRuntimePolicyError(
        'Unknown runtime family for model $modelId: $runtimeFamily',
      );
  }
}

AiBackendType defaultBackendForModelFileName(String modelFileName) {
  final runtimeFamily = runtimeFamilyForModelFileNameOrThrow(modelFileName);

  switch (runtimeFamily) {
    case aiRuntimeFamilyLiteRtLm:
      return AiBackendType.androidLiteRtLm;
    case aiRuntimeFamilyLlamaCppGguf:
      return AiBackendType.llamaCpu;
    default:
      throw AiModelRuntimePolicyError(
        'Unknown runtime family for model file $modelFileName: '
        '$runtimeFamily',
      );
  }
}

AiBackendType repairBackendForModelId({
  required String modelId,
  required AiBackendType currentBackend,
}) {
  try {
    ensureBackendMatchesModelId(
      modelId: modelId,
      backend: currentBackend,
    );
    return currentBackend;
  } catch (_) {
    return defaultBackendForModelId(modelId);
  }
}

AiBackendType repairBackendForModelFileName({
  required String modelFileName,
  required AiBackendType currentBackend,
}) {
  try {
    ensureBackendMatchesModelFileName(
      modelFileName: modelFileName,
      backend: currentBackend,
    );
    return currentBackend;
  } catch (_) {
    return defaultBackendForModelFileName(modelFileName);
  }
}

List<AiBackendType> compatibleBackendsForRuntimeFamily(String runtimeFamily) {
  switch (runtimeFamily) {
    case aiRuntimeFamilyLlamaCppGguf:
      return const <AiBackendType>[
        AiBackendType.llamaVulkan,
        AiBackendType.llamaCpu,
        AiBackendType.androidQnnNpu,
      ];
    case aiRuntimeFamilyLiteRtLm:
      return const <AiBackendType>[AiBackendType.androidLiteRtLm];
    default:
      throw AiModelRuntimePolicyError(
        'Unknown AI runtime family: $runtimeFamily',
      );
  }
}

bool isBackendCompatibleWithRuntimeFamily(
  String runtimeFamily,
  AiBackendType backend,
) {
  return compatibleBackendsForRuntimeFamily(runtimeFamily).contains(backend);
}

bool nativeRuntimeSupportsLiteRtLm(Map<String, Object?> nativeRuntimeInfo) {
  final raw = nativeRuntimeInfo['supportsLiteRtLmRuntime'];
  if (raw is bool) {
    return raw;
  }
  final normalized = raw?.toString().trim().toLowerCase();
  return normalized == 'true' || normalized == '1';
}

List<AiBackendType> backendsForModelIdInCurrentRuntime({
  required String modelId,
  required Map<String, Object?> nativeRuntimeInfo,
  bool isAndroidPlatform = false,
  bool isIosPlatform = false,
}) {
  final definition = managedModelDefinitionByIdOrThrow(modelId);
  switch (definition.runtimeFamily) {
    case aiRuntimeFamilyLlamaCppGguf:
      if (isIosPlatform) {
        return const <AiBackendType>[
          AiBackendType.llamaCpu,
          AiBackendType.iosCoreMlCpuOnly,
          AiBackendType.iosCoreMlCpuGpu,
          AiBackendType.iosCoreMlCpuNe,
          AiBackendType.iosCoreMlAll,
        ];
      }
      if (isAndroidPlatform) {
        return const <AiBackendType>[
          AiBackendType.llamaCpu,
          AiBackendType.llamaVulkan,
          AiBackendType.androidQnnNpu,
        ];
      }
      return const <AiBackendType>[AiBackendType.llamaCpu];
    case aiRuntimeFamilyLiteRtLm:
      if (!isAndroidPlatform ||
          unsupportedReasonForModelIdInCurrentRuntime(
                modelId: modelId,
                nativeRuntimeInfo: nativeRuntimeInfo,
              ) !=
              null) {
        return const <AiBackendType>[];
      }
      return const <AiBackendType>[AiBackendType.androidLiteRtLm];
    default:
      throw AiModelRuntimePolicyError(
        'Unknown AI runtime family: ${definition.runtimeFamily}',
      );
  }
}

String? unsupportedReasonForModelIdInCurrentRuntime({
  required String modelId,
  required Map<String, Object?> nativeRuntimeInfo,
}) {
  final definition = managedModelDefinitionByIdOrThrow(modelId);
  if (!definition.supportedInCurrentRuntime) {
    return definition.unsupportedReason ??
        '${definition.displayName} is not supported by the current native runtime.';
  }
  if (definition.runtimeFamily != aiRuntimeFamilyLiteRtLm) {
    return null;
  }
  if (nativeRuntimeSupportsLiteRtLm(nativeRuntimeInfo)) {
    return null;
  }
  final explicitReason =
      nativeRuntimeInfo['liteRtLmRuntimeUnavailableReason']?.toString().trim();
  if (explicitReason != null && explicitReason.isNotEmpty) {
    return explicitReason;
  }
  final bridgeError = nativeRuntimeInfo['error']?.toString().trim();
  if (bridgeError != null && bridgeError.isNotEmpty) {
    return bridgeError;
  }
  return aiLiteRtLmUnsupportedReason;
}

void ensureBackendMatchesModelId({
  required String modelId,
  required AiBackendType backend,
}) {
  final runtimeFamily = runtimeFamilyForModelIdOrThrow(modelId);
  if (!isBackendCompatibleWithRuntimeFamily(runtimeFamily, backend)) {
    throw AiModelRuntimePolicyError(
      'Backend ${backend.value} is not compatible with model $modelId '
      '(runtime family: $runtimeFamily).',
    );
  }
}

void ensureBackendMatchesModelFileName({
  required String modelFileName,
  required AiBackendType backend,
}) {
  final runtimeFamily = runtimeFamilyForModelFileNameOrThrow(modelFileName);
  if (!isBackendCompatibleWithRuntimeFamily(runtimeFamily, backend)) {
    throw AiModelRuntimePolicyError(
      'Backend ${backend.value} is not compatible with model file '
      '$modelFileName (runtime family: $runtimeFamily).',
    );
  }
}
