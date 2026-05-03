import 'dart:convert';

import 'package:mind_flow/ai/domain/entities/ai_backend_type.dart';
import 'package:mind_flow/ai/model_catalog.dart';
import 'package:mind_flow/ai/model_install_state.dart';
import 'package:mind_flow/ai/model_install_source.dart';

class AiManagedModelDefinition {
  const AiManagedModelDefinition({
    required this.modelId,
    required this.displayName,
    required this.fileName,
    required this.quantization,
    required this.runtimeCompatibilityVersion,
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

const aiRuntimeCompatibilityVersion = 'phase8-gemma-v4';

const aiBundledModelDefinitions = <AiManagedModelDefinition>[];

const aiOptionalModelDefinitions = <AiManagedModelDefinition>[
  AiManagedModelDefinition(
    modelId: 'gemma-4-e2b-it-q4_k_m',
    displayName: aiActiveModelLabel,
    fileName: aiActiveModelName,
    quantization: 'Q4_K_M',
    runtimeCompatibilityVersion: aiRuntimeCompatibilityVersion,
    preinstalled: false,
    defaultActive: true,
    installSource: AiModelInstallSource.appManagedDownload,
    expectedSizeBytes: 3427873312,
    artifactAssetByBackend: <AiBackendType, String?>{
      AiBackendType.llamaCpu: null,
      AiBackendType.llamaVulkan: null,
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

final aiDefaultManagedModelDefinition = aiOptionalModelDefinitions.first;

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

String? unsupportedReasonForManagedModelId(String modelId) {
  final definition = managedModelDefinitionById(modelId);
  if (definition == null || definition.supportedInCurrentRuntime) {
    return null;
  }
  return definition.unsupportedReason ??
      '${definition.displayName} is not supported by the current native runtime.';
}
