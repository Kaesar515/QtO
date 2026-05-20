import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/ai/application/ai_image_input_preprocessor.dart';

void main() {
  group('DefaultAiImageInputPreprocessor', () {
    test('prepares a supported image file into an AiImageInput', () async {
      final tempDirectory = await Directory.systemTemp.createTemp(
        'mindflow_image_preprocessor',
      );
      addTearDown(() async {
        if (await tempDirectory.exists()) {
          await tempDirectory.delete(recursive: true);
        }
      });

      final imageFile = File('${tempDirectory.path}\\sample.jpg');
      await imageFile.writeAsBytes(const <int>[1, 2, 3, 4]);

      const preprocessor = DefaultAiImageInputPreprocessor();
      final prepared = await preprocessor.prepare(imageFile.path);

      expect(prepared, isNotNull);
      expect(prepared!.path, imageFile.path);
      expect(prepared.bytes, const <int>[1, 2, 3, 4]);
      expect(prepared.mimeType, 'image/jpeg');
      expect(prepared.width, 0);
      expect(prepared.height, 0);
    });

    test('returns null for unsupported file extensions', () async {
      final tempDirectory = await Directory.systemTemp.createTemp(
        'mindflow_image_preprocessor_unsupported',
      );
      addTearDown(() async {
        if (await tempDirectory.exists()) {
          await tempDirectory.delete(recursive: true);
        }
      });

      final imageFile = File('${tempDirectory.path}\\sample.txt');
      await imageFile.writeAsString('not an image');

      const preprocessor = DefaultAiImageInputPreprocessor();
      final prepared = await preprocessor.prepare(imageFile.path);

      expect(prepared, isNull);
    });
  });
}
