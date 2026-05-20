import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mind_flow/ai/domain/ai_multimodal_request.dart';
import 'package:path/path.dart' as p;

final aiImageInputPreprocessorProvider = Provider<AiImageInputPreprocessor>((
  ref,
) {
  return const DefaultAiImageInputPreprocessor();
});

abstract class AiImageInputPreprocessor {
  const AiImageInputPreprocessor();

  Future<AiImageInput?> prepare(String path);

  Future<List<AiImageInput>> prepareMany(Iterable<String> paths) async {
    final prepared = <AiImageInput>[];
    for (final rawPath in paths) {
      final image = await prepare(rawPath);
      if (image != null) {
        prepared.add(image);
      }
    }
    return prepared;
  }
}

class DefaultAiImageInputPreprocessor extends AiImageInputPreprocessor {
  const DefaultAiImageInputPreprocessor();

  static const Set<String> _supportedImageExtensions = <String>{
    '.png',
    '.jpg',
    '.jpeg',
    '.webp',
    '.heic',
    '.heif',
    '.bmp',
  };

  @override
  Future<AiImageInput?> prepare(String path) async {
    final normalizedPath = path.trim();
    if (normalizedPath.isEmpty || !_isSupportedImagePath(normalizedPath)) {
      return null;
    }

    final file = File(normalizedPath);
    if (!await file.exists()) {
      return null;
    }

    final bytes = await file.readAsBytes();
    if (bytes.isEmpty) {
      return null;
    }

    return AiImageInput(
      path: normalizedPath,
      bytes: bytes,
      mimeType: _mimeTypeFor(normalizedPath),
      width: 0,
      height: 0,
    );
  }

  bool _isSupportedImagePath(String filePath) {
    final extension = p.extension(filePath).toLowerCase();
    return _supportedImageExtensions.contains(extension);
  }

  String _mimeTypeFor(String path) {
    final lower = path.toLowerCase();
    if (lower.endsWith('.png')) {
      return 'image/png';
    }
    if (lower.endsWith('.webp')) {
      return 'image/webp';
    }
    if (lower.endsWith('.bmp')) {
      return 'image/bmp';
    }
    if (lower.endsWith('.heic')) {
      return 'image/heic';
    }
    if (lower.endsWith('.heif')) {
      return 'image/heif';
    }
    return 'image/jpeg';
  }
}
