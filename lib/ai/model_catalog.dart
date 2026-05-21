const aiGemma4GgufModelName = 'gemma-4-E2B-it-Q4_K_M.gguf';
const aiGemma4LiteRtModelName = 'gemma-4-E2B-it.litertlm';
const aiGemma31bLiteRtModelName = 'gemma3-1b-it-int4.litertlm';
const aiQwen35FallbackModelName = 'Qwen3.5-0.8B-Q4_K_M.gguf';

const aiActiveModelName = aiGemma4LiteRtModelName;
const aiComparisonModelName = aiActiveModelName;
const aiGemmaTestModelName = aiActiveModelName;

const aiGemma4GgufModelLabel = 'Gemma 4 E2B GGUF';
const aiGemma4LiteRtModelLabel = 'Gemma 4 E2B LiteRT-LM';
const aiGemma31bLiteRtModelLabel = 'Gemma 3 1B LiteRT-LM';
const aiQwen35FallbackModelLabel = 'Qwen 3.5 0.8B GGUF';

const aiActiveModelLabel = aiGemma4LiteRtModelLabel;
const aiComparisonModelLabel = aiActiveModelLabel;
const aiGemmaTestModelLabel = aiActiveModelLabel;

const Map<String, int> aiModelExpectedSizes = {
  aiGemma4GgufModelName: 3427873312,
  aiGemma4LiteRtModelName: 2583085056,
  aiGemma31bLiteRtModelName: 584417280,
  aiQwen35FallbackModelName: 532517120,
};

const List<String> aiKnownModelNames = [
  aiGemma4GgufModelName,
  aiGemma4LiteRtModelName,
  aiGemma31bLiteRtModelName,
  aiQwen35FallbackModelName,
];
