import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/ai/domain/ai_runtime_capabilities.dart';

void main() {
  test('deriveAiRuntimeCapabilities defaults image understanding to OCR-only',
      () {
    final capabilities = deriveAiRuntimeCapabilities(
      const <String, Object?>{},
    );

    expect(capabilities.supportsTextChat, isTrue);
    expect(capabilities.supportsTextNoteRefine, isTrue);
    expect(capabilities.supportsImageChat, isFalse);
    expect(capabilities.supportsImageNoteRefine, isFalse);
    expect(capabilities.usesOcrOnlyForChatImages, isTrue);
    expect(capabilities.usesOcrOnlyForNoteImages, isTrue);
  });

  test('deriveAiRuntimeCapabilities surfaces explicit image support flags', () {
    final capabilities = deriveAiRuntimeCapabilities(
      const <String, Object?>{
        'supportsImageChat': true,
        'supportsImageNoteRefine': true,
      },
    );

    expect(capabilities.supportsImageChat, isTrue);
    expect(capabilities.supportsImageNoteRefine, isTrue);
  });
}
