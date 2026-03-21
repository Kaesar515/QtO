import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/ai/application/hybrid_safe_policy.dart';
import 'package:mind_flow/ai/domain/entities/ai_command_intent.dart';
import 'package:mind_flow/ai/domain/entities/ai_suggestion_kind.dart';
import 'package:mind_flow/ai/domain/entities/note_intent_class.dart';

void main() {
  group('HybridSafePolicy', () {
    const policy = HybridSafePolicy();

    test('formats idea notes without suggestions', () {
      final analysis = policy.analyze(
        text: 'idea for new app using AI to help students',
        currentTitle: 'New Note',
        commandIntent: AiCommandIntent.none,
      );

      expect(analysis.noteIntentClass, NoteIntentClass.ideaNote);
      expect(analysis.fallbackSuggestions, isEmpty);
      expect(analysis.decisionReason, contains('idea kept as note'));
    });

    test('creates a soft event suggestion for a clear meeting note', () {
      final analysis = policy.analyze(
        text: 'meeting tomorrow at 10',
        currentTitle: 'New Note',
        commandIntent: AiCommandIntent.none,
      );

      expect(analysis.noteIntentClass, NoteIntentClass.actionableMixed);
      expect(analysis.fallbackSuggestions, hasLength(1));
      expect(analysis.fallbackSuggestions.first.kind, AiSuggestionKind.event);
      expect(analysis.fallbackSuggestions.first.strength.value, 'soft');
      expect(analysis.fallbackSuggestions.first.surfaceState.value, 'note_only');
    });

    test('splits two clear call tasks conservatively', () {
      final analysis = policy.analyze(
        text: 'call Murat, call Diana',
        currentTitle: 'New Note',
        commandIntent: AiCommandIntent.none,
      );

      expect(analysis.noteIntentClass, NoteIntentClass.actionableMixed);
      expect(analysis.fallbackSuggestions, hasLength(2));
      expect(
        analysis.fallbackSuggestions.every((item) => item.kind == AiSuggestionKind.task),
        isTrue,
      );
    });

    test('keeps passive notes as refinement only', () {
      final analysis = policy.analyze(
        text: 'life is hard lol',
        currentTitle: 'New Note',
        commandIntent: AiCommandIntent.none,
      );

      expect(analysis.noteIntentClass, NoteIntentClass.passiveNote);
      expect(analysis.fallbackSuggestions, isEmpty);
      expect(analysis.decisionReason, contains('looked like a note'));
    });

    test('treats explicit command notes as explicit command intent', () {
      final analysis = policy.analyze(
        text: 'meeting tomorrow at 10',
        currentTitle: 'New Note',
        commandIntent: AiCommandIntent.addToCalendar,
      );

      expect(analysis.noteIntentClass, NoteIntentClass.explicitCommand);
      expect(analysis.fallbackSuggestions, isEmpty);
    });
  });
}
