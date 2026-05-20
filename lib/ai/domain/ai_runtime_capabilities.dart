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
  Map<String, Object?> nativeRuntimeInfo,
) {
  return AiRuntimeCapabilities(
    supportsTextChat: true,
    supportsTextNoteRefine: true,
    supportsImageChat: nativeRuntimeInfo['supportsImageChat'] == true,
    supportsImageNoteRefine:
        nativeRuntimeInfo['supportsImageNoteRefine'] == true,
  );
}
