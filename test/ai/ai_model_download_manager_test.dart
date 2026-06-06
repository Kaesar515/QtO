import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/ai/ai_model_download_manager.dart';
import 'package:mind_flow/ai/model_catalog.dart';
import 'package:mind_flow/ai/model_library_catalog.dart';
import 'package:mind_flow/ai/model_install_source.dart';
import 'package:mind_flow/database/app_database.dart';

void main() {
  group('defaultAiManagedModelDownloadUriResolver', () {
    test('returns release model download urls by default', () async {
      final now = DateTime.utc(2026, 5, 3);
      final proModel = AiManagedModel(
        modelId: 'gemma-4-e2b-it-litert-lm',
        displayName: 'QtO Pro AI',
        modelFileName: 'gemma-4-E2B-it.litertlm',
        quantization: 'LiteRT-LM',
        runtimeCompatibilityVersion: 'phase8-gemma-v4',
        installSource: AiModelInstallSource.appManagedDownload,
        artifactManifestJson: '{}',
        checksum:
            'sha256:ab7838cdfc8f77e54d8ca45eadceb20452d9f01e4bfade03e5dce27911b27e42',
        expectedSizeBytes: 2583085056,
        installState: 'not_downloaded',
        isActive: false,
        isUserPreferred: false,
        isPreinstalled: false,
        downloadRetryCount: 0,
        createdAt: now,
        updatedAt: now,
      );
      final baseModel = AiManagedModel(
        modelId: 'gemma-3-1b-it-litert-lm',
        displayName: 'QtO Base AI',
        modelFileName: 'gemma3-1b-it-int4.litertlm',
        quantization: 'LiteRT-LM',
        runtimeCompatibilityVersion: 'phase8-gemma-v4',
        installSource: AiModelInstallSource.appManagedDownload,
        artifactManifestJson: '{}',
        expectedSizeBytes: 584417280,
        installState: 'not_downloaded',
        isActive: false,
        isUserPreferred: false,
        isPreinstalled: false,
        downloadRetryCount: 0,
        createdAt: now,
        updatedAt: now,
      );

      final proUri = await defaultAiManagedModelDownloadUriResolver(proModel);
      final baseUri = await defaultAiManagedModelDownloadUriResolver(baseModel);

      expect(
        proUri?.toString(),
        'https://huggingface.co/litert-community/gemma-4-E2B-it-litert-lm/resolve/main/gemma-4-E2B-it.litertlm?download=true',
      );
      expect(
        baseUri?.toString(),
        'https://media.githubusercontent.com/media/Kaesar515/QtO_models/refs/heads/main/models/gemma3-1b-it-int4.litertlm',
      );
    });

    test('release model catalog removes the bundled Qwen path', () {
      expect(
        aiKnownModelNames.any((name) => name.toLowerCase().contains('qwen')),
        isFalse,
      );
      expect(
        aiAllManagedModelDefinitions.any(
          (definition) => definition.modelId.contains('qwen'),
        ),
        isFalse,
      );
    });
  });
}
