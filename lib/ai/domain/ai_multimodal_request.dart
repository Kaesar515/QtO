import 'package:flutter/foundation.dart';

@immutable
class AiImageInput {
  const AiImageInput({
    required this.path,
    required this.bytes,
    required this.mimeType,
    required this.width,
    required this.height,
  });

  final String path;
  final Uint8List bytes;
  final String mimeType;
  final int width;
  final int height;
}

@immutable
class AiMultimodalRequest {
  const AiMultimodalRequest({
    required this.textPayload,
    this.images = const <AiImageInput>[],
  });

  final String textPayload;
  final List<AiImageInput> images;

  bool get hasImages => images.isNotEmpty;
}
