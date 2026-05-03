import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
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

final aiManagedModelDownloadUriResolverProvider =
    Provider<AiManagedModelDownloadUriResolver>((ref) {
  return (_) async => null;
});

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
}
