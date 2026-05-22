import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mind_flow/app_build_info.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:path/path.dart' as p;

typedef AiManagedModelDownloadUriResolver =
    Future<Uri?> Function(AiManagedModel model);

abstract interface class AiManagedModelDownloader {
  Future<String> downloadModel({
    required AiManagedModel model,
    required String targetPath,
  });
}

const _gemma4LiteRtLmModelId = 'gemma-4-e2b-it-litert-lm';
const _gemma4LiteRtLmDownloadUri =
    'https://huggingface.co/litert-community/gemma-4-E2B-it-litert-lm/resolve/main/gemma-4-E2B-it.litertlm?download=true';
const _gemma31bLiteRtLmModelId = 'gemma-3-1b-it-litert-lm';

final aiManagedModelDownloadUriResolverProvider =
    Provider<AiManagedModelDownloadUriResolver>((ref) {
  return defaultAiManagedModelDownloadUriResolver;
});

Future<Uri?> defaultAiManagedModelDownloadUriResolver(AiManagedModel model) async {
  switch (model.modelId) {
    case _gemma4LiteRtLmModelId:
      return Uri.parse(_gemma4LiteRtLmDownloadUri);
    case _gemma31bLiteRtLmModelId:
      return Uri.parse(mindFlowGemma31bDownloadUrl);
    default:
      return null;
  }
}

final aiManagedModelDownloaderProvider = Provider<AiManagedModelDownloader>((
  ref,
) {
  return HttpAiManagedModelDownloader(
    resolveDownloadUri: ref.watch(aiManagedModelDownloadUriResolverProvider),
  );
});

class HttpAiManagedModelDownloader implements AiManagedModelDownloader {
  HttpAiManagedModelDownloader({
    required this.resolveDownloadUri,
    HttpClient? httpClient,
  }) : _httpClient = httpClient;

  final AiManagedModelDownloadUriResolver resolveDownloadUri;
  final HttpClient? _httpClient;

  @override
  Future<String> downloadModel({
    required AiManagedModel model,
    required String targetPath,
  }) async {
    final uri = await resolveDownloadUri(model);
    final expectedSha256 = _expectedSha256(model.checksum);
    if (uri == null) {
      throw StateError(
        'No download source is configured for ${model.displayName}. '
        'Provide a download URI for ${model.modelId} before shipping this build.',
      );
    }

    final client = _httpClient ?? HttpClient();
    try {
      final request = await client.getUrl(uri);
      final response = await request.close();
      if (response.statusCode != HttpStatus.ok) {
        throw StateError(
          'Download failed for ${model.displayName} with HTTP ${response.statusCode}.',
        );
      }

      final targetFile = File(targetPath);
      await targetFile.parent.create(recursive: true);
      final tempFile = File('$targetPath.download');
      if (await tempFile.exists()) {
        await tempFile.delete();
      }

      final sink = tempFile.openWrite();
      var downloadedBytes = 0;
      try {
        await for (final chunk in response) {
          downloadedBytes += chunk.length;
          sink.add(chunk);
        }
      } finally {
        await sink.close();
      }

      if (model.expectedSizeBytes > 0 &&
          downloadedBytes != model.expectedSizeBytes) {
        try {
          if (await tempFile.exists()) {
            await tempFile.delete();
          }
        } catch (_) {
          // Ignore cleanup failures; the size mismatch is the real error.
        }
        throw StateError(
          'Downloaded ${model.displayName} with $downloadedBytes bytes, '
          'expected ${model.expectedSizeBytes}.',
        );
      }
      if (expectedSha256 != null) {
        final actualSha256 = await _computeFileSha256(tempFile);
        if (actualSha256 != expectedSha256) {
          try {
            if (await tempFile.exists()) {
              await tempFile.delete();
            }
          } catch (_) {
            // Ignore cleanup failures; the checksum mismatch is the real error.
          }
          throw StateError(
            'Downloaded ${model.displayName} with an unexpected SHA-256 checksum.',
          );
        }
      }

      if (await targetFile.exists()) {
        await targetFile.delete();
      }
      await tempFile.rename(targetPath);
      return p.normalize(targetPath);
    } finally {
      if (_httpClient == null) {
        client.close(force: true);
      }
    }
  }

  String? _expectedSha256(String? checksum) {
    final normalized = checksum?.trim().toLowerCase();
    if (normalized == null || normalized.isEmpty) {
      return null;
    }
    if (normalized.startsWith('sha256:')) {
      return normalized.substring('sha256:'.length);
    }
    return normalized;
  }

  Future<String> _computeFileSha256(File file) async {
    final digest = await sha256.bind(file.openRead()).first;
    return digest.toString().toLowerCase();
  }
}
