import 'package:mind_flow/ai/ai_orchestrator.dart';
import 'package:mind_flow/ai/domain/entities/ai_command_intent.dart';
import 'package:mind_flow/ai/domain/entities/ai_suggestion_kind.dart';
import 'package:mind_flow/ai/model_catalog.dart';

class AiEvaluationCase {
  final String name;
  final String input;
  final AiCommandIntent commandIntent;
  final Set<AiSuggestionKind> expectedSuggestionKinds;
  final bool expectSuggestions;

  const AiEvaluationCase({
    required this.name,
    required this.input,
    this.commandIntent = AiCommandIntent.none,
    this.expectedSuggestionKinds = const <AiSuggestionKind>{},
    this.expectSuggestions = false,
  });
}

class AiEvaluationCaseResult {
  final String caseName;
  final Duration latency;
  final bool success;
  final int suggestionCount;
  final Set<AiSuggestionKind> suggestionKinds;
  final bool matchedExpectedKinds;
  final bool unexpectedSuggestions;
  final int hallucinationSignals;

  const AiEvaluationCaseResult({
    required this.caseName,
    required this.latency,
    required this.success,
    required this.suggestionCount,
    required this.suggestionKinds,
    required this.matchedExpectedKinds,
    required this.unexpectedSuggestions,
    required this.hallucinationSignals,
  });
}

class AiEvaluationSummary {
  final String modelName;
  final int modelAssetBytes;
  final List<AiEvaluationCaseResult> caseResults;

  const AiEvaluationSummary({
    required this.modelName,
    required this.modelAssetBytes,
    required this.caseResults,
  });

  double get averageLatencyMs {
    if (caseResults.isEmpty) return 0;
    final total = caseResults.fold<int>(
      0,
      (sum, item) => sum + item.latency.inMilliseconds,
    );
    return total / caseResults.length;
  }

  double get expectedKindMatchRate {
    if (caseResults.isEmpty) return 0;
    final matches =
        caseResults.where((item) => item.matchedExpectedKinds).length;
    return matches / caseResults.length;
  }

  int get hallucinationCaseCount =>
      caseResults.where((item) => item.hallucinationSignals > 0).length;
}

class AiModelEvaluator {
  final AiOrchestrator orchestrator;

  const AiModelEvaluator({
    required this.orchestrator,
  });

  Future<AiEvaluationSummary> evaluate({
    required String modelName,
    required List<AiEvaluationCase> cases,
  }) async {
    final results = <AiEvaluationCaseResult>[];
    for (final item in cases) {
      final stopwatch = Stopwatch()..start();
      final result = await orchestrator.processNote(
        item.input,
        fallbackCommandIntent: item.commandIntent,
        modelFileName: modelName,
      );
      stopwatch.stop();

      final suggestionKinds =
          result.suggestions.map((entry) => entry.kind).toSet();
      final matchedExpectedKinds = item.expectedSuggestionKinds.isEmpty
          ? suggestionKinds.isEmpty || !item.expectSuggestions
          : suggestionKinds.containsAll(item.expectedSuggestionKinds);
      final unexpectedSuggestions =
          !item.expectSuggestions && result.suggestions.isNotEmpty;

      results.add(
        AiEvaluationCaseResult(
          caseName: item.name,
          latency: stopwatch.elapsed,
          success: result.isSuccess,
          suggestionCount: result.suggestions.length,
          suggestionKinds: suggestionKinds,
          matchedExpectedKinds: matchedExpectedKinds,
          unexpectedSuggestions: unexpectedSuggestions,
          hallucinationSignals: _hallucinationSignals(
            input: item.input,
            suggestionTitles:
                result.suggestions.map((entry) => entry.title).toList(),
          ),
        ),
      );
    }

    return AiEvaluationSummary(
      modelName: modelName,
      modelAssetBytes: aiModelExpectedSizes[modelName] ?? 0,
      caseResults: results,
    );
  }

  int _hallucinationSignals({
    required String input,
    required List<String> suggestionTitles,
  }) {
    final sourceWords = _tokenize(input);
    var signals = 0;
    for (final title in suggestionTitles) {
      final titleWords = _tokenize(title);
      final extraWords = titleWords.difference(sourceWords);
      if (extraWords.length >= 2) {
        signals++;
      }
    }
    return signals;
  }

  Set<String> _tokenize(String input) {
    const stopWords = {
      'a',
      'an',
      'and',
      'at',
      'for',
      'in',
      'of',
      'on',
      'the',
      'to',
    };
    return input
        .toLowerCase()
        .split(RegExp(r'[^a-z0-9]+'))
        .where((item) => item.length > 2 && !stopWords.contains(item))
        .toSet();
  }
}
