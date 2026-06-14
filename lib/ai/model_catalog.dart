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

const Map<String, Set<String>> aiAcceptedLegacyModelSha256 = {
  aiGemma4LiteRtModelName: {
    'ab7838cdfc8f77e54d8ca45eadceb20452d9f01e4bfade03e5dce27911b27e42',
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

String? normalizeAiModelSha256(String? checksum) {
  final normalized = checksum?.trim().toLowerCase();
  if (normalized == null || normalized.isEmpty) {
    return null;
  }
  if (normalized.startsWith('sha256:')) {
    return normalized.substring('sha256:'.length);
  }
  return normalized;
}

bool matchesExpectedOrAcceptedAiModelChecksum({
  required String modelFileName,
  required int actualSize,
  required String actualChecksum,
  int? expectedSize,
  String? expectedChecksum,
}) {
  final normalizedActual = normalizeAiModelSha256(actualChecksum);
  if (normalizedActual == null) {
    return false;
  }

  final normalizedExpected = normalizeAiModelSha256(expectedChecksum);
  if (normalizedExpected != null &&
      expectedSize != null &&
      expectedSize > 0 &&
      actualSize == expectedSize &&
      normalizedActual == normalizedExpected) {
    return true;
  }

  final acceptedLegacySizes = aiAcceptedLegacyModelSizes[modelFileName];
  final acceptedLegacyChecksums = aiAcceptedLegacyModelSha256[modelFileName];
  if (acceptedLegacySizes == null || acceptedLegacyChecksums == null) {
    return false;
  }

  return acceptedLegacySizes.contains(actualSize) &&
      acceptedLegacyChecksums.contains(normalizedActual);
}

const List<String> aiKnownModelNames = [
  aiGemma4GgufModelName,
  aiGemma4LiteRtModelName,
  aiGemma31bLiteRtModelName,
];
