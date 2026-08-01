import 'dart:convert';

import 'package:mind_flow/ai/domain/entities/ai_backend_type.dart';
import 'package:mind_flow/ai/model_catalog.dart';
import 'package:mind_flow/ai/model_install_state.dart';
import 'package:mind_flow/ai/model_install_source.dart';

const aiRuntimeCompatibilityVersion = 'phase8-gemma-v4';
const aiRuntimeFamilyLlamaCppGguf = 'llama_cpp_gguf';
const aiRuntimeFamilyLiteRtLm = 'litert_lm';
const aiLiteRtLmUnsupportedReason =
    'LiteRT-LM is not available in this native runtime.';

class AiManagedModelDefinition {
  const AiManagedModelDefinition({
    required this.modelId,
    required this.displayName,
    required this.fileName,
    required this.quantization,
    required this.runtimeCompatibilityVersion,
    required this.runtimeFamily,
    required this.preinstalled,
    required this.defaultActive,
    required this.installSource,
    required this.expectedSizeBytes,
    this.supportedInCurrentRuntime = true,
    this.unsupportedReason,
    this.checksum,
    required this.artifactAssetByBackend,
  });

  final String modelId;
  final String displayName;
  final String fileName;
  final String quantization;
  final String runtimeCompatibilityVersion;
  final String runtimeFamily;
  final bool preinstalled;
  final bool defaultActive;
  final String installSource;
  final int expectedSizeBytes;
  final bool supportedInCurrentRuntime;
  final String? unsupportedReason;
  final String? checksum;
  final Map<AiBackendType, String?> artifactAssetByBackend;

  String get bundleAssetPath => 'assets/models/$fileName';

  String encodeArtifactManifestJson() {
    return jsonEncode({
      for (final entry in artifactAssetByBackend.entries)
        entry.key.value: entry.value,
    });
  }
}

const aiBundledModelDefinitions = <AiManagedModelDefinition>[];

const aiOptionalModelDefinitions = <AiManagedModelDefinition>[
  AiManagedModelDefinition(
    modelId: 'gemma-4-e2b-it-litert-lm',
    displayName: aiGemma4LiteRtModelLabel,
    fileName: aiGemma4LiteRtModelName,
    quantization: 'LiteRT-LM',
    runtimeCompatibilityVersion: aiRuntimeCompatibilityVersion,
    runtimeFamily: aiRuntimeFamilyLiteRtLm,
    preinstalled: false,
    defaultActive: true,
    installSource: AiModelInstallSource.appManagedDownload,
    expectedSizeBytes: 2588147712,
    checksum:
        'sha256:181938105e0eefd105961417e8da75903eacda102c4fce9ce90f50b97139a63c',
    artifactAssetByBackend: <AiBackendType, String?>{
      AiBackendType.llamaCpu: null,
      AiBackendType.llamaVulkan: null,
      AiBackendType.androidLiteRtLm: null,
      AiBackendType.androidQnnNpu: null,
      AiBackendType.iosCoreMlCpuOnly: null,
      AiBackendType.iosCoreMlCpuGpu: null,
      AiBackendType.iosCoreMlCpuNe: null,
      AiBackendType.iosCoreMlAll: null,
    },
  ),
  AiManagedModelDefinition(
    modelId: 'gemma-4-e2b-it-q4_k_m',
    displayName: aiGemma4GgufModelLabel,
    fileName: aiGemma4GgufModelName,
    quantization: 'Q4_K_M',
    runtimeCompatibilityVersion: aiRuntimeCompatibilityVersion,
    runtimeFamily: aiRuntimeFamilyLlamaCppGguf,
    preinstalled: false,
    defaultActive: false,
    installSource: AiModelInstallSource.manualLocalFile,
    expectedSizeBytes: 3427873312,
    artifactAssetByBackend: <AiBackendType, String?>{
      AiBackendType.llamaCpu: null,
      AiBackendType.llamaVulkan: null,
      AiBackendType.androidLiteRtLm: null,
      AiBackendType.androidQnnNpu: null,
      AiBackendType.iosCoreMlCpuOnly: null,
      AiBackendType.iosCoreMlCpuGpu: null,
      AiBackendType.iosCoreMlCpuNe: null,
      AiBackendType.iosCoreMlAll: null,
    },
  ),
  AiManagedModelDefinition(
    modelId: 'gemma-3-1b-it-litert-lm',
    displayName: aiGemma31bLiteRtModelLabel,
    fileName: aiGemma31bLiteRtModelName,
    quantization: 'LiteRT-LM',
    runtimeCompatibilityVersion: aiRuntimeCompatibilityVersion,
    runtimeFamily: aiRuntimeFamilyLiteRtLm,
    preinstalled: false,
    defaultActive: false,
    installSource: AiModelInstallSource.appManagedDownload,
    expectedSizeBytes: 584417280,
    checksum:
        'sha256:1325ae366d31950f137c9c357b9fa89448b176d76998180c08ceaca78bba98be',
    artifactAssetByBackend: <AiBackendType, String?>{
      AiBackendType.llamaCpu: null,
      AiBackendType.llamaVulkan: null,
      AiBackendType.androidLiteRtLm: null,
      AiBackendType.androidQnnNpu: null,
      AiBackendType.iosCoreMlCpuOnly: null,
      AiBackendType.iosCoreMlCpuGpu: null,
      AiBackendType.iosCoreMlCpuNe: null,
      AiBackendType.iosCoreMlAll: null,
    },
  ),
];

const aiAllManagedModelDefinitions = <AiManagedModelDefinition>[
  ...aiBundledModelDefinitions,
  ...aiOptionalModelDefinitions,
];

final aiDefaultManagedModelDefinition = aiOptionalModelDefinitions.firstWhere(
  (definition) => definition.defaultActive,
);

String defaultInstallStateForManagedModel(AiManagedModelDefinition definition) {
  return definition.preinstalled
      ? AiModelInstallState.ready
      : AiModelInstallState.notDownloaded;
}

AiManagedModelDefinition? managedModelDefinitionById(String modelId) {
  for (final definition in aiAllManagedModelDefinitions) {
    if (definition.modelId == modelId) {
      return definition;
    }
  }
  return null;
}

AiManagedModelDefinition? managedModelDefinitionByFileName(String fileName) {
  for (final definition in aiAllManagedModelDefinitions) {
    if (definition.fileName == fileName) {
      return definition;
    }
  }
  return null;
}

String runtimeFamilyForManagedModel(AiManagedModelDefinition definition) {
  return definition.runtimeFamily;
}

String? runtimeFamilyForModelId(String modelId) {
  return managedModelDefinitionById(modelId)?.runtimeFamily;
}

String? runtimeFamilyForFileName(String fileName) {
  return managedModelDefinitionByFileName(fileName)?.runtimeFamily;
}

String? unsupportedReasonForManagedModelId(String modelId) {
  final definition = managedModelDefinitionById(modelId);
  if (definition == null || definition.supportedInCurrentRuntime) {
    return null;
  }
  return definition.unsupportedReason ??
      '${definition.displayName} is not supported by the current native runtime.';
}
