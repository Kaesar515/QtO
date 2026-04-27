import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/ai/application/hybrid_safe_policy.dart';
import 'package:mind_flow/ai/domain/entities/ai_command_intent.dart';
import 'package:mind_flow/ai/domain/entities/ai_suggestion_kind.dart';
import 'package:mind_flow/ai/domain/entities/task_placement.dart';
import 'package:mind_flow/ai/domain/entities/note_intent_class.dart';
import 'package:mind_flow/domain/task_priority.dart';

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
      expect(
          analysis.fallbackSuggestions.first.surfaceState.value, 'note_only');
      expect(analysis.ruleFastPathEligible, isTrue);
    });

    test('creates a soft event suggestion for a clear German meeting note', () {
      final analysis = policy.analyze(
        text: 'besprechung morgen um 10',
        currentTitle: 'Neue Notiz',
        commandIntent: AiCommandIntent.none,
      );

      expect(analysis.noteIntentClass, NoteIntentClass.actionableMixed);
      expect(analysis.fallbackSuggestions, hasLength(1));
      expect(analysis.fallbackSuggestions.first.kind, AiSuggestionKind.event);
    });

    test('keeps idea-plus-action notes actionable when event wording is typoed',
        () {
      final analysis = policy.analyze(
        text: 'idea maybe later but meting tomorow 10 with sara',
        currentTitle: 'New Note',
        commandIntent: AiCommandIntent.none,
      );

      expect(analysis.noteIntentClass, NoteIntentClass.actionableMixed);
      expect(analysis.actionEvidence.strength,
          HybridActionEvidenceStrength.clear);
      expect(analysis.actionEvidence.kinds, contains(AiSuggestionKind.event));
      expect(analysis.actionEvidence.candidateClauseCount, greaterThanOrEqualTo(1));
      expect(analysis.fallbackSuggestions.first.kind, AiSuggestionKind.event);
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
        analysis.fallbackSuggestions
            .every((item) => item.kind == AiSuggestionKind.task),
        isTrue,
      );
    });

    test('treats a short comma-separated shopping list as multiple tasks', () {
      final analysis = policy.analyze(
        text: 'milk, eggs, bread',
        currentTitle: 'New Note',
        commandIntent: AiCommandIntent.none,
      );

      expect(analysis.noteIntentClass, NoteIntentClass.actionableMixed);
      expect(analysis.fallbackSuggestions, hasLength(3));
      expect(
        analysis.fallbackSuggestions
            .every((item) => item.kind == AiSuggestionKind.task),
        isTrue,
      );
      expect(
        analysis.fallbackSuggestions
            .every((item) => item.category?.value == 'shopping'),
        isTrue,
      );
    });

    test('ranks mixed actionable notes as event then task then routine', () {
      final analysis = policy.analyze(
        text:
            'meeting tomorrow at 10, call Diana about the slides, stretch every monday wednesday friday',
        currentTitle: 'New Note',
        commandIntent: AiCommandIntent.none,
      );

      expect(analysis.noteIntentClass, NoteIntentClass.actionableMixed);
      expect(analysis.fallbackSuggestions, hasLength(3));
      expect(analysis.fallbackSuggestions[0].kind, AiSuggestionKind.event);
      expect(analysis.fallbackSuggestions[1].kind, AiSuggestionKind.task);
      expect(analysis.fallbackSuggestions[2].kind, AiSuggestionKind.routine);
    });

    test('detects embedded meeting follow-up task wording', () {
      final analysis = policy.analyze(
        text:
            'after the meeting send the summary to Mira and review the budget notes',
        currentTitle: 'New Note',
        commandIntent: AiCommandIntent.none,
      );

      expect(analysis.noteIntentClass, NoteIntentClass.actionableMixed);
      expect(
        analysis.fallbackSuggestions.any(
          (item) => item.kind == AiSuggestionKind.task,
        ),
        isTrue,
      );
    });

    test('treats make presentation as task evidence', () {
      final analysis = policy.analyze(
        text: 'make presentation for friday client review',
        currentTitle: 'New Note',
        commandIntent: AiCommandIntent.none,
      );

      expect(analysis.noteIntentClass, NoteIntentClass.actionableMixed);
      expect(analysis.actionEvidence.strength,
          HybridActionEvidenceStrength.clear);
      expect(analysis.actionEvidence.kinds, contains(AiSuggestionKind.task));
    });

    test('treats prepare presentation as task evidence', () {
      final analysis = policy.analyze(
        text: 'prepare presentation for friday client review',
        currentTitle: 'New Note',
        commandIntent: AiCommandIntent.none,
      );

      expect(analysis.noteIntentClass, NoteIntentClass.actionableMixed);
      expect(analysis.actionEvidence.strength,
          HybridActionEvidenceStrength.clear);
      expect(analysis.actionEvidence.kinds, contains(AiSuggestionKind.task));
    });

    test('treats common meeting typo with schedule as event evidence', () {
      final analysis = policy.analyze(
        text: 'metting tomorrow at 10 with sara',
        currentTitle: 'New Note',
        commandIntent: AiCommandIntent.none,
      );

      expect(analysis.noteIntentClass, NoteIntentClass.actionableMixed);
      expect(analysis.actionEvidence.strength,
          HybridActionEvidenceStrength.clear);
      expect(analysis.actionEvidence.kinds, contains(AiSuggestionKind.event));
    });

    test('keeps passive meeting reflection from standalone event recovery', () {
      final analysis = policy.analyze(
        text: 'meeting thoughts were strange today',
        currentTitle: 'New Note',
        commandIntent: AiCommandIntent.none,
      );

      expect(analysis.noteIntentClass, NoteIntentClass.passiveNote);
      expect(analysis.fallbackSuggestions, isEmpty);
      expect(analysis.allowedKinds, isEmpty);
      expect(analysis.actionEvidence.blockedByPassiveReflection, isTrue);
      expect(
        analysis.actionEvidence.strength,
        HybridActionEvidenceStrength.none,
      );
    });

    test('unscheduled meeting reflection stays passive', () {
      final analysis = policy.analyze(
        text: 'meeting with Diana felt strange and I am just thinking out loud',
        currentTitle: 'New Note',
        commandIntent: AiCommandIntent.none,
      );

      expect(analysis.noteIntentClass, NoteIntentClass.passiveNote);
      expect(analysis.fallbackSuggestions, isEmpty);
      expect(analysis.allowedKinds, isEmpty);
      expect(analysis.actionEvidence.blockedByPassiveReflection, isTrue);
    });

    test('infers task priority and bucket for urgent today work', () {
      final analysis = policy.analyze(
        text: 'urgent finish visa form today',
        currentTitle: 'New Note',
        commandIntent: AiCommandIntent.none,
      );

      expect(analysis.fallbackSuggestions, hasLength(1));
      expect(
          analysis.fallbackSuggestions.first.taskPriority, TaskPriority.mustDo);
      expect(
          analysis.fallbackSuggestions.first.taskBucket, TaskPlacement.today);
    });

    test('captures selected-day routine schedule from weekdays text', () {
      final analysis = policy.analyze(
        text: 'stretch every monday wednesday friday',
        currentTitle: 'New Note',
        commandIntent: AiCommandIntent.none,
      );

      expect(analysis.fallbackSuggestions, hasLength(1));
      expect(analysis.fallbackSuggestions.first.kind, AiSuggestionKind.routine);
      expect(analysis.fallbackSuggestions.first.repeatPattern, 'selected_days');
      expect(analysis.fallbackSuggestions.first.repeatDays, [1, 3, 5]);
    });

    test('captures Russian selected-day routine schedule', () {
      final analysis = policy.analyze(
        text: 'растяжка каждый понедельник среду пятницу',
        currentTitle: 'Новая заметка',
        commandIntent: AiCommandIntent.none,
      );

      expect(analysis.fallbackSuggestions, hasLength(1));
      expect(analysis.fallbackSuggestions.first.kind, AiSuggestionKind.routine);
      expect(analysis.fallbackSuggestions.first.repeatPattern, 'selected_days');
      expect(analysis.fallbackSuggestions.first.repeatDays, [1, 3, 5]);
    });

    test('creates Arabic task suggestion from obvious task lead', () {
      final analysis = policy.analyze(
        text: 'اتصل بديانا غدا',
        currentTitle: 'ملاحظة جديدة',
        commandIntent: AiCommandIntent.none,
      );

      expect(analysis.noteIntentClass, NoteIntentClass.actionableMixed);
      expect(analysis.fallbackSuggestions, hasLength(1));
      expect(analysis.fallbackSuggestions.first.kind, AiSuggestionKind.task);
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
      expect(analysis.ruleFastPathEligible, isFalse);
    });

    test('does not turn reflective buy phrasing into shopping actions', () {
      final analysis = policy.analyze(
        text: 'buy life is nice\nbuy but a you should work harder',
        currentTitle: 'New Note',
        commandIntent: AiCommandIntent.none,
      );

      expect(analysis.noteIntentClass, NoteIntentClass.passiveNote);
      expect(analysis.fallbackSuggestions, isEmpty);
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
