import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mind_flow/ai/managed_model_artifact_verifier.dart';
import 'package:mind_flow/app_build_info.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:path/path.dart' as p;

typedef AiManagedModelDownloadUriResolver = Future<Uri?> Function(
    AiManagedModel model);
typedef AiManagedModelDownloadProgressCallback = Future<void> Function({
  required int downloadedBytes,
  required int totalBytes,
});

const _maxManagedModelRedirects = 5;

Uri requireSecureManagedModelDownloadUri(Uri uri) {
  if (uri.scheme.toLowerCase() != 'https' ||
      uri.host.trim().isEmpty ||
      uri.userInfo.isNotEmpty) {
    throw const ManagedModelIntegrityException(
      'download_source_insecure',
      'Managed AI models must use an approved HTTPS download source.',
    );
  }
  return uri;
}

bool isTrustedManagedModelRedirect({
  required Uri initialUri,
  required Uri redirectUri,
}) {
  requireSecureManagedModelDownloadUri(redirectUri);
  final initialHost = initialUri.host.toLowerCase();
  final redirectHost = redirectUri.host.toLowerCase();
  if (redirectHost == initialHost) {
    return true;
  }

  // Hugging Face serves pinned repository artifacts from its hf.co content
  // hosts. Other configured sources stay same-host by default.
  final initialIsHuggingFace = initialHost == 'huggingface.co' ||
      initialHost.endsWith('.huggingface.co');
  if (!initialIsHuggingFace) {
    return false;
  }
  return redirectHost == 'huggingface.co' ||
      redirectHost.endsWith('.huggingface.co') ||
      redirectHost == 'hf.co' ||
      redirectHost.endsWith('.hf.co');
}

abstract interface class AiManagedModelDownloader {
  Future<String> downloadModel({
    required AiManagedModel model,
    required String targetPath,
    AiManagedModelDownloadProgressCallback? onProgress,
  });
}

const _gemma4LiteRtLmModelId = 'gemma-4-e2b-it-litert-lm';
const _gemma4LiteRtLmDownloadUri =
    'https://huggingface.co/litert-community/gemma-4-E2B-it-litert-lm/resolve/9262660a1676eed6d0c477ab1a86344430854664/gemma-4-E2B-it.litertlm?download=true';
const _gemma31bLiteRtLmModelId = 'gemma-3-1b-it-litert-lm';

final aiManagedModelDownloadUriResolverProvider =
    Provider<AiManagedModelDownloadUriResolver>((ref) {
  return defaultAiManagedModelDownloadUriResolver;
});

Future<Uri?> defaultAiManagedModelDownloadUriResolver(
    AiManagedModel model) async {
  final configuredDownloadUrl = configuredAiManagedModelDownloadUrl(model);
  if (configuredDownloadUrl == null) {
    return null;
  }
  return Uri.parse(configuredDownloadUrl);
}

String? configuredAiManagedModelDownloadUrl(AiManagedModel model) {
  switch (model.modelId) {
    case _gemma4LiteRtLmModelId:
      return _gemma4LiteRtLmDownloadUri;
    case _gemma31bLiteRtLmModelId:
      final normalized = mindFlowGemma31bDownloadUrl.trim();
      return normalized.isEmpty ? null : normalized;
    default:
      return null;
  }
}

bool aiManagedModelHasConfiguredDownloadSource(AiManagedModel model) {
  return configuredAiManagedModelDownloadUrl(model) != null;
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
    AiManagedModelDownloadProgressCallback? onProgress,
  }) async {
    final resolvedUri = await resolveDownloadUri(model);
    requireManagedModelSha256(model.checksum);
    if (resolvedUri == null) {
      throw StateError(
        'No download source is configured for ${model.displayName}. '
        'Provide a download URI for ${model.modelId} before shipping this build.',
      );
    }
    final initialUri = requireSecureManagedModelDownloadUri(resolvedUri);

    final client = _httpClient ?? HttpClient();
    try {
      var currentUri = initialUri;
      HttpClientResponse? response;
      for (var redirectCount = 0;
          redirectCount <= _maxManagedModelRedirects;
          redirectCount += 1) {
        final request = await client.getUrl(currentUri);
        request.followRedirects = false;
        response = await request.close();
        if (!response.isRedirect) {
          break;
        }
        if (redirectCount == _maxManagedModelRedirects) {
          await response.drain<void>();
          throw const ManagedModelIntegrityException(
            'download_redirect_limit',
            'The managed AI model download used too many redirects.',
          );
        }
        final location = response.headers.value(HttpHeaders.locationHeader);
        await response.drain<void>();
        if (location == null || location.trim().isEmpty) {
          throw const ManagedModelIntegrityException(
            'download_redirect_invalid',
            'The managed AI model download returned an invalid redirect.',
          );
        }
        final redirectUri = currentUri.resolve(location);
        if (!isTrustedManagedModelRedirect(
          initialUri: initialUri,
          redirectUri: redirectUri,
        )) {
          throw const ManagedModelIntegrityException(
            'download_redirect_untrusted',
            'The managed AI model download redirected to an unapproved host.',
          );
        }
        currentUri = redirectUri;
      }
      if (response == null) {
        throw const ManagedModelIntegrityException(
          'download_response_missing',
          'The managed AI model download did not return a response.',
        );
      }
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
      var lastReportedBytes = 0;
      var lastReportedAt = DateTime.fromMillisecondsSinceEpoch(0);
      try {
        try {
          await for (final chunk in response) {
            final nextDownloadedBytes = downloadedBytes + chunk.length;
            if (model.expectedSizeBytes > 0 &&
                nextDownloadedBytes > model.expectedSizeBytes) {
              throw const ManagedModelIntegrityException(
                'size_mismatch',
                'The managed AI model download exceeded its expected size.',
              );
            }
            downloadedBytes = nextDownloadedBytes;
            sink.add(chunk);
            if (onProgress != null) {
              final now = DateTime.now();
              final shouldReport = downloadedBytes == model.expectedSizeBytes ||
                  downloadedBytes - lastReportedBytes >= 8 * 1024 * 1024 ||
                  now.difference(lastReportedAt) >=
                      const Duration(milliseconds: 400);
              if (shouldReport) {
                lastReportedBytes = downloadedBytes;
                lastReportedAt = now;
                await onProgress(
                  downloadedBytes: downloadedBytes,
                  totalBytes: model.expectedSizeBytes,
                );
              }
            }
          }
        } finally {
          await sink.close();
        }
      } catch (_) {
        if (await tempFile.exists()) {
          await tempFile.delete();
        }
        rethrow;
      }

      if (onProgress != null &&
          downloadedBytes > 0 &&
          downloadedBytes != lastReportedBytes) {
        await onProgress(
          downloadedBytes: downloadedBytes,
          totalBytes: model.expectedSizeBytes,
        );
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
