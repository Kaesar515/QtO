import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/ai/ai_note_status.dart';
import 'package:mind_flow/ai/application/ai_note_processor.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/notes_repository.dart';
import 'package:mind_flow/theme/app_theme.dart';
import 'package:mind_flow/ui/widgets/label_management_dialog.dart';
import 'package:mind_flow/ui/widgets/note_editor_dialog.dart';

import '../helpers/widget_test_harness.dart';

class _DialogHost extends StatefulWidget {
  const _DialogHost({required this.builder});

  final WidgetBuilder builder;

  @override
  State<_DialogHost> createState() => _DialogHostState();
}

class _DialogHostState extends State<_DialogHost> {
  var _shown = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_shown) return;
    _shown = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: widget.builder,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return const Scaffold(body: SizedBox.shrink());
  }
}

class _InMemoryNotesRepository extends NotesRepository {
  _InMemoryNotesRepository()
      : super(AppDatabase.forTesting(NativeDatabase.memory()));

  final Map<int, Note> _notes = <int, Note>{};
  int _nextId = 1;

  List<Note> get notes {
    return _notes.values.toList(growable: false)
      ..sort((a, b) => a.id.compareTo(b.id));
  }

  @override
  Future<int> addNote(
    String title,
    String originalText, {
    String? refinedText,
    String? tags,
    String aiStatus = AiNoteStatus.queued,
    String? aiError,
    int aiRevision = 0,
    String? aiPrimaryKind,
    String? aiPrimaryCategory,
    double? aiConfidence,
    String? aiIntentClass,
    String? aiDecisionReason,
    DateTime? lastAiProcessedAt,
    int? manualOrder,
    bool isPinned = false,
    bool isArchived = false,
    DateTime? trashedAt,
    DateTime? createdAt,
    DateTime? updatedAt,
    int? colorIndex,
    bool isChecklist = false,
    bool storeAsFinalContent = false,
    Iterable<String> attachmentSourcePaths = const <String>[],
  }) async {
    final id = _nextId++;
    final now = DateTime(2026, 4, 15, 12).add(Duration(minutes: id));
    final created = createdAt ?? now;
    _notes[id] = Note(
      id: id,
      title: title,
      originalText: originalText,
      refinedText: storeAsFinalContent
          ? (refinedText?.trim().isNotEmpty == true
              ? refinedText
              : originalText)
          : refinedText,
      aiStatus: storeAsFinalContent ? AiNoteStatus.succeeded : aiStatus,
      aiError: aiError,
      aiRevision: aiRevision,
      aiPrimaryKind: aiPrimaryKind,
      aiPrimaryCategory: aiPrimaryCategory,
      aiConfidence: aiConfidence,
      aiIntentClass: aiIntentClass,
      aiDecisionReason: aiDecisionReason,
      lastAiProcessedAt: lastAiProcessedAt,
      createdAt: created,
      updatedAt: updatedAt ?? created,
      tags: tags,
      manualOrder: manualOrder ?? id,
      isPinned: isPinned,
      isArchived: isArchived,
      trashedAt: trashedAt,
      colorIndex: colorIndex,
      isChecklist: isChecklist,
    );
    return id;
  }

  @override
  Future<Note?> getNoteById(int id) async => _notes[id];

  @override
  Future<bool> updateNote(Note note) async {
    if (!_notes.containsKey(note.id)) {
      return false;
    }
    _notes[note.id] = note.copyWith(updatedAt: DateTime(2026, 4, 15, 13));
    return true;
  }

  @override
  Future<void> ensureLabelsExist(Iterable<String> labels) async {}

  @override
  Future<void> syncAttachments({
    required int noteId,
    required Iterable<int> keptAttachmentIds,
    Iterable<String> newAttachmentSourcePaths = const <String>[],
  }) async {}

  Future<void> close() => db.close();
}

Note _testNote({
  required int id,
  required String title,
  required String originalText,
  String? refinedText,
  String aiStatus = AiNoteStatus.succeeded,
}) {
  final now = DateTime(2026, 4, 15, 12);
  return Note(
    id: id,
    title: title,
    originalText: originalText,
    refinedText: refinedText,
    aiStatus: aiStatus,
    aiRevision: 1,
    createdAt: now,
    updatedAt: now,
    manualOrder: id,
    isPinned: false,
    isArchived: false,
    isChecklist: false,
  );
}

void main() {
  group('NoteEditorDialog refined notes', () {
    _InMemoryNotesRepository? repository;
    ProviderContainer? container;
    var cleanupRegistered = false;
    var cleanedUp = false;
    late List<int> queuedNoteIds;

    setUp(() {
      queuedNoteIds = <int>[];
      cleanupRegistered = false;
      cleanedUp = false;
      repository = null;
      container = null;
    });

    void createHarness({required bool withDatabase}) {
      repository = withDatabase ? _InMemoryNotesRepository() : null;
      container = ProviderContainer(
        overrides: [
          if (repository != null)
            notesRepositoryProvider.overrideWithValue(repository!),
          queueNoteAiProvider.overrideWithValue((noteId) async {
            queuedNoteIds.add(noteId);
          }),
          labelColorDefaultsProvider.overrideWith(
            (ref) => Stream.value(const <String, int>{}),
          ),
          allLabelsProvider.overrideWith(
            (ref) => Stream.value(const <String>[]),
          ),
        ],
      );
    }

    Future<void> cleanupEditor(WidgetTester tester) async {
      if (cleanedUp) return;
      cleanedUp = true;
      await cleanupWidgetTest(
        tester,
        dispose: () async {
          container?.dispose();
          await repository?.close();
        },
      );
    }

    void registerCleanup(WidgetTester tester) {
      if (cleanupRegistered) return;
      cleanupRegistered = true;
      addTearDown(() => cleanupEditor(tester));
    }

    Future<void> pumpEditor(
      WidgetTester tester,
      Note note, {
      NoteEditorContentVersion initialContentVersion =
          NoteEditorContentVersion.refined,
    }) async {
      registerCleanup(tester);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container!,
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: _DialogHost(
              builder: (_) => NoteEditorDialog(
                note: note,
                initialContentVersion: initialContentVersion,
              ),
            ),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
    }

    Future<void> pressSave(WidgetTester tester) async {
      final button = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Save'),
      );
      button.onPressed?.call();
      await pumpTestFrames(tester);
    }

    Future<void> pumpNewEditor(WidgetTester tester) async {
      registerCleanup(tester);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container!,
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: _DialogHost(
              builder: (_) => const NoteEditorDialog(),
            ),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
    }

    testWidgets('opens refined notes as a plain editable editor',
        (tester) async {
      createHarness(withDatabase: false);
      final note = _testNote(
        id: 1,
        title: 'Trip plan',
        originalText: 'train 7 monday\npack passport',
        refinedText: 'Take the Monday 7:00 train.\nPack your passport.',
      );

      await pumpEditor(tester, note);

      final contentField = tester.widget<EditableText>(
        find.byType(EditableText).last,
      );
      expect(
        contentField.controller.text,
        'Take the Monday 7:00 train.\nPack your passport.',
      );
      expect(find.text('Refined note'), findsNothing);
      expect(find.text('Original note'), findsNothing);
      expect(find.text('AI changes made'), findsNothing);
      expect(find.text('Use original instead'), findsNothing);

      await cleanupEditor(tester);
    });

    testWidgets('saving refined edits preserves the original note',
        (tester) async {
      createHarness(withDatabase: true);
      final noteId = await repository!.addNote(
        'Meeting',
        'meet sam maybe tuesday noon',
        refinedText: 'Meet Sam on Tuesday at noon.',
        aiStatus: AiNoteStatus.succeeded,
      );
      final note = (await repository!.getNoteById(noteId))!;

      await pumpEditor(tester, note);

      await tester.enterText(
        find.byType(TextField).last,
        'Meet Sam on Tuesday at 12:00 and bring the contract.',
      );
      await pressSave(tester);

      final updated = (await repository!.getNoteById(noteId))!;
      expect(updated.originalText, 'meet sam maybe tuesday noon');
      expect(
        updated.refinedText,
        'Meet Sam on Tuesday at 12:00 and bring the contract.',
      );
      expect(queuedNoteIds, isEmpty);

      await cleanupEditor(tester);
    });

    testWidgets('opens original version when requested from the note card',
        (tester) async {
      createHarness(withDatabase: false);
      final note = _testNote(
        id: 2,
        title: 'Meeting',
        originalText: 'meet sam maybe tuesday noon',
        refinedText: 'Meet Sam on Tuesday at noon.',
      );

      await pumpEditor(
        tester,
        note,
        initialContentVersion: NoteEditorContentVersion.original,
      );

      final contentField = tester.widget<EditableText>(
        find.byType(EditableText).last,
      );
      expect(contentField.controller.text, 'meet sam maybe tuesday noon');

      await cleanupEditor(tester);
    });

    testWidgets('saving original edits preserves refined text', (tester) async {
      createHarness(withDatabase: true);
      final noteId = await repository!.addNote(
        'Meeting',
        'meet sam maybe tuesday noon',
        refinedText: 'Meet Sam on Tuesday at noon.',
        aiStatus: AiNoteStatus.succeeded,
      );
      final note = (await repository!.getNoteById(noteId))!;

      await pumpEditor(
        tester,
        note,
        initialContentVersion: NoteEditorContentVersion.original,
      );

      await tester.enterText(
        find.byType(TextField).last,
        'meet sam tuesday noon, bring the contract',
      );
      await pressSave(tester);

      final updated = (await repository!.getNoteById(noteId))!;
      expect(updated.originalText, 'meet sam tuesday noon, bring the contract');
      expect(updated.refinedText, 'Meet Sam on Tuesday at noon.');
      expect(queuedNoteIds, isEmpty);

      await cleanupEditor(tester);
    });

    testWidgets('closing a new note with back auto-saves the draft',
        (tester) async {
      createHarness(withDatabase: true);
      await pumpNewEditor(tester);

      await tester.enterText(find.byType(TextField).first, 'Passport');
      await tester.enterText(find.byType(TextField).last, 'Renew before June');
      await tester.tap(find.byIcon(Icons.arrow_back_rounded));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      final notes = repository!.notes;
      expect(notes, hasLength(1));
      expect(notes.single.title, 'Passport');
      expect(notes.single.originalText, 'Renew before June');
      expect(queuedNoteIds, contains(notes.single.id));

      await cleanupEditor(tester);
    });

    testWidgets('tapping outside the dialog auto-saves a draft',
        (tester) async {
      createHarness(withDatabase: true);
      await pumpNewEditor(tester);

      await tester.enterText(find.byType(TextField).last, 'call dentist');
      await tester.tapAt(const Offset(8, 8));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      final notes = repository!.notes;
      expect(notes, hasLength(1));
      expect(notes.single.originalText, 'call dentist');
      expect(queuedNoteIds, contains(notes.single.id));

      await cleanupEditor(tester);
    });

    testWidgets('closing an edited note without save persists changes',
        (tester) async {
      createHarness(withDatabase: true);
      final noteId = await repository!.addNote(
        'Checklist',
        'buy milk',
        aiStatus: AiNoteStatus.succeeded,
      );
      final note = (await repository!.getNoteById(noteId))!;

      await pumpEditor(tester, note);

      await tester.enterText(find.byType(TextField).last, 'buy milk and eggs');
      await tester.tap(find.byIcon(Icons.arrow_back_rounded));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      final updated = (await repository!.getNoteById(noteId))!;
      expect(updated.originalText, 'buy milk and eggs');
      expect(queuedNoteIds, contains(noteId));

      await cleanupEditor(tester);
    });
  });
}
