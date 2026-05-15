import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/ai/ai_process_result.dart';
import 'package:mind_flow/ai/application/ai_failure_policy.dart';

void main() {
  group('AiFailurePolicy.shouldRetryOnce', () {
    test('does not retry invalid json parse failures', () {
      final result = AiProcessResult.failure(
        stage: 'parse',
        error: 'AI returned invalid JSON.',
      );

      expect(
        AiFailurePolicy.shouldRetryOnce(result, attempt: 0),
        isFalse,
      );
    });

    test('still retries empty response parse failures once', () {
      final result = AiProcessResult.failure(
        stage: 'parse',
        error: 'AI returned an empty response.',
      );

      expect(
        AiFailurePolicy.shouldRetryOnce(result, attempt: 0),
        isTrue,
      );
    });

    test('does not retry route-tagged timeout failures', () {
      final result = AiProcessResult.failure(
        stage: 'timeout',
        error:
            'AI note processing reached the note time budget. [route=llama_cpu; lane=background; model=gemma-4-e2b-it-q4_k_m]',
      );

      expect(
        AiFailurePolicy.shouldRetryOnce(result, attempt: 0),
        isFalse,
      );
    });

    test('does not retry severe stuck-timeout failures', () {
      final result = AiProcessResult.failure(
        stage: 'timeout',
        error:
            'AI note processing exceeded the note time budget and did not stop cleanly.',
      );

      expect(
        AiFailurePolicy.shouldRetryOnce(result, attempt: 0),
        isFalse,
      );
    });
  });

  group('AiFailurePolicy.friendlyFailureMessage', () {
    test('surfaces degraded note runtime when timeout happens after refinement',
        () {
      final result = AiProcessResult.failure(
        stage: 'timeout',
        error: 'AI action extraction reached the note time budget.',
      ).copyWith(refinedText: 'Buy milk tomorrow');

      expect(
        AiFailurePolicy.friendlyFailureMessage(
          result,
          hasExplicitCommand: false,
        ),
        'AI note runtime is struggling on this device right now, so the action step did not finish. The refined note was kept.',
      );
    });

    test('surfaces degraded note runtime when cancellation stops the note', () {
      final result = AiProcessResult.failure(
        stage: 'cancelled',
        error: 'Inference cancelled.',
      );

      expect(
        AiFailurePolicy.friendlyFailureMessage(
          result,
          hasExplicitCommand: false,
        ),
        'AI note runtime is struggling on this device right now and could not finish this note. Try again.',
      );
    });

    test('surfaces runtime rest clearly after a severe timeout lane trips rest',
        () {
      final result = AiProcessResult.failure(
        stage: 'runtime_resting',
        error:
            'QtO is resting the AI runtime after a note timeout did not stop cleanly.',
      );

      expect(
        AiFailurePolicy.friendlyFailureMessage(
          result,
          hasExplicitCommand: false,
        ),
        'AI runtime is resetting after the last note problem. Try again in a moment.',
      );
    });
  });
}
