import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/ai/ai_model_download_manager.dart';
import 'package:mind_flow/ai/model_install_source.dart';
import 'package:mind_flow/database/app_database.dart';

void main() {
  group('defaultAiManagedModelDownloadUriResolver', () {
    test('returns the LiteRT-LM download uri only for the LiteRT model', () async {
      final now = DateTime.utc(2026, 5, 3);
      final liteRtModel = AiManagedModel(
        modelId: 'gemma-4-e2b-it-litert-lm',
        displayName: 'Gemma 4 E2B LiteRT-LM',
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
        isPreinstalled: false,
        createdAt: now,
        updatedAt: now,
      );
      final ggufModel = AiManagedModel(
        modelId: 'gemma-4-e2b-it-q4_k_m',
        displayName: 'Gemma 4 E2B GGUF',
        modelFileName: 'gemma-4-E2B-it-Q4_K_M.gguf',
        quantization: 'Q4_K_M',
        runtimeCompatibilityVersion: 'phase8-gemma-v4',
        installSource: AiModelInstallSource.manualLocalFile,
        artifactManifestJson: '{}',
        expectedSizeBytes: 3427873312,
        installState: 'not_downloaded',
        isActive: true,
        isPreinstalled: false,
        createdAt: now,
        updatedAt: now,
      );

      final liteRtUri = await defaultAiManagedModelDownloadUriResolver(liteRtModel);
      final ggufUri = await defaultAiManagedModelDownloadUriResolver(ggufModel);

      expect(
        liteRtUri?.toString(),
        'https://huggingface.co/litert-community/gemma-4-E2B-it-litert-lm/resolve/main/gemma-4-E2B-it.litertlm?download=true',
      );
      expect(ggufUri, isNull);
    });
  });
}
