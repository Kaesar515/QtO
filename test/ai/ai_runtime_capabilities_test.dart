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

  test('deriveAiRuntimeCapabilities keeps image chat disabled without probe',
      () {
    final capabilities = deriveAiRuntimeCapabilities(
      const <String, Object?>{
        'supportsLiteRtLmRuntime': true,
        'supportsMultimodalSymbols': true,
        'visionProbePassed': false,
      },
    );

    expect(capabilities.supportsTextChat, isTrue);
    expect(capabilities.supportsImageChat, isFalse);
    expect(capabilities.supportsImageNoteRefine, isFalse);
    expect(capabilities.usesOcrOnlyForChatImages, isTrue);
  });

  test('deriveAiRuntimeCapabilities enables image chat only after probe passes',
      () {
    final capabilities = deriveAiRuntimeCapabilities(
      const <String, Object?>{
        'supportsLiteRtLmRuntime': true,
        'supportsMultimodalSymbols': true,
        'visionProbePassed': true,
      },
    );

    expect(capabilities.supportsImageChat, isTrue);
    expect(capabilities.supportsImageNoteRefine, isFalse);
  });

  test(
      'deriveAiRuntimeCapabilities keeps note image refine disabled until note probe passes',
      () {
    final capabilities = deriveAiRuntimeCapabilities(
      const <String, Object?>{
        'supportsLiteRtLmRuntime': true,
        'supportsMultimodalSymbols': true,
        'visionProbePassed': true,
      },
    );

    expect(capabilities.supportsImageChat, isTrue);
    expect(capabilities.supportsImageNoteRefine, isFalse);
    expect(capabilities.usesOcrOnlyForNoteImages, isTrue);
  });

  test(
      'deriveAiRuntimeCapabilities honors an explicit persisted probe override',
      () {
    final capabilities = deriveAiRuntimeCapabilities(
      const <String, Object?>{
        'supportsLiteRtLmRuntime': true,
        'supportsMultimodalSymbols': true,
        'visionProbePassed': false,
      },
      visionProbePassedOverride: true,
    );

    expect(capabilities.supportsImageChat, isTrue);
    expect(capabilities.usesOcrOnlyForChatImages, isFalse);
  });

  test(
      'deriveAiRuntimeCapabilities enables note image refine only after a note probe override passes',
      () {
    final capabilities = deriveAiRuntimeCapabilities(
      const <String, Object?>{
        'supportsLiteRtLmRuntime': true,
        'supportsMultimodalSymbols': true,
        'visionProbePassed': false,
      },
      visionProbePassedOverride: true,
      noteVisionProbePassedOverride: true,
    );

    expect(capabilities.supportsImageChat, isTrue);
    expect(capabilities.supportsImageNoteRefine, isTrue);
    expect(capabilities.usesOcrOnlyForNoteImages, isFalse);
  });
}
