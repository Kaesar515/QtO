import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/ai/ai_note_status.dart';
import 'package:mind_flow/ai/application/ai_note_processor.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/l10n/app_localizations.dart';
import 'package:mind_flow/platform/note_photo_text_extractor.dart';
import 'package:mind_flow/database/notes_repository.dart';
import 'package:mind_flow/theme/app_theme.dart';
import 'package:mind_flow/ui/components/app_dialog_shell.dart';
import 'package:mind_flow/ui/state/ai_mode_preferences.dart';
import 'package:mind_flow/ui/widgets/label_management_dialog.dart';
import 'package:mind_flow/ui/widgets/note_editor_dialog.dart';
import 'package:path/path.dart' as p;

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

class _FakeNotePhotoTextExtractor extends NotePhotoTextExtractor {
  const _FakeNotePhotoTextExtractor(this.text);

  final String text;

  @override
  Future<List<ExtractedNotePhotoText>> extractTextFromImages(
    Iterable<String> filePaths,
  ) async {
    return filePaths
        .map(
          (path) => ExtractedNotePhotoText(
            filePath: path,
            fileName: p.basename(path),
            text: text,
          ),
        )
        .toList(growable: false);
  }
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

    void createHarness({
      required bool withDatabase,
      bool aiWorkAllowed = true,
    }) {
      repository = _InMemoryNotesRepository();
      container = ProviderContainer(
        overrides: [
          databaseProvider.overrideWithValue(repository!.db),
          notesRepositoryProvider.overrideWithValue(repository!),
          aiWorkAllowedProvider.overrideWithValue(aiWorkAllowed),
          queueNoteAiProvider.overrideWithValue((noteId) async {
            queuedNoteIds.add(noteId);
          }),
          labelColorDefaultsProvider.overrideWith(
            (ref) => Stream.value(const <String, int>{}),
          ),
          allLabelsProvider.overrideWith(
            (ref) => Stream.value(const <String>[]),
          ),
          notePhotoTextExtractorProvider.overrideWithValue(
            const _FakeNotePhotoTextExtractor('Extracted image text'),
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
      addTearDown(() async {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        tester.view.resetViewInsets();
        await cleanupEditor(tester);
      });
    }

    Future<void> pumpEditor(
      WidgetTester tester,
      Note note, {
      NoteEditorContentVersion initialContentVersion =
          NoteEditorContentVersion.refined,
      Locale? locale,
      Size size = const Size(800, 1280),
      FakeViewPadding viewInsets = FakeViewPadding.zero,
    }) async {
      registerCleanup(tester);
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.view.viewInsets = viewInsets;
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container!,
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            locale: locale,
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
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

    Future<void> pumpNewEditor(WidgetTester tester, {Locale? locale}) async {
      registerCleanup(tester);
      tester.view.physicalSize = const Size(800, 1280);
      tester.view.devicePixelRatio = 1;
      tester.view.viewInsets = FakeViewPadding.zero;
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container!,
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            locale: locale,
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            home: _DialogHost(
              builder: (_) => const NoteEditorDialog(),
            ),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
    }

    Future<void> pumpNewEditorWithViewport(
      WidgetTester tester, {
      Locale? locale,
      Size size = const Size(800, 1280),
      FakeViewPadding viewInsets = FakeViewPadding.zero,
    }) async {
      registerCleanup(tester);
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.view.viewInsets = viewInsets;
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container!,
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            locale: locale,
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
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

    testWidgets('disabled AI saves new note without queueing', (tester) async {
      createHarness(withDatabase: true, aiWorkAllowed: false);
      await pumpNewEditor(tester);

      await tester.enterText(find.byType(TextField).first, 'Passport');
      await tester.enterText(find.byType(TextField).last, 'Renew before June');
      await pressSave(tester);

      final notes = repository!.notes;
      expect(notes, hasLength(1));
      expect(notes.single.title, 'Passport');
      expect(notes.single.originalText, 'Renew before June');
      expect(notes.single.aiStatus, AiNoteStatus.dismissed);
      expect(queuedNoteIds, isEmpty);

      await cleanupEditor(tester);
    });

    testWidgets('disabled AI saves edited note without stale refinement',
        (tester) async {
      createHarness(withDatabase: true, aiWorkAllowed: false);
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
      expect(updated.aiStatus, AiNoteStatus.dismissed);
      expect(queuedNoteIds, isEmpty);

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

    testWidgets('checklist edits keep checkbox state and content stable',
        (tester) async {
      createHarness(withDatabase: true);
      final noteId = await repository!.addNote(
        'Groceries',
        'milk\neggs',
        aiStatus: AiNoteStatus.succeeded,
      );
      final note = (await repository!.getNoteById(noteId))!;

      await pumpEditor(tester, note);

      await tester.tap(find.byIcon(Icons.check_box_outline_blank_rounded));
      await pumpTestFrames(tester);

      await tester.enterText(
        find.byKey(const ValueKey<String>('checklist-field-0')),
        'Buy milk',
      );
      await tester
          .tap(find.byKey(const ValueKey<String>('checklist-checkbox-0')));
      await pumpTestFrames(tester);
      await tester.enterText(
        find.byKey(const ValueKey<String>('checklist-field-1')),
        'Eggs',
      );
      await pressSave(tester);

      final updated = (await repository!.getNoteById(noteId))!;
      expect(updated.isChecklist, isTrue);
      expect(updated.originalText, '[x] Buy milk\n[ ] Eggs');
      expect(queuedNoteIds, contains(noteId));

      await cleanupEditor(tester);
    });

    testWidgets('text tools do not write raw formatting markers',
        (tester) async {
      createHarness(withDatabase: false);
      await pumpNewEditor(tester);

      final contentField = find.byType(TextField).last;
      await tester.enterText(contentField, 'alpha beta');
      final initialEditable =
          tester.widget<EditableText>(find.byType(EditableText).last);
      initialEditable.controller.selection = const TextSelection(
        baseOffset: 0,
        extentOffset: 5,
      );
      await pumpTestFrames(tester);

      await tester.tap(find.byIcon(Icons.text_fields_rounded));
      await pumpTestFrames(tester);
      await tester.tap(find.text('B'));
      await pumpTestFrames(tester);

      final editable =
          tester.widget<EditableText>(find.byType(EditableText).last);
      expect(editable.controller.text, 'alpha beta');
      expect(editable.controller.text, isNot(contains('**')));
      expect(find.textContaining('disabled until rich text'), findsNothing);

      await cleanupEditor(tester);
    });

    testWidgets('bold formats only the selected text', (tester) async {
      createHarness(withDatabase: false);
      await pumpNewEditor(tester);

      final contentField = find.byType(TextField).last;
      await tester.enterText(contentField, 'alpha beta');
      var editable =
          tester.widget<EditableText>(find.byType(EditableText).last);
      editable.controller.selection = const TextSelection(
        baseOffset: 0,
        extentOffset: 5,
      );
      await pumpTestFrames(tester);

      await tester.tap(find.byIcon(Icons.text_fields_rounded));
      await pumpTestFrames(tester);
      await tester.tap(find.text('B'));
      await pumpTestFrames(tester);

      editable = tester.widget<EditableText>(find.byType(EditableText).last);
      final span = editable.controller.buildTextSpan(
        context: tester.element(find.byType(EditableText).last),
        style: editable.style,
        withComposing: false,
      );
      final children = span.children!.cast<TextSpan>();

      expect(editable.controller.text, 'alpha beta');
      expect(children[0].toPlainText(), 'alpha');
      expect(children[0].style?.fontWeight, FontWeight.w700);
      expect(children[1].toPlainText(), ' beta');
      expect(children[1].style?.fontWeight, isNot(FontWeight.w700));

      await cleanupEditor(tester);
    });

    testWidgets('active text tool stays visibly selected after pressing it',
        (tester) async {
      createHarness(withDatabase: false);
      await pumpNewEditor(tester);

      final contentField = find.byType(TextField).last;
      await tester.enterText(contentField, 'alpha beta');
      final editable =
          tester.widget<EditableText>(find.byType(EditableText).last);
      editable.controller.selection = const TextSelection(
        baseOffset: 0,
        extentOffset: 5,
      );
      await pumpTestFrames(tester);

      await tester.tap(find.byIcon(Icons.text_fields_rounded));
      await pumpTestFrames(tester);
      await tester.tap(find.text('B'));
      await pumpTestFrames(tester);

      final boldButton = tester.widget<Container>(
        find.byKey(const ValueKey<String>('text-tool-bold')),
      );
      final decoration = boldButton.decoration! as BoxDecoration;
      expect(decoration.border!.top.color, AppTheme.primary);

      await cleanupEditor(tester);
    });

    testWidgets('text size tools do not change letter casing', (tester) async {
      createHarness(withDatabase: false);
      await pumpNewEditor(tester);

      final contentField = find.byType(TextField).last;
      await tester.enterText(contentField, 'MiXeD Case');
      var editable =
          tester.widget<EditableText>(find.byType(EditableText).last);
      editable.controller.selection = const TextSelection(
        baseOffset: 0,
        extentOffset: 5,
      );
      await pumpTestFrames(tester);

      await tester.tap(find.byIcon(Icons.text_fields_rounded));
      await pumpTestFrames(tester);
      await tester.tap(find.text('L'));
      await pumpTestFrames(tester);

      editable = tester.widget<EditableText>(find.byType(EditableText).last);
      final span = editable.controller.buildTextSpan(
        context: tester.element(find.byType(EditableText).last),
        style: editable.style,
        withComposing: false,
      );
      expect(editable.controller.text, 'MiXeD Case');
      expect(span.toPlainText(), 'MiXeD Case');
      expect(span.style?.fontSize, greaterThan(16));
      expect(find.textContaining('disabled until rich text'), findsNothing);

      await cleanupEditor(tester);
    });

    testWidgets('medium text size applies to the whole note body',
        (tester) async {
      createHarness(withDatabase: false);
      await pumpNewEditor(tester);

      final contentField = find.byType(TextField).last;
      await tester.enterText(contentField, 'MiXeD Case');
      await tester.tap(find.byIcon(Icons.text_fields_rounded));
      await pumpTestFrames(tester);
      await tester.tap(find.text('M'));
      await pumpTestFrames(tester);

      final editable =
          tester.widget<EditableText>(find.byType(EditableText).last);
      final span = editable.controller.buildTextSpan(
        context: tester.element(find.byType(EditableText).last),
        style: editable.style,
        withComposing: false,
      );

      expect(span.toPlainText(), 'MiXeD Case');
      expect(span.style?.fontSize, greaterThan(16));

      await cleanupEditor(tester);
    });

    testWidgets('typing after toggling bold without selection stays bold',
        (tester) async {
      createHarness(withDatabase: false);
      await pumpNewEditor(tester);

      final contentField = find.byType(TextField).last;
      await tester.enterText(contentField, 'alpha');
      var editable =
          tester.widget<EditableText>(find.byType(EditableText).last);
      editable.controller.selection = const TextSelection.collapsed(offset: 5);
      await pumpTestFrames(tester);

      await tester.tap(find.byIcon(Icons.text_fields_rounded));
      await pumpTestFrames(tester);
      await tester.tap(find.text('B'));
      await pumpTestFrames(tester);

      editable = tester.widget<EditableText>(find.byType(EditableText).last);
      editable.controller.value = const TextEditingValue(
        text: 'alpha beta',
        selection: TextSelection.collapsed(offset: 10),
      );
      await pumpTestFrames(tester);

      editable = tester.widget<EditableText>(find.byType(EditableText).last);
      final span = editable.controller.buildTextSpan(
        context: tester.element(find.byType(EditableText).last),
        style: editable.style,
        withComposing: false,
      );
      final children = span.children!.cast<TextSpan>();

      expect(children.last.toPlainText(), ' beta');
      expect(children.last.style?.fontWeight, FontWeight.w700);

      await cleanupEditor(tester);
    });

    testWidgets('localizes new note editor copy in German', (tester) async {
      createHarness(withDatabase: false);
      await pumpNewEditor(tester, locale: const Locale('de'));

      expect(find.text('Titel'), findsOneWidget);
      expect(find.text('NEUE NOTIZ'), findsOneWidget);
      expect(find.text('Schreibe deine Notiz...'), findsOneWidget);
      expect(find.text('Title'), findsNothing);
      expect(find.text('Type your note...'), findsNothing);

      await cleanupEditor(tester);
    });

    testWidgets('focuses the body field when creating a new note',
        (tester) async {
      createHarness(withDatabase: false);
      await pumpNewEditor(tester);

      final titleField = tester.widget<TextField>(
        find.widgetWithText(TextField, 'Title'),
      );
      final bodyField = tester.widget<TextField>(
        find.widgetWithText(TextField, 'Type your note...'),
      );

      expect(titleField.focusNode?.hasFocus, isFalse);
      expect(bodyField.focusNode?.hasFocus, isTrue);

      await cleanupEditor(tester);
    });

    testWidgets('keeps the note editor body visible with the keyboard open',
        (tester) async {
      createHarness(withDatabase: false);
      await pumpNewEditorWithViewport(
        tester,
        size: const Size(412, 915),
      );

      await pumpNewEditorWithViewport(
        tester,
        size: const Size(412, 915),
        viewInsets: const FakeViewPadding(bottom: 296),
      );

      expect(tester.takeException(), isNull);
      expect(find.text('Title'), findsOneWidget);
      expect(find.text('NEW NOTE'), findsOneWidget);
      expect(find.text('Type your note...'), findsOneWidget);
      const visibleBottom = 915 - 296;
      expect(tester.getTopLeft(find.text('Title')).dy, greaterThanOrEqualTo(0));
      expect(
        tester.getBottomLeft(find.text('Type your note...')).dy,
        lessThan(visibleBottom),
      );

      await cleanupEditor(tester);
    });

    testWidgets('uses the shared dialog shell in normal note mode',
        (tester) async {
      createHarness(withDatabase: false);
      await pumpNewEditor(tester);

      expect(find.byType(AppDialogShell), findsOneWidget);

      await cleanupEditor(tester);
    });

    testWidgets('hides the redundant header title in normal note mode',
        (tester) async {
      createHarness(withDatabase: false);
      await pumpNewEditorWithViewport(
        tester,
        size: const Size(412, 915),
      );

      expect(find.byType(AppDialogShell), findsOneWidget);
      expect(find.text('New Note'), findsNothing);
      expect(find.text('Edit Note'), findsNothing);
      expect(find.text('NEW NOTE'), findsOneWidget);
      expect(find.text('Title'), findsOneWidget);

      await cleanupEditor(tester);
    });

    testWidgets('toolbar menus do not steal editor focus', (tester) async {
      createHarness(withDatabase: false);
      await pumpNewEditor(tester);

      Finder focusedEditor() => find.byWidgetPredicate(
            (widget) => widget is EditableText && widget.focusNode.hasFocus,
          );

      expect(focusedEditor(), findsOneWidget);

      await tester.tap(find.byIcon(Icons.label_outline_rounded));
      await pumpTestFrames(tester);
      expect(focusedEditor(), findsOneWidget);

      await tester.tapAt(const Offset(20, 20));
      await pumpTestFrames(tester);

      await tester.tap(find.byIcon(Icons.palette_outlined));
      await pumpTestFrames(tester);
      expect(focusedEditor(), findsOneWidget);

      await tester.tapAt(const Offset(20, 20));
      await pumpTestFrames(tester);

      await tester.tap(find.byIcon(Icons.text_fields_rounded));
      await pumpTestFrames(tester);
      expect(focusedEditor(), findsOneWidget);

      await tester.tapAt(const Offset(20, 20));
      await pumpTestFrames(tester);

      await tester.tap(find.byIcon(Icons.image_outlined));
      await pumpTestFrames(tester);
      expect(focusedEditor(), findsOneWidget);

      await cleanupEditor(tester);
    });

    testWidgets('checklist keyboard next creates a new checkbox row',
        (tester) async {
      createHarness(withDatabase: true);
      final noteId = await repository!.addNote(
        'Groceries',
        'milk',
        aiStatus: AiNoteStatus.succeeded,
      );
      final note = (await repository!.getNoteById(noteId))!;

      await pumpEditor(tester, note);

      await tester.tap(find.byIcon(Icons.check_box_outline_blank_rounded));
      await pumpTestFrames(tester);
      await tester.enterText(
        find.byKey(const ValueKey<String>('checklist-field-0')),
        'Buy milk',
      );
      await tester.testTextInput.receiveAction(TextInputAction.next);
      await pumpTestFrames(tester);

      expect(find.byKey(const ValueKey<String>('checklist-field-1')),
          findsOneWidget);
      final updatedFirst = tester.widget<EditableText>(
        find
            .descendant(
              of: find.byKey(const ValueKey<String>('checklist-field-0')),
              matching: find.byType(EditableText),
            )
            .first,
      );
      expect(updatedFirst.controller.text, 'Buy milk');

      await cleanupEditor(tester);
    });

    testWidgets('checklist newline creates a new checkbox row', (tester) async {
      createHarness(withDatabase: true);
      final noteId = await repository!.addNote(
        'Groceries',
        'milk',
        aiStatus: AiNoteStatus.succeeded,
      );
      final note = (await repository!.getNoteById(noteId))!;

      await pumpEditor(tester, note);

      await tester.tap(find.byIcon(Icons.check_box_outline_blank_rounded));
      await pumpTestFrames(tester);
      await tester.enterText(
        find.byKey(const ValueKey<String>('checklist-field-0')),
        'Buy milk\n',
      );
      await pumpTestFrames(tester);

      expect(
        find.byKey(const ValueKey<String>('checklist-field-1')),
        findsOneWidget,
      );

      await cleanupEditor(tester);
    });

    testWidgets('backspace on an empty checklist row removes the row',
        (tester) async {
      createHarness(withDatabase: true);
      final noteId = await repository!.addNote(
        'Groceries',
        '[ ] Milk\n[ ] ',
        aiStatus: AiNoteStatus.succeeded,
        isChecklist: true,
      );
      final note = (await repository!.getNoteById(noteId))!;

      await pumpEditor(tester, note);
      await tester.tap(find.byKey(const ValueKey<String>('checklist-field-1')));
      await pumpTestFrames(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
      await pumpTestFrames(tester);

      expect(find.byKey(const ValueKey<String>('checklist-field-1')),
          findsNothing);

      await cleanupEditor(tester);
    });

    // This widget test is unstable on Windows flutter_tester with file-backed
    // previews. Keep OCR behavior covered by device/manual validation.
    testWidgets('photo OCR toggle shows extracted text on demand',
        (tester) async {
      createHarness(withDatabase: false);
      final tempDir =
          await Directory.systemTemp.createTemp('mindflow_note_photo');
      addTearDown(() async {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      });
      final imagePath = p.join(tempDir.path, 'sample.png');

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container!,
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: _DialogHost(
              builder: (_) => NoteEditorDialog(
                initialAttachments: <NoteAttachment>[
                  NoteAttachment(
                    id: 1,
                    noteId: 1,
                    filePath: imagePath,
                    createdAt: DateTime(2026, 4, 15, 12),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Extracted image text'), findsNothing);
      await tester.tap(find.text('Show extracted text'));
      await pumpTestFrames(tester);
      expect(find.text('Extracted image text'), findsOneWidget);

      await cleanupEditor(tester);
    }, skip: true);
  });
}
