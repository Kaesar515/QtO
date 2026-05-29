const aiGemma4GgufModelName = 'gemma-4-E2B-it-Q4_K_M.gguf';
const aiGemma4LiteRtModelName = 'gemma-4-E2B-it.litertlm';
const aiGemma31bLiteRtModelName = 'gemma3-1b-it-int4.litertlm';

const aiActiveModelName = aiGemma4LiteRtModelName;
const aiComparisonModelName = aiActiveModelName;
const aiGemmaTestModelName = aiActiveModelName;

const aiGemma4GgufModelLabel = 'Gemma 4 E2B GGUF';
const aiGemma4LiteRtModelLabel = 'QtO Pro AI';
const aiGemma31bLiteRtModelLabel = 'QtO Base AI';

const aiActiveModelLabel = aiGemma4LiteRtModelLabel;
const aiComparisonModelLabel = aiActiveModelLabel;
const aiGemmaTestModelLabel = aiActiveModelLabel;

const Map<String, int> aiModelExpectedSizes = {
  aiGemma4GgufModelName: 3427873312,
  aiGemma4LiteRtModelName: 2588147712,
  aiGemma31bLiteRtModelName: 584417280,
};

const Map<String, Set<int>> aiAcceptedLegacyModelSizes = {
  aiGemma4LiteRtModelName: {
    // Earlier official community export that shipped before the May 2026
    // Hugging Face artifact refresh. Keep it valid so existing installs do
    // not force a 2.5 GB redownload before text-only AI can run again.
    2583085056,
  },
};

bool isAcceptedAiModelSize({
  required String modelFileName,
  required int actualSize,
}) {
  final expectedSize = aiModelExpectedSizes[modelFileName];
  if (expectedSize == null) {
    return true;
  }
  if (actualSize == expectedSize) {
    return true;
  }
  return aiAcceptedLegacyModelSizes[modelFileName]?.contains(actualSize) ??
      false;
}

bool matchesExpectedOrAcceptedAiModelSize({
  required String modelFileName,
  required int actualSize,
  int? expectedSize,
}) {
  if (expectedSize != null && expectedSize > 0 && actualSize == expectedSize) {
    return true;
  }
  return isAcceptedAiModelSize(
    modelFileName: modelFileName,
    actualSize: actualSize,
  );
}

const List<String> aiKnownModelNames = [
  aiGemma4GgufModelName,
  aiGemma4LiteRtModelName,
  aiGemma31bLiteRtModelName,
];
