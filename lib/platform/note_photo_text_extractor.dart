import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

final notePhotoTextExtractorProvider =
    Provider<NotePhotoTextExtractor>((ref) {
  return const NotePhotoTextExtractor();
});

class ExtractedNotePhotoText {
  const ExtractedNotePhotoText({
    required this.filePath,
    required this.fileName,
    required this.text,
  });

  final String filePath;
  final String fileName;
  final String text;

  static ExtractedNotePhotoText? fromMap(Map<dynamic, dynamic>? map) {
    if (map == null) {
      return null;
    }
    final filePath = map['filePath'];
    final fileName = map['fileName'];
    final text = map['text'];
    if (filePath is! String || fileName is! String || text is! String) {
      return null;
    }
    final normalizedText = text.trim();
    if (normalizedText.isEmpty) {
      return null;
    }
    return ExtractedNotePhotoText(
      filePath: filePath,
      fileName: fileName,
      text: normalizedText,
    );
  }
}

class NotePhotoTextExtractor {
  const NotePhotoTextExtractor();

  static const MethodChannel _channel =
      MethodChannel('mindflow/note_photo_text_extractor');
  static const Set<String> _supportedImageExtensions = <String>{
    '.png',
    '.jpg',
    '.jpeg',
    '.webp',
    '.heic',
    '.heif',
    '.bmp',
  };

  Future<List<ExtractedNotePhotoText>> extractTextFromImages(
    Iterable<String> filePaths,
  ) async {
    if (!_supportsPlatform) {
      return const <ExtractedNotePhotoText>[];
    }

    final normalizedPaths = filePaths
        .map((path) => path.trim())
        .where((path) => path.isNotEmpty && _isSupportedImagePath(path))
        .toSet()
        .toList(growable: false);
    if (normalizedPaths.isEmpty) {
      return const <ExtractedNotePhotoText>[];
    }

    try {
      final rawResult = await _channel.invokeListMethod<dynamic>(
        'extractTextFromImages',
        <String, Object>{
          'paths': normalizedPaths,
        },
      );
      if (rawResult == null || rawResult.isEmpty) {
        return const <ExtractedNotePhotoText>[];
      }

      final extracted = <ExtractedNotePhotoText>[];
      for (final item in rawResult) {
        final parsed = item is Map
            ? ExtractedNotePhotoText.fromMap(item)
            : null;
        if (parsed != null) {
          extracted.add(parsed);
        }
      }
      return extracted;
    } on PlatformException {
      // OCR is best-effort. AI note processing should continue even when the
      // native text extractor is unavailable or a specific image cannot be read.
      return const <ExtractedNotePhotoText>[];
    }
  }

  bool get _supportsPlatform => Platform.isAndroid || Platform.isIOS;

  bool _isSupportedImagePath(String filePath) {
    final extension = p.extension(filePath).toLowerCase();
    return _supportedImageExtensions.contains(extension);
  }
}
