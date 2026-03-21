const aiActiveModelName = 'Qwen3.5-0.8B-Q4_K_M.gguf';
const aiComparisonModelName = 'Qwen3.5-2B-Q4_K_M.gguf';

const aiActiveModelLabel = 'Qwen 3.5 0.8B';
const aiComparisonModelLabel = 'Qwen 3.5 2B';

const Map<String, int> aiModelExpectedSizes = {
  aiActiveModelName: 532517120,
  aiComparisonModelName: 1280835840,
};

const List<String> aiKnownModelNames = [
  aiActiveModelName,
  aiComparisonModelName,
];