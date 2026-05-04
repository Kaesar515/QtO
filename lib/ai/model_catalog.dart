const aiGemma4GgufModelName = 'gemma-4-E2B-it-Q4_K_M.gguf';
const aiGemma4LiteRtModelName = 'gemma-4-E2B-it.litertlm';

const aiActiveModelName = aiGemma4GgufModelName;
const aiComparisonModelName = aiActiveModelName;
const aiGemmaTestModelName = aiActiveModelName;

const aiGemma4GgufModelLabel = 'Gemma 4 E2B GGUF';
const aiGemma4LiteRtModelLabel = 'Gemma 4 E2B LiteRT-LM';

const aiActiveModelLabel = aiGemma4GgufModelLabel;
const aiComparisonModelLabel = aiActiveModelLabel;
const aiGemmaTestModelLabel = aiActiveModelLabel;

const Map<String, int> aiModelExpectedSizes = {
  aiGemma4GgufModelName: 3427873312,
  aiGemma4LiteRtModelName: 2583085056,
};

const List<String> aiKnownModelNames = [
  aiGemma4GgufModelName,
  aiGemma4LiteRtModelName,
];
