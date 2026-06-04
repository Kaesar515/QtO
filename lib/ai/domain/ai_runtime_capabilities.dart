import 'package:flutter/foundation.dart';

@immutable
class AiRuntimeCapabilities {
  const AiRuntimeCapabilities({
    required this.supportsTextChat,
    required this.supportsTextNoteRefine,
    required this.supportsImageChat,
    required this.supportsImageNoteRefine,
  });

  final bool supportsTextChat;
  final bool supportsTextNoteRefine;
  final bool supportsImageChat;
  final bool supportsImageNoteRefine;

  bool get usesOcrOnlyForChatImages => !supportsImageChat;
  bool get usesOcrOnlyForNoteImages => !supportsImageNoteRefine;
}

AiRuntimeCapabilities deriveAiRuntimeCapabilities(
  Map<String, Object?> nativeRuntimeInfo, {
  bool? visionProbePassedOverride,
  bool? noteVisionProbePassedOverride,
}) {
  final supportsLiteRtLmRuntime =
      nativeRuntimeInfo['supportsLiteRtLmRuntime'] == true;
  final supportsMultimodalSymbols =
      nativeRuntimeInfo['supportsMultimodalSymbols'] == true;
  final visionProbePassed =
      visionProbePassedOverride ?? nativeRuntimeInfo['visionProbePassed'] == true;
  final noteVisionProbePassed = noteVisionProbePassedOverride == true;

  return AiRuntimeCapabilities(
    supportsTextChat: true,
    supportsTextNoteRefine: true,
    supportsImageChat:
        supportsLiteRtLmRuntime &&
        supportsMultimodalSymbols &&
        visionProbePassed,
    supportsImageNoteRefine:
        supportsLiteRtLmRuntime &&
        supportsMultimodalSymbols &&
        noteVisionProbePassed,
  );
}
