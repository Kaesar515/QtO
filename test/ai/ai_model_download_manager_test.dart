import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/ai/ai_model_download_manager.dart';
import 'package:mind_flow/ai/managed_model_artifact_verifier.dart';
import 'package:mind_flow/ai/model_catalog.dart';
import 'package:mind_flow/ai/model_library_catalog.dart';
import 'package:mind_flow/ai/model_install_source.dart';
import 'package:mind_flow/database/app_database.dart';

void main() {
  group('defaultAiManagedModelDownloadUriResolver', () {
    test('managed model URLs require HTTPS without embedded credentials', () {
      expect(
        requireSecureManagedModelDownloadUri(
          Uri.parse('https://models.example.com/model.bin'),
        ),
        Uri.parse('https://models.example.com/model.bin'),
      );
      for (final value in <String>[
        'http://models.example.com/model.bin',
        'https://user:secret@models.example.com/model.bin',
        '/relative/model.bin',
      ]) {
        expect(
          () => requireSecureManagedModelDownloadUri(Uri.parse(value)),
          throwsA(
            isA<ManagedModelIntegrityException>().having(
              (error) => error.code,
              'code',
              'download_source_insecure',
            ),
          ),
        );
      }
    });

    test('redirects stay on the source host or approved Hugging Face hosts',
        () {
      final huggingFace = Uri.parse(
        'https://huggingface.co/example/model/resolve/commit/model.bin',
      );
      expect(
        isTrustedManagedModelRedirect(
          initialUri: huggingFace,
          redirectUri: Uri.parse('https://cdn-lfs.hf.co/model.bin'),
        ),
        isTrue,
      );
      expect(
        () => isTrustedManagedModelRedirect(
          initialUri: huggingFace,
          redirectUri: Uri.parse('http://cdn-lfs.hf.co/model.bin'),
        ),
        throwsA(
          isA<ManagedModelIntegrityException>().having(
            (error) => error.code,
            'code',
            'download_source_insecure',
          ),
        ),
      );
      expect(
        isTrustedManagedModelRedirect(
          initialUri: huggingFace,
          redirectUri: Uri.parse('https://attacker.example/model.bin'),
        ),
        isFalse,
      );

      final githubMedia = Uri.parse(
        'https://media.githubusercontent.com/org/repo/model.bin',
      );
      expect(
        isTrustedManagedModelRedirect(
          initialUri: githubMedia,
          redirectUri: Uri.parse(
            'https://media.githubusercontent.com/org/repo/other.bin',
          ),
        ),
        isTrue,
      );
      expect(
        isTrustedManagedModelRedirect(
          initialUri: githubMedia,
          redirectUri: Uri.parse('https://github.com/org/repo/model.bin'),
        ),
        isFalse,
      );
    });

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
        'https://huggingface.co/litert-community/gemma-4-E2B-it-litert-lm/resolve/9262660a1676eed6d0c477ab1a86344430854664/gemma-4-E2B-it.litertlm?download=true',
      );
      expect(
        baseUri?.toString(),
        'https://media.githubusercontent.com/media/Kaesar515/QtO_models/d96c2084312ee8575d8b70a08aac95fdafa5d05f/models/gemma3-1b-it-int4.litertlm',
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

    test('every app-managed model has a strict SHA-256 identity', () {
      final sha256Pattern = RegExp(r'^sha256:[0-9a-f]{64}$');
      final downloadableModels = aiAllManagedModelDefinitions.where(
        (definition) =>
            definition.installSource == AiModelInstallSource.appManagedDownload,
      );

      expect(downloadableModels, isNotEmpty);
      for (final model in downloadableModels) {
        expect(
          model.checksum,
          isNotNull,
          reason: '${model.modelId} must declare a SHA-256 checksum.',
        );
        expect(
          sha256Pattern.hasMatch(model.checksum!),
          isTrue,
          reason: '${model.modelId} must use sha256:<64 lowercase hex>.',
        );
      }
    });
  });
}
