import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/ai/application/event_handoff_payload_builder.dart';

void main() {
  group('EventHandoffPayloadBuilder', () {
    test('parses dotted numeric dates with explicit time', () {
      final payload = EventHandoffPayloadBuilder.build(
        title: 'Project review',
        extractedText: 'project review on 19.05 at 10:30',
        now: DateTime(2026, 4, 25, 9),
      );

      expect(payload.startAt, DateTime(2026, 5, 19, 10, 30));
      expect(payload.endAt, DateTime(2026, 5, 19, 11, 30));
      expect(payload.isAllDay, isFalse);
    });

    test('parses comma numeric dates and rolls forward when year is missing',
        () {
      final payload = EventHandoffPayloadBuilder.build(
        title: 'Tax appointment',
        extractedText: 'tax appointment 19,05 at 08:00',
        now: DateTime(2026, 12, 20, 14),
      );

      expect(payload.startAt, DateTime(2027, 5, 19, 8));
      expect(payload.endAt, DateTime(2027, 5, 19, 9));
      expect(payload.isAllDay, isFalse);
    });

    test('parses slash and dash numeric dates with explicit time', () {
      final slashPayload = EventHandoffPayloadBuilder.build(
        title: 'Sprint review',
        extractedText: 'sprint review 30/12/2026 at 16:15',
        now: DateTime(2026, 4, 25, 9),
      );
      final dashPayload = EventHandoffPayloadBuilder.build(
        title: 'Planning',
        extractedText: 'planning 07-01-2027 at 09:45',
        now: DateTime(2026, 4, 25, 9),
      );

      expect(slashPayload.startAt, DateTime(2026, 12, 30, 16, 15));
      expect(slashPayload.endAt, DateTime(2026, 12, 30, 17, 15));
      expect(dashPayload.startAt, DateTime(2027, 1, 7, 9, 45));
      expect(dashPayload.endAt, DateTime(2027, 1, 7, 10, 45));
    });

    test('weekday comma time remains valid', () {
      final payload = EventHandoffPayloadBuilder.build(
        title: 'Doctor visit',
        extractedText: 'friday, 8:00 doctor visit',
        now: DateTime(2026, 4, 25, 9),
      );

      expect(payload.startAt, DateTime(2026, 5, 1, 8));
      expect(payload.endAt, DateTime(2026, 5, 1, 9));
      expect(payload.isAllDay, isFalse);
    });

    test('rejects impossible numeric dates', () {
      final payload = EventHandoffPayloadBuilder.build(
        title: 'Broken date',
        extractedText: 'meeting on 31.02 at 10:00',
        now: DateTime(2026, 4, 25, 9),
      );

      expect(payload.startAt, isNull);
      expect(payload.endAt, isNull);
      expect(payload.isAllDay, isFalse);
    });

    test('uses reviewed note text in the calendar description', () {
      final payload = EventHandoffPayloadBuilder.build(
        title: 'Doctor visit',
        suggestionDetails: 'Bring the lab papers.',
        extractedText: 'doctor visit friday at 8',
        sourceNoteRefinedText:
            'Doctor visit on Friday at 8. Bring the lab papers and insurance card.',
        sourceNoteOriginalText: 'messy raw note text should stay out',
        now: DateTime(2026, 4, 25, 9),
      );

      expect(payload.description, contains('Created from QtO note'));
      expect(payload.description, contains('Reviewed note:'));
      expect(payload.description, contains('insurance card'));
      expect(payload.description, isNot(contains('messy raw note text')));
    });
  });
}
