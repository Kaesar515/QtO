import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/ai/ai_orchestrator.dart';
import 'package:mind_flow/ai/domain/ai_multimodal_request.dart';

void main() {
  test('encode/decode isolate image payload preserves multimodal inputs', () {
    final image = AiImageInput(
      path: '/tmp/sample.jpg',
      bytes: Uint8List.fromList(<int>[1, 2, 3, 4]),
      mimeType: 'image/jpeg',
      width: 64,
      height: 32,
    );

    final encoded = encodeImagesForIsolateForTesting(<AiImageInput>[image]);
    final decoded = decodeImagesFromIsolateForTesting(encoded);

    expect(decoded, hasLength(1));
    expect(decoded.single.path, image.path);
    expect(decoded.single.mimeType, image.mimeType);
    expect(decoded.single.width, image.width);
    expect(decoded.single.height, image.height);
    expect(decoded.single.bytes, orderedEquals(image.bytes));
  });
}
