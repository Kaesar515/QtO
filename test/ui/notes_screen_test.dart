import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/ai/ai_model_download_manager.dart';
import 'package:mind_flow/ai/ai_note_status.dart';
import 'package:mind_flow/ai/ai_orchestrator.dart';
import 'package:mind_flow/ai/ai_process_result.dart';
import 'package:mind_flow/ai/application/ai_note_processor.dart';
import 'package:mind_flow/ai/application/ai_runtime_manager.dart';
import 'package:mind_flow/ai/domain/ai_multimodal_request.dart';
import 'package:mind_flow/ai/domain/entities/ai_backend_type.dart';
import 'package:mind_flow/ai/domain/entities/ai_command_intent.dart';
import 'package:mind_flow/ai/model_catalog.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/ai_runtime_repository.dart';
import 'package:mind_flow/database/label_codec.dart';
import 'package:mind_flow/database/note_list_query.dart';
import 'package:mind_flow/diagnostics/app_diagnostics.dart';
import 'package:mind_flow/diagnostics/ui_performance_diagnostics_flag.dart';
import 'package:mind_flow/l10n/app_localizations.dart';
import 'package:mind_flow/database/notes_repository.dart';
import 'package:mind_flow/theme/app_theme.dart';
import 'package:mind_flow/ui/components/app_search_bar.dart';
import 'package:mind_flow/ui/screens/notes_screen.dart';
import 'package:mind_flow/ui/screens/notes_screen_performance_probe.dart';
import 'package:mind_flow/ui/state/beta_features_preferences.dart';
import 'package:mind_flow/ui/widgets/label_management_dialog.dart';
import 'package:mind_flow/ui/widgets/note_card.dart';
import 'package:mind_flow/ui/widgets/slow_pulse_indicator.dart';

import '../helpers/overflow_test_guard.dart';
import '../helpers/widget_test_harness.dart';

class _InMemoryNotesRepository extends NotesRepository {
  _InMemoryNotesRepository()
      : super(AppDatabase.forTesting(NativeDatabase.memory()));

  final Map<int, Note> _notes = <int, Note>{};
  final StreamController<List<Note>> _notesController =
      StreamController<List<Note>>.broadcast(sync: true);
  final Map<String, int> labelColorDefaults = <String, int>{};
  int _nextId = 1;

  List<Note> get notes {
    final sorted = _notes.values.toList(growable: false)
      ..sort((a, b) => a.manualOrder.compareTo(b.manualOrder));
    return sorted;
  }

  List<Note> get activeNotes {
    final sorted = _notes.values
        .where((note) => !note.isArchived && note.trashedAt == null)
        .toList(growable: false)
      ..sort((a, b) {
        final pinnedCompare = (b.isPinned ? 1 : 0) - (a.isPinned ? 1 : 0);
        if (pinnedCompare != 0) {
          return pinnedCompare;
        }
        final manualCompare = a.manualOrder.compareTo(b.manualOrder);
        if (manualCompare != 0) {
          return manualCompare;
        }
        final updatedCompare = b.updatedAt.compareTo(a.updatedAt);
        if (updatedCompare != 0) {
          return updatedCompare;
        }
        return b.id.compareTo(a.id);
      });
    return sorted;
  }

  void _emitNotes() {
    if (_notesController.isClosed) {
      return;
    }
    _notesController.add(notes);
  }

  List<VisibleNoteRow> _visibleRowsForQuery(NotesListQuery query) {
    final normalized = query.normalized();
    final search = normalized.searchQuery.toLowerCase();
    final selectedLabel = normalizeLabelName(normalized.selectedLabel);
    final filtered = activeNotes.where((note) {
      if (selectedLabel != null &&
          !storedLabelsContain(note.tags, selectedLabel)) {
        return false;
      }
      if (search.isEmpty) {
        return true;
      }
      return note.title.toLowerCase().contains(search) ||
          note.originalText.toLowerCase().contains(search) ||
          (note.refinedText?.toLowerCase().contains(search) ?? false);
    }).toList(growable: false);

    final sorted = List<Note>.from(filtered);
    switch (normalized.sortMode) {
      case NotesSortMode.modified:
        sorted.sort((a, b) {
          final pinnedCompare = (b.isPinned ? 1 : 0) - (a.isPinned ? 1 : 0);
          if (pinnedCompare != 0) {
            return pinnedCompare;
          }
          final updatedCompare = b.updatedAt.compareTo(a.updatedAt);
          if (updatedCompare != 0) {
            return updatedCompare;
          }
          return b.id.compareTo(a.id);
        });
        break;
      case NotesSortMode.created:
        sorted.sort((a, b) {
          final pinnedCompare = (b.isPinned ? 1 : 0) - (a.isPinned ? 1 : 0);
          if (pinnedCompare != 0) {
            return pinnedCompare;
          }
          final createdCompare = b.createdAt.compareTo(a.createdAt);
          if (createdCompare != 0) {
            return createdCompare;
          }
          return b.id.compareTo(a.id);
        });
        break;
      case NotesSortMode.manual:
        sorted.sort((a, b) {
          final pinnedCompare = (b.isPinned ? 1 : 0) - (a.isPinned ? 1 : 0);
          if (pinnedCompare != 0) {
            return pinnedCompare;
          }
          final manualCompare = a.manualOrder.compareTo(b.manualOrder);
          if (manualCompare != 0) {
            return manualCompare;
          }
          return b.id.compareTo(a.id);
        });
        break;
    }

    return sorted
        .take(normalized.pageSize)
        .map((note) => VisibleNoteRow(
              id: note.id,
              title: note.title,
              originalText: note.originalText,
              refinedText: note.refinedText,
              tags: note.tags,
              aiStatus: note.aiStatus,
              colorIndex: note.colorIndex,
              isChecklist: note.isChecklist,
              isPinned: note.isPinned,
              manualOrder: note.manualOrder,
              createdAt: note.createdAt,
              updatedAt: note.updatedAt,
            ))
        .toList(growable: false);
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
      refinedText: refinedText,
      aiStatus: aiStatus,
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
    _emitNotes();
    return id;
  }

  @override
  Future<Note?> getNoteById(int id) async => _notes[id];

  @override
  Stream<Note?> watchNoteByIdStream(int id) {
    return _notesController.stream
        .map((_) => _notes[id])
        .startWith(_notes[id])
        .distinct();
  }

  @override
  Stream<List<VisibleNoteRow>> watchVisibleNoteRows({
    required NotesListQuery query,
  }) {
    return _notesController.stream
        .map((_) => _visibleRowsForQuery(query))
        .startWith(_visibleRowsForQuery(query))
        .distinct(
          (previous, next) =>
              _visibleRowListsEqualForSortMode(previous, next, query.sortMode),
        );
  }

  @override
  Future<void> setLabelsOnNote(int noteId, Iterable<String> labels) async {
    final note = _notes[noteId];
    if (note == null) return;
    _notes[noteId] = note.copyWith(tags: Value(encodeStoredLabels(labels)));
    _emitNotes();
  }

  @override
  Future<void> setLabelDefaultColor(String label, int? colorIndex) async {
    if (colorIndex == null) {
      labelColorDefaults.remove(label.toLowerCase());
      return;
    }
    labelColorDefaults[label.toLowerCase()] = colorIndex;
  }

  @override
  int? resolveDefaultColorForLabels(
    Iterable<String> labels, {
    Map<String, int>? colorDefaults,
  }) {
    return resolveDefaultNoteColorForLabels(
      labels,
      colorDefaults: colorDefaults ?? labelColorDefaults,
    );
  }

  @override
  Future<void> replaceManualOrder(List<int> orderedIds) async {
    for (var index = 0; index < orderedIds.length; index++) {
      final id = orderedIds[index];
      final note = _notes[id];
      if (note != null) {
        _notes[id] = note.copyWith(manualOrder: index);
      }
    }
    _emitNotes();
  }

  @override
  Future<List<int>> getActiveSourceOrderIdsForReorder({
    String? selectedLabel,
  }) async {
    final normalizedLabel = normalizeLabelName(selectedLabel);
    return activeNotes
        .where((note) =>
            normalizedLabel == null ||
            storedLabelsContain(note.tags, normalizedLabel))
        .map((note) => note.id)
        .toList(growable: false);
  }

  Future<void> close() async {
    await _notesController.close();
    await db.close();
  }
}

extension<T> on Stream<T> {
  Stream<T> startWith(T initialValue) async* {
    yield initialValue;
    yield* this;
  }
}

class _RecordingDiagnosticsService implements AppDiagnosticsService {
  final List<AppDiagnosticEventRecord> events = <AppDiagnosticEventRecord>[];
  Map<String, Object?>? _lastRecoveredDangerousOperation;
  Map<String, Object?>? _lastRecoveredAppSessionSnapshot;

  @override
  Map<String, Object?>? get lastRecoveredDangerousOperation =>
      _lastRecoveredDangerousOperation;

  @override
  Map<String, Object?>? get lastRecoveredAppSessionSnapshot =>
      _lastRecoveredAppSessionSnapshot;

  @override
  Future<void> clearTemporaryDiagnostics() async {}

  @override
  Future<void> beginDangerousOperation({
    required String operation,
    required String scope,
    Map<String, Object?>? data,
  }) async {}

  @override
  Future<void> endDangerousOperation() async {}

  @override
  Future<String> exportCombinedLog() async => 'memory://export.md';

  @override
  Future<String> getCurrentLogPath() async => 'memory://diagnostics.md';

  @override
  Future<void> initialize() async {}

  @override
  Future<void> logError({
    required String scope,
    required String event,
    required Object error,
    StackTrace? stackTrace,
    Map<String, Object?>? data,
  }) async {}

  @override
  Future<void> logEvent({
    required String scope,
    required String event,
    String? message,
    Map<String, Object?>? data,
  }) async {
    events.add(
      AppDiagnosticEventRecord(
        timestamp: DateTime(2026, 5, 8, 12),
        scope: scope,
        event: event,
        data: data ?? const <String, Object?>{},
      ),
    );
  }

  @override
  List<AppDiagnosticEventRecord> recentEvents({String? scope, String? event}) {
    return events.where((record) {
      if (scope != null && record.scope != scope) {
        return false;
      }
      if (event != null && record.event != event) {
        return false;
      }
      return true;
    }).toList(growable: false);
  }

  @override
  Future<void> recordAppSessionSnapshot({
    required String phase,
    Map<String, Object?>? data,
  }) async {
    _lastRecoveredAppSessionSnapshot = <String, Object?>{
      'phase': phase,
      ...?data,
    };
  }

  @override
  Future<Map<String, Object?>?> recoverPreviousAppSessionSnapshot() async {
    return _lastRecoveredAppSessionSnapshot;
  }

  @override
  Future<Map<String, Object?>?> recoverUnfinishedDangerousOperation() async {
    return _lastRecoveredDangerousOperation;
  }
}

class _FakeNotesFrameSampler implements NotesFrameSampler {
  final List<NotesFrameSamplesListener> _listeners =
      <NotesFrameSamplesListener>[];

  @override
  void addListener(NotesFrameSamplesListener listener) {
    _listeners.add(listener);
  }

  @override
  void removeListener(NotesFrameSamplesListener listener) {
    _listeners.remove(listener);
  }

  void emit(List<NotesFrameSample> samples) {
    for (final listener in List<NotesFrameSamplesListener>.from(_listeners)) {
      listener(samples);
    }
  }
}

class _UiTestRuntimeEngine implements AiRuntimeEngine {
  @override
  Future<String> ensureModelIsLocal(String modelFileName) async =>
      '/tmp/$modelFileName';

  @override
  Future<Map<String, dynamic>> benchmarkBackend({
    String modelFileName = aiActiveModelName,
    required AiBackendType backendType,
    String operationMode = 'chat',
    required String prompt,
    required int maxGenTokens,
    String? runtimeProfileOverride,
  }) async =>
      <String, dynamic>{'success': true};

  @override
  Future<Map<String, dynamic>> probeBackend({
    String modelFileName = aiActiveModelName,
    required AiBackendType backendType,
    String? runtimeProfileOverride,
  }) async =>
      <String, dynamic>{'successful': true};

  @override
  Future<AiProcessResult> processNote(
    String text, {
    AiCommandIntent fallbackCommandIntent = AiCommandIntent.none,
    String? modelFileName,
    AiBackendType? backendType,
    String? runtimeProfileOverride,
    Duration? requestTimeout,
    Duration? cancelDrainTimeout,
  }) async =>
      AiProcessResult.success(refinedText: 'ok', suggestions: const []);

  @override
  Future<String> processChat(
    String prompt, {
    String? modelFileName,
    AiBackendType? backendType,
    String? runtimeProfileOverride,
  }) async =>
      'ok';

  @override
  Stream<String> processChatStream(
    String prompt, {
    String? modelFileName,
    AiBackendType? backendType,
    String? runtimeProfileOverride,
  }) async* {
    yield 'ok';
  }

  @override
  Stream<String> processMultimodalChatStream(
    AiMultimodalRequest request, {
    String? modelFileName,
    AiBackendType? backendType,
    String? runtimeProfileOverride,
  }) async* {
    yield 'ok';
  }

  @override
  Future<AiProcessResult> processMultimodalNote(
    AiMultimodalRequest request, {
    AiCommandIntent fallbackCommandIntent = AiCommandIntent.none,
    String? modelFileName,
    AiBackendType? backendType,
    String? runtimeProfileOverride,
    Duration? requestTimeout,
    Duration? cancelDrainTimeout,
  }) async =>
      AiProcessResult.success(refinedText: 'ok', suggestions: const []);

  @override
  Future<bool> removeLocalModelCopy(String modelFileName) async => true;

  @override
  Future<bool> setRuntimeProfile(String runtimeProfile) async => true;

  @override
  Future<void> unloadCurrentModel() async {}

  @override
  Future<bool> warmModel({
    String modelFileName = aiActiveModelName,
    AiBackendType backendType = AiBackendType.llamaCpu,
    String? runtimeProfileOverride,
  }) async =>
      true;
}

class _UiTestManagedModelDownloader implements AiManagedModelDownloader {
  @override
  Future<String> downloadModel({
    required AiManagedModel model,
    required String targetPath,
    AiManagedModelDownloadProgressCallback? onProgress,
  }) async =>
      targetPath;
}

Note? _noteForId(Iterable<Note> notes, int noteId) {
  for (final note in notes) {
    if (note.id == noteId) {
      return note;
    }
  }
  return null;
}

List<VisibleNoteRow> _visibleRowsForQuery(
  Iterable<Note> notes,
  NotesListQuery query,
) {
  final normalized = query.normalized();
  final search = normalized.searchQuery.toLowerCase();
  final selectedLabel = normalizeLabelName(normalized.selectedLabel);
  final filtered = notes.where((note) {
    if (note.isArchived || note.trashedAt != null) {
      return false;
    }
    if (selectedLabel != null &&
        !storedLabelsContain(note.tags, selectedLabel)) {
      return false;
    }
    if (search.isEmpty) {
      return true;
    }
    return note.title.toLowerCase().contains(search) ||
        note.originalText.toLowerCase().contains(search) ||
        (note.refinedText?.toLowerCase().contains(search) ?? false);
  }).toList(growable: false);

  switch (normalized.sortMode) {
    case NotesSortMode.modified:
      filtered.sort((a, b) {
        final pinnedCompare = (b.isPinned ? 1 : 0) - (a.isPinned ? 1 : 0);
        if (pinnedCompare != 0) {
          return pinnedCompare;
        }
        final updatedCompare = b.updatedAt.compareTo(a.updatedAt);
        if (updatedCompare != 0) {
          return updatedCompare;
        }
        return b.id.compareTo(a.id);
      });
      break;
    case NotesSortMode.created:
      filtered.sort((a, b) {
        final pinnedCompare = (b.isPinned ? 1 : 0) - (a.isPinned ? 1 : 0);
        if (pinnedCompare != 0) {
          return pinnedCompare;
        }
        final createdCompare = b.createdAt.compareTo(a.createdAt);
        if (createdCompare != 0) {
          return createdCompare;
        }
        return b.id.compareTo(a.id);
      });
      break;
    case NotesSortMode.manual:
      filtered.sort((a, b) {
        final pinnedCompare = (b.isPinned ? 1 : 0) - (a.isPinned ? 1 : 0);
        if (pinnedCompare != 0) {
          return pinnedCompare;
        }
        final manualCompare = a.manualOrder.compareTo(b.manualOrder);
        if (manualCompare != 0) {
          return manualCompare;
        }
        return b.id.compareTo(a.id);
      });
      break;
  }

  return filtered
      .take(normalized.pageSize)
      .map((note) => VisibleNoteRow(
            id: note.id,
            title: note.title,
            originalText: note.originalText,
            refinedText: note.refinedText,
            tags: note.tags,
            aiStatus: note.aiStatus,
            colorIndex: note.colorIndex,
            isChecklist: note.isChecklist,
            isPinned: note.isPinned,
            manualOrder: note.manualOrder,
            createdAt: note.createdAt,
            updatedAt: note.updatedAt,
          ))
      .toList(growable: false);
}

Stream<List<VisibleNoteRow>> _visibleRowsStream(
  Stream<List<Note>> notesStream,
  NotesListQuery query,
) {
  return notesStream
      .map((notes) => _visibleRowsForQuery(notes, query))
      .distinct(
        (previous, next) =>
            _visibleRowListsEqualForSortMode(previous, next, query.sortMode),
      );
}

bool _visibleRowListsEqualForSortMode(
  List<VisibleNoteRow> previous,
  List<VisibleNoteRow> next,
  NotesSortMode sortMode,
) {
  if (identical(previous, next)) {
    return true;
  }
  if (previous.length != next.length) {
    return false;
  }
  for (var index = 0; index < previous.length; index++) {
    final a = previous[index];
    final b = next[index];
    if (a.id != b.id || a.isPinned != b.isPinned) {
      return false;
    }
    final sortFieldMatches = switch (sortMode) {
      NotesSortMode.modified => a.updatedAt == b.updatedAt,
      NotesSortMode.created => a.createdAt == b.createdAt,
      NotesSortMode.manual => a.manualOrder == b.manualOrder,
    };
    if (!sortFieldMatches) {
      return false;
    }
  }
  return true;
}

void main() {
  group('NotesScreen gestures', () {
    late _InMemoryNotesRepository repository;
    var cleanupRegistered = false;
    var cleanedUp = false;

    setUp(() {
      repository = _InMemoryNotesRepository();
      cleanupRegistered = false;
      cleanedUp = false;
    });

    Future<void> cleanupNotesScreen(WidgetTester tester) async {
      if (cleanedUp) return;
      cleanedUp = true;
      await cleanupWidgetTest(tester, dispose: repository.close);
    }

    Future<void> pumpNotesScreen(
      WidgetTester tester, {
      Locale? locale,
      double textScale = 1,
      Size size = const Size(800, 1280),
      bool enableBetaFeatures = true,
      bool startInGrid = false,
      List<Override> overrides = const <Override>[],
    }) async {
      if (!cleanupRegistered) {
        cleanupRegistered = true;
        addTearDown(() => cleanupNotesScreen(tester));
      }
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            notesRepositoryProvider.overrideWithValue(repository),
            noteAttachmentsProvider.overrideWith(
              (ref, noteId) => Stream.value(const <NoteAttachment>[]),
            ),
            noteAttachmentsByNoteProvider.overrideWith(
              (ref) => Stream.value(const <int, List<NoteAttachment>>{}),
            ),
            pendingSuggestionCountsByNoteProvider.overrideWith(
              (ref) => Stream.value(const <int, int>{}),
            ),
            pendingSuggestionCountStreamProvider.overrideWith(
              (ref, noteId) => ref
                  .watch(pendingSuggestionCountsByNoteProvider.stream)
                  .map((counts) => counts[noteId] ?? 0),
            ),
            labelColorDefaultsProvider.overrideWith(
              (ref) => Stream.value(repository.labelColorDefaults),
            ),
            pinnedLabelsProvider.overrideWith(
              (ref) => Stream.value(const <String>[]),
            ),
            aiNoteQueueStatusProvider.overrideWith(
              (ref) => Stream.value(
                const AiNoteQueueStatus(
                  queuedCount: 0,
                  activeCount: 0,
                  maxQueuedCount: 6,
                ),
              ),
            ),
            initialBetaFeaturesEnabledProvider.overrideWithValue(
              enableBetaFeatures,
            ),
            persistBetaFeaturesEnabledProvider.overrideWithValue(
              (_) async {},
            ),
            ...overrides,
          ],
          child: MaterialApp(
            locale: locale,
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            theme: AppTheme.darkTheme,
            builder: (context, child) {
              final mediaQuery = MediaQuery.of(context);
              return MediaQuery(
                data: mediaQuery.copyWith(
                  textScaler: TextScaler.linear(textScale),
                ),
                child: child!,
              );
            },
            home: const Scaffold(
              endDrawer: Drawer(),
              body: NotesScreen(),
            ),
          ),
        ),
      );

      await pumpTestFrames(tester);

      if (startInGrid) {
        await tester.tap(find.byIcon(Icons.grid_view_rounded));
        await pumpTestFrames(tester);
      }
    }

    testWidgets('long press on a note opens the actions menu', (tester) async {
      await repository.addNote('First note', 'Alpha');

      await pumpNotesScreen(tester);

      await tester.longPress(find.text('First note'));
      await pumpTestFrames(tester);

      expect(find.text('Open note'), findsNothing);
      expect(find.text('Convert to task'), findsOneWidget);
      expect(find.text('Convert to calendar event'), findsOneWidget);
      expect(find.text('Apply labels'), findsOneWidget);
      expect(find.text('Export note'), findsOneWidget);
      expect(find.text('Move to trash'), findsOneWidget);

      await cleanupNotesScreen(tester);
    });

    testWidgets('arabic locale localizes note actions and sort menu', (
      tester,
    ) async {
      await repository.addNote('First note', 'Alpha');

      await pumpNotesScreen(tester, locale: const Locale('ar'));

      await tester.longPress(find.text('First note'));
      await pumpTestFrames(tester);

      expect(find.text('تحويل إلى مهمة'), findsOneWidget);
      expect(find.text('تحويل إلى حدث تقويم'), findsOneWidget);
      expect(find.text('تطبيق الوسوم'), findsOneWidget);
      expect(find.text('نقل إلى المهملات'), findsOneWidget);
      expect(find.text('Convert to task'), findsNothing);

      await tester.tapAt(const Offset(20, 20));
      await pumpTestFrames(tester);

      await tester.tap(find.byTooltip('فرز الملاحظات'));
      await pumpTestFrames(tester);

      expect(find.text('تاريخ التعديل'), findsOneWidget);
      expect(find.text('تاريخ الإنشاء'), findsOneWidget);
      expect(find.text('ترتيب مخصص'), findsOneWidget);
      expect(find.text('Date modified'), findsNothing);

      await cleanupNotesScreen(tester);
    });

    testWidgets('german note actions survive compact width with larger text', (
      tester,
    ) async {
      final collector = FlutterErrorCollector()..start();
      await repository.addNote(
        'Sehr langer Besprechungsnotiztitel für kompakten Menüdruck',
        'Alpha',
      );

      await pumpNotesScreen(
        tester,
        locale: const Locale('de'),
        textScale: 1.6,
        size: const Size(320, 640),
      );

      await tester.longPress(find.textContaining('Sehr langer'));
      await pumpTestFrames(tester);

      expect(find.text('In Aufgabe umwandeln'), findsOneWidget);
      expect(tester.takeException(), isNull);
      collector.expectNoOverflow();
      collector.stop();

      await cleanupNotesScreen(tester);
    });

    testWidgets('german notes top bar survives compact width with larger text',
        (tester) async {
      await repository.addNote('Erste Notiz', 'Alpha');

      await pumpNotesScreen(
        tester,
        locale: const Locale('de'),
        textScale: 1.6,
        size: const Size(320, 640),
      );

      await tester.tap(find.byTooltip('Notizen sortieren'));
      await pumpTestFrames(tester);

      expect(find.text('Änderungsdatum'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await cleanupNotesScreen(tester);
    });

    testWidgets('notes top bar and grid are inset on large tablet widths',
        (tester) async {
      await repository.addNote('First note', 'Alpha');
      await repository.addNote('Second note', 'Beta');
      await repository.addNote('Third note', 'Gamma');
      await repository.addNote('Fourth note', 'Delta');

      await pumpNotesScreen(
        tester,
        size: const Size(1366, 1024),
      );

      expect(
        tester.getTopLeft(find.byType(AppSearchBar)).dx,
        greaterThan(20),
      );
      expect(
        tester.getTopLeft(find.byType(NoteCard).first).dx,
        greaterThan(20),
      );
      expect(tester.takeException(), isNull);

      await cleanupNotesScreen(tester);
    });

    testWidgets('beta disabled hides the view toggle and forces list mode',
        (tester) async {
      await repository.addNote('First note', 'Alpha');
      await repository.addNote('Second note', 'Beta');

      await pumpNotesScreen(
        tester,
        enableBetaFeatures: false,
      );

      expect(find.byIcon(Icons.grid_view_rounded), findsNothing);
      expect(find.byIcon(Icons.view_agenda_outlined), findsNothing);
      expect(find.byType(SliverFixedExtentList), findsOneWidget);
      expect(find.byType(SliverGrid), findsNothing);

      await cleanupNotesScreen(tester);
    });

    testWidgets('beta enabled shows the grid toggle again', (tester) async {
      await repository.addNote('First note', 'Alpha');

      await pumpNotesScreen(
        tester,
        startInGrid: true,
      );

      expect(find.byType(SliverGrid), findsOneWidget);
      expect(find.byIcon(Icons.view_agenda_outlined), findsOneWidget);

      await cleanupNotesScreen(tester);
    });

    testWidgets('drag handle still reorders notes', (tester) async {
      final firstId = await repository.addNote('First note', 'Alpha');
      await repository.addNote('Second note', 'Beta');

      await pumpNotesScreen(
        tester,
        startInGrid: true,
      );
      await tester.tap(find.byTooltip('Sort notes'));
      await pumpTestFrames(tester);
      await tester.tap(find.text('Custom order'));
      await pumpTestFrames(tester);

      final handle = find.byKey(ValueKey('note-drag-handle-$firstId'));
      final target = find.text('Second note');

      expect(handle, findsOneWidget);
      expect(target, findsOneWidget);

      final gesture = await tester.startGesture(tester.getCenter(handle));
      await tester.pump(const Duration(milliseconds: 260));
      await gesture.moveTo(tester.getCenter(target));
      await pumpTestFrames(tester);
      await gesture.up();
      await pumpTestFrames(tester);

      final ordered = repository.notes;
      expect(
        ordered.map((note) => note.title).take(2).toList(),
        <String>['Second note', 'First note'],
      );

      await cleanupNotesScreen(tester);
    });

    testWidgets('notes do not build drag targets until a drag starts',
        (tester) async {
      await repository.addNote('First note', 'Alpha');
      await repository.addNote('Second note', 'Beta');

      await pumpNotesScreen(tester);

      expect(
        find.byWidgetPredicate((widget) => widget is DragTarget<int>),
        findsNothing,
      );

      await cleanupNotesScreen(tester);
    });

    testWidgets('quick touch on drag handle does not reorder notes',
        (tester) async {
      final firstId = await repository.addNote('First note', 'Alpha');
      await repository.addNote('Second note', 'Beta');

      await pumpNotesScreen(tester);

      final handle = find.byKey(ValueKey('note-drag-handle-$firstId'));
      final target = find.text('Second note');

      final gesture = await tester.startGesture(tester.getCenter(handle));
      await tester.pump(const Duration(milliseconds: 120));
      await gesture.moveTo(tester.getCenter(target));
      await pumpTestFrames(tester);
      await gesture.up();
      await pumpTestFrames(tester);

      final ordered = repository.notes;
      expect(
        ordered.map((note) => note.title).take(2).toList(),
        <String>['First note', 'Second note'],
      );

      await cleanupNotesScreen(tester);
    });

    testWidgets('list mode drag handle still reorders notes', (tester) async {
      final firstId = await repository.addNote('First note', 'Alpha');
      await repository.addNote('Second note', 'Beta');

      await pumpNotesScreen(tester);
      await tester.tap(find.byTooltip('Sort notes'));
      await pumpTestFrames(tester);
      await tester.tap(find.text('Custom order'));
      await pumpTestFrames(tester);

      final handle = find.byKey(ValueKey('note-drag-handle-$firstId'));
      final target = find.text('Second note');

      expect(handle, findsOneWidget);
      expect(target, findsOneWidget);

      final gesture = await tester.startGesture(tester.getCenter(handle));
      await tester.pump(const Duration(milliseconds: 260));
      await gesture.moveTo(tester.getCenter(target));
      await pumpTestFrames(tester);
      await gesture.up();
      await pumpTestFrames(tester);

      final ordered = repository.notes;
      expect(
        ordered.map((note) => note.title).take(2).toList(),
        <String>['Second note', 'First note'],
      );

      await cleanupNotesScreen(tester);
    });

    testWidgets('list mode uses fixed-extent sliver geometry', (tester) async {
      await repository.addNote('First note', 'Alpha');
      await repository.addNote('Second note', 'Beta');

      await pumpNotesScreen(tester);

      final fixedExtentList = find.byType(SliverFixedExtentList);
      expect(fixedExtentList, findsOneWidget);

      final widget = tester.widget<SliverFixedExtentList>(fixedExtentList);
      expect(widget.itemExtent, 220);

      await cleanupNotesScreen(tester);
    });

    testWidgets('list mode increases cache extent under hot queue pressure',
        (tester) async {
      for (var index = 0; index < 4; index++) {
        await repository.addNote(
          'Hot list note $index',
          'Body $index',
          aiStatus: index == 0 ? AiNoteStatus.processing : AiNoteStatus.queued,
        );
      }

      await pumpNotesScreen(
        tester,
        overrides: [
          aiNoteQueueStatusProvider.overrideWith(
            (ref) => Stream.value(
              const AiNoteQueueStatus(
                queuedCount: 3,
                activeCount: 1,
                maxQueuedCount: 6,
                activeNoteId: 1,
                activeStage: 'extract_actions',
                activeElapsedMs: 18000,
                queuedNoteIds: <int>[2, 3, 4],
              ),
            ),
          ),
        ],
      );

      final scrollView = tester.widget<CustomScrollView>(
        find.byType(CustomScrollView),
      );
      expect(scrollView.cacheExtent, 1320);

      await cleanupNotesScreen(tester);
    });

    testWidgets('Notes uses modified sort by default for the visible row query',
        (tester) async {
      await repository.addNote('Older note', 'Alpha');

      NotesListQuery? capturedQuery;

      await pumpNotesScreen(
        tester,
        overrides: [
          visibleNoteRowsProvider.overrideWith(
            (ref, query) {
              capturedQuery = query;
              return Stream.value(_visibleRowsForQuery(repository.notes, query));
            },
          ),
        ],
        startInGrid: true,
      );

      expect(capturedQuery, isNotNull);
      expect(capturedQuery!.sortMode, NotesSortMode.modified);

      await cleanupNotesScreen(tester);
    });

    testWidgets('list mode keeps normal cache extent on the shared cache policy',
        (tester) async {
      for (var index = 0; index < 4; index++) {
        await repository.addNote(
          'Normal list note $index',
          'Body $index',
        );
      }

      await pumpNotesScreen(tester);

      final scrollView = tester.widget<CustomScrollView>(
        find.byType(CustomScrollView),
      );
      expect(scrollView.cacheExtent, 1540);

      await cleanupNotesScreen(tester);
    });

    testWidgets(
        'grid mode trims cache extent more aggressively under hot queue pressure',
        (tester) async {
      for (var index = 0; index < 4; index++) {
        await repository.addNote(
          'Hot grid note $index',
          'Body $index',
          aiStatus: index == 0 ? AiNoteStatus.processing : AiNoteStatus.queued,
        );
      }

      await pumpNotesScreen(
        tester,
        overrides: [
          aiNoteQueueStatusProvider.overrideWith(
            (ref) => Stream.value(
              const AiNoteQueueStatus(
                queuedCount: 3,
                activeCount: 1,
                maxQueuedCount: 6,
                activeNoteId: 1,
                activeStage: 'extract_actions',
                activeElapsedMs: 30000,
                queuedNoteIds: <int>[2, 3, 4],
              ),
            ),
          ),
        ],
        startInGrid: true,
      );

      final scrollView = tester.widget<CustomScrollView>(
        find.byType(CustomScrollView),
      );
      expect(scrollView.cacheExtent, 120);

      await cleanupNotesScreen(tester);
    });

    testWidgets('grid mode keeps normal cache extent on a short viewport budget',
        (tester) async {
      for (var index = 0; index < 4; index++) {
        await repository.addNote(
          'Normal grid note $index',
          'Body $index',
        );
      }

      await pumpNotesScreen(
        tester,
        startInGrid: true,
      );

      final scrollView = tester.widget<CustomScrollView>(
        find.byType(CustomScrollView),
      );
      expect(scrollView.cacheExtent, 320);

      await cleanupNotesScreen(tester);
    });

    testWidgets('grid mode trims cache extent under active queue pressure',
        (tester) async {
      for (var index = 0; index < 4; index++) {
        await repository.addNote(
          'Active grid note $index',
          'Body $index',
          aiStatus: index == 0 ? AiNoteStatus.processing : AiNoteStatus.queued,
        );
      }

      await pumpNotesScreen(
        tester,
        overrides: [
          aiNoteQueueStatusProvider.overrideWith(
            (ref) => Stream.value(
              const AiNoteQueueStatus(
                queuedCount: 1,
                activeCount: 1,
                maxQueuedCount: 6,
                activeNoteId: 1,
                activeStage: 'refine_only_note',
                activeElapsedMs: 5000,
                queuedNoteIds: <int>[2],
              ),
            ),
          ),
        ],
        startInGrid: true,
      );

      final scrollView = tester.widget<CustomScrollView>(
        find.byType(CustomScrollView),
      );
      expect(scrollView.cacheExtent, 180);

      await cleanupNotesScreen(tester);
    });

    testWidgets('compact phone grid uses two columns with taller spacing',
        (tester) async {
      for (var index = 0; index < 6; index++) {
        await repository.addNote('Phone grid note $index', 'Body $index');
      }

      await pumpNotesScreen(
        tester,
        size: const Size(360, 800),
        startInGrid: true,
      );

      final sliverGrid = tester.widget<SliverGrid>(find.byType(SliverGrid));
      final delegate = sliverGrid.gridDelegate
          as SliverGridDelegateWithFixedCrossAxisCount;

      expect(delegate.crossAxisCount, 2);
      expect(delegate.mainAxisSpacing, 16);
      expect(delegate.crossAxisSpacing, 16);
      expect(delegate.mainAxisExtent, 300);

      await cleanupNotesScreen(tester);
    });

    testWidgets('tablet grid caps at three columns before desktop widths',
        (tester) async {
      for (var index = 0; index < 9; index++) {
        await repository.addNote('Tablet grid note $index', 'Body $index');
      }

      await pumpNotesScreen(
        tester,
        size: const Size(1024, 900),
        startInGrid: true,
      );

      final sliverGrid = tester.widget<SliverGrid>(find.byType(SliverGrid));
      final delegate = sliverGrid.gridDelegate
          as SliverGridDelegateWithFixedCrossAxisCount;

      expect(delegate.crossAxisCount, 3);
      expect(delegate.mainAxisSpacing, 18);
      expect(delegate.crossAxisSpacing, 18);
      expect(delegate.mainAxisExtent, 310);

      await cleanupNotesScreen(tester);
    });

    testWidgets('large desktop-width grid caps at four columns', (tester) async {
      for (var index = 0; index < 12; index++) {
        await repository.addNote('Desktop grid note $index', 'Body $index');
      }

      await pumpNotesScreen(
        tester,
        size: const Size(1366, 1024),
        startInGrid: true,
      );

      final sliverGrid = tester.widget<SliverGrid>(find.byType(SliverGrid));
      final delegate = sliverGrid.gridDelegate
          as SliverGridDelegateWithFixedCrossAxisCount;

      expect(delegate.crossAxisCount, 4);
      expect(delegate.mainAxisSpacing, 18);
      expect(delegate.crossAxisSpacing, 18);

      await cleanupNotesScreen(tester);
    });

    testWidgets('label default color applies when note has no manual color',
        (tester) async {
      final noteId = await repository.addNote('Work note', 'Alpha');
      await repository.setLabelsOnNote(noteId, const <String>{'Work'});
      await repository.setLabelDefaultColor('Work', 3);

      await pumpNotesScreen(tester);
      await pumpTestFrames(tester);

      final card = tester.widget<NoteCard>(find.byType(NoteCard).first);
      expect(card.colorIndex, 3);

      await cleanupNotesScreen(tester);
    });

    testWidgets('manual note color overrides the label default color',
        (tester) async {
      final noteId = await repository.addNote(
        'Urgent note',
        'Alpha',
        colorIndex: 6,
      );
      await repository.setLabelsOnNote(noteId, const <String>{'Work'});
      await repository.setLabelDefaultColor('Work', 2);

      await pumpNotesScreen(tester);

      final card = tester.widget<NoteCard>(find.byType(NoteCard).first);
      expect(card.colorIndex, 6);

      await cleanupNotesScreen(tester);
    });

    testWidgets('notes screen builds lazily with many notes', (tester) async {
      for (var index = 0; index < 40; index++) {
        await repository.addNote('Note $index', 'Body $index');
      }

      await pumpNotesScreen(tester);

      final visibleCards = tester.widgetList<NoteCard>(find.byType(NoteCard));
      expect(visibleCards.length, lessThan(40));
      expect(find.text('Note 25'), findsNothing);

      await cleanupNotesScreen(tester);
    });

    testWidgets('notes screen expands the watched row page near the bottom',
        (tester) async {
      for (var index = 0; index < 60; index++) {
        await repository.addNote('Paged note $index', 'Body $index');
      }

      await pumpNotesScreen(tester);

      expect(find.text('Paged note 45'), findsNothing);

      for (var attempt = 0;
          attempt < 6 && find.text('Paged note 45').evaluate().isEmpty;
          attempt++) {
        await tester.drag(
          find.byType(CustomScrollView),
          const Offset(0, -600),
        );
        await pumpTestFrames(tester);
      }

      expect(find.text('Paged note 45'), findsOneWidget);

      await cleanupNotesScreen(tester);
    });

    testWidgets('notes search waits for debounce before filtering', (
      tester,
    ) async {
      await repository.addNote('Meeting note', 'Alpha');
      await repository.addNote('Shopping list', 'Beta');

      await pumpNotesScreen(tester);

      expect(find.text('Meeting note'), findsOneWidget);
      expect(find.text('Shopping list'), findsOneWidget);

      await tester.enterText(find.byType(TextField).first, 'Meeting');
      await tester.pump();

      expect(find.text('Meeting note'), findsOneWidget);
      expect(find.text('Shopping list'), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 200));
      await pumpTestFrames(tester);

      expect(find.text('Meeting note'), findsOneWidget);
      expect(find.text('Shopping list'), findsNothing);

      await cleanupNotesScreen(tester);
    });

    testWidgets('notes search loses focus when tapping outside', (
      tester,
    ) async {
      await repository.addNote('Meeting note', 'Alpha');

      await pumpNotesScreen(tester);

      await tester.tap(find.byType(TextField).first);
      await tester.pump();

      final focusedEditableBefore = tester.widget<EditableText>(
        find.byType(EditableText).first,
      );
      expect(focusedEditableBefore.focusNode.hasFocus, isTrue);

      await tester.tapAt(const Offset(8, 8));
      await pumpTestFrames(tester);

      final focusedEditableAfter = tester.widget<EditableText>(
        find.byType(EditableText).first,
      );
      expect(focusedEditableAfter.focusNode.hasFocus, isFalse);

      await cleanupNotesScreen(tester);
    });

    testWidgets(
        'reviewing AI suggestions from notes uses draggable sheet route',
        (tester) async {
      final noteId = await repository.addNote(
        'AI note',
        'Alpha',
        aiStatus: AiNoteStatus.succeeded,
      );

      await pumpNotesScreen(
        tester,
        overrides: [
          pendingSuggestionCountsByNoteProvider.overrideWith(
            (ref) => Stream.value(<int, int>{noteId: 1}),
          ),
          pendingSuggestionCountForVisibleNoteProvider.overrideWith(
            (ref, currentNoteId) => currentNoteId == noteId ? 1 : 0,
          ),
          pendingSuggestionCountStreamProvider.overrideWith(
            (ref, currentNoteId) =>
                Stream.value(currentNoteId == noteId ? 1 : 0),
          ),
        ],
      );
      await pumpTestFrames(tester);

      await tester.longPress(find.text('AI note'));
      await pumpTestFrames(tester);

      await tester.tap(find.text('Review AI suggestions'));
      await pumpTestFrames(tester);

      expect(find.byType(DraggableScrollableSheet), findsOneWidget);

      await cleanupNotesScreen(tester);
    });

    testWidgets('queue activity does not cause repeated visible-note churn',
        (tester) async {
      final noteIds = <int>[];
      for (var index = 0; index < 8; index++) {
        noteIds.add(await repository.addNote('Queue note $index', 'Body $index'));
      }

      final buildCounts = <String, int>{};
      final queueUpdates = StreamController<AiNoteQueueStatus>.broadcast();

      addTearDown(queueUpdates.close);

      Stream<AiNoteQueueStatus> queueStream() async* {
        yield const AiNoteQueueStatus(
          queuedCount: 0,
          activeCount: 0,
          maxQueuedCount: 6,
        );
        yield* queueUpdates.stream;
      }

      if (!cleanupRegistered) {
        cleanupRegistered = true;
        addTearDown(() => cleanupNotesScreen(tester));
      }

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            notesRepositoryProvider.overrideWithValue(repository),
            noteCardNoteStreamProvider.overrideWith(
              (ref, noteId) =>
                  Stream.value(_noteForId(repository.notes, noteId)),
            ),
            noteAttachmentsProvider.overrideWith(
              (ref, noteId) => Stream.value(const <NoteAttachment>[]),
            ),
            noteAttachmentsByNoteProvider.overrideWith(
              (ref) => Stream.value(const <int, List<NoteAttachment>>{}),
            ),
            pendingSuggestionCountsByNoteProvider.overrideWith(
              (ref) => Stream.value(const <int, int>{}),
            ),
            pendingSuggestionCountStreamProvider.overrideWith(
              (ref, noteId) => ref
                  .watch(pendingSuggestionCountsByNoteProvider.stream)
                  .map((counts) => counts[noteId] ?? 0),
            ),
            labelColorDefaultsProvider.overrideWith(
              (ref) => Stream.value(repository.labelColorDefaults),
            ),
            pinnedLabelsProvider.overrideWith(
              (ref) => Stream.value(const <String>[]),
            ),
            notesScreenBuildObserverProvider.overrideWith(
              (ref) => (target) {
                buildCounts[target] = (buildCounts[target] ?? 0) + 1;
              },
            ),
            aiNoteQueueStatusProvider.overrideWith((ref) => queueStream()),
          ],
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: const Scaffold(
              endDrawer: Drawer(),
              body: NotesScreen(),
            ),
          ),
        ),
      );
      await pumpTestFrames(tester);

      buildCounts.clear();
      final activeNoteId = noteIds.last;
      final queuedNoteId = noteIds[noteIds.length - 2];

      queueUpdates.add(
        AiNoteQueueStatus(
          queuedCount: 1,
          activeCount: 1,
          maxQueuedCount: 6,
          activeNoteId: activeNoteId,
          activeStage: 'inference',
          queuedNoteIds: <int>[queuedNoteId],
        ),
      );
      await pumpTestFrames(tester);

      final noteBuilds = Map<String, int>.fromEntries(
        buildCounts.entries.where((entry) => entry.key.startsWith('note:')),
      );

      expect(buildCounts['screen'] ?? 0, lessThanOrEqualTo(1));
      expect(buildCounts['note:$activeNoteId'], greaterThan(0));
      expect(buildCounts['note:$queuedNoteId'], greaterThan(0));
      expect(noteBuilds.keys.length, lessThanOrEqualTo(8));
      expect(noteBuilds.values.every((count) => count == 1), isTrue);

      await cleanupNotesScreen(tester);
    });

    testWidgets(
        'pending suggestion updates surface the review action in note menu',
        (tester) async {
      final noteId = await repository.addNote(
        'Review note',
        'Alpha',
        aiStatus: AiNoteStatus.succeeded,
      );

      final buildCounts = <String, int>{};
      final pendingCountsUpdates = StreamController<Map<int, int>>.broadcast();

      addTearDown(pendingCountsUpdates.close);

      Stream<Map<int, int>> pendingCountsStream() async* {
        yield const <int, int>{};
        yield* pendingCountsUpdates.stream;
      }

      if (!cleanupRegistered) {
        cleanupRegistered = true;
        addTearDown(() => cleanupNotesScreen(tester));
      }

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            notesRepositoryProvider.overrideWithValue(repository),
            noteCardNoteStreamProvider.overrideWith(
              (ref, currentNoteId) =>
                  Stream.value(_noteForId(repository.notes, currentNoteId)),
            ),
            noteAttachmentsProvider.overrideWith(
              (ref, currentNoteId) => Stream.value(const <NoteAttachment>[]),
            ),
            noteAttachmentsByNoteProvider.overrideWith(
              (ref) => Stream.value(const <int, List<NoteAttachment>>{}),
            ),
            pendingSuggestionCountsByNoteProvider.overrideWith(
              (ref) => pendingCountsStream(),
            ),
            pendingSuggestionCountForVisibleNoteProvider.overrideWith(
              (ref, currentNoteId) => ref.watch(
                pendingSuggestionCountsByNoteProvider.select((value) {
                  final counts = value.valueOrNull;
                  return counts?[currentNoteId] ?? 0;
                }),
              ),
            ),
            pendingSuggestionCountStreamProvider.overrideWith(
              (ref, currentNoteId) => pendingCountsStream()
                  .map((counts) => counts[currentNoteId] ?? 0),
            ),
            labelColorDefaultsProvider.overrideWith(
              (ref) => Stream.value(repository.labelColorDefaults),
            ),
            pinnedLabelsProvider.overrideWith(
              (ref) => Stream.value(const <String>[]),
            ),
            notesScreenBuildObserverProvider.overrideWith(
              (ref) => (target) {
                buildCounts[target] = (buildCounts[target] ?? 0) + 1;
              },
            ),
            aiNoteQueueStatusProvider.overrideWith(
              (ref) => Stream.value(
                const AiNoteQueueStatus(
                  queuedCount: 0,
                  activeCount: 0,
                  maxQueuedCount: 6,
                ),
              ),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: const Scaffold(
              endDrawer: Drawer(),
              body: NotesScreen(),
            ),
          ),
        ),
      );
      await pumpTestFrames(tester);

      buildCounts.clear();
      pendingCountsUpdates.add(<int, int>{noteId: 2});
      await pumpTestFrames(tester);
      await pumpTestFrames(tester);

      expect(buildCounts['screen'] ?? 0, 0);
      expect(buildCounts['note:$noteId'] ?? 0, 0);
      expect(buildCounts['note-status:$noteId'], greaterThan(0));
      expect(buildCounts['note-ai:$noteId'] ?? 0, 0);

      await tester.longPress(find.text('Review note'));
      await pumpTestFrames(tester);

      expect(find.text('Review AI suggestions'), findsOneWidget);

      await cleanupNotesScreen(tester);
    });

    testWidgets(
        'pending suggestion updates keep the top-right suggestion badge without adding a bottom review icon',
        (tester) async {
      final noteId = await repository.addNote(
        'Review card note',
        'Alpha',
        aiStatus: AiNoteStatus.processing,
      );

      final pendingCountsUpdates = StreamController<Map<int, int>>.broadcast();

      addTearDown(pendingCountsUpdates.close);

      Stream<Map<int, int>> pendingCountsStream() async* {
        yield const <int, int>{};
        yield* pendingCountsUpdates.stream;
      }

      if (!cleanupRegistered) {
        cleanupRegistered = true;
        addTearDown(() => cleanupNotesScreen(tester));
      }

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            notesRepositoryProvider.overrideWithValue(repository),
            noteCardNoteStreamProvider.overrideWith(
              (ref, currentNoteId) =>
                  Stream.value(_noteForId(repository.notes, currentNoteId)),
            ),
            noteAttachmentsProvider.overrideWith(
              (ref, currentNoteId) => Stream.value(const <NoteAttachment>[]),
            ),
            noteAttachmentsByNoteProvider.overrideWith(
              (ref) => Stream.value(const <int, List<NoteAttachment>>{}),
            ),
            pendingSuggestionCountsByNoteProvider.overrideWith(
              (ref) => pendingCountsStream(),
            ),
            pendingSuggestionCountForVisibleNoteProvider.overrideWith(
              (ref, currentNoteId) => ref.watch(
                pendingSuggestionCountsByNoteProvider.select((value) {
                  final counts = value.valueOrNull;
                  return counts?[currentNoteId] ?? 0;
                }),
              ),
            ),
            pendingSuggestionCountStreamProvider.overrideWith(
              (ref, currentNoteId) => pendingCountsStream()
                  .map((counts) => counts[currentNoteId] ?? 0),
            ),
            labelColorDefaultsProvider.overrideWith(
              (ref) => Stream.value(repository.labelColorDefaults),
            ),
            pinnedLabelsProvider.overrideWith(
              (ref) => Stream.value(const <String>[]),
            ),
            aiNoteQueueStatusProvider.overrideWith(
              (ref) => Stream.value(
                const AiNoteQueueStatus(
                  queuedCount: 0,
                  activeCount: 1,
                  maxQueuedCount: 6,
                  activeNoteId: 1,
                  activeStage: 'extract_actions',
                ),
              ),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: const Scaffold(
              endDrawer: Drawer(),
              body: NotesScreen(),
            ),
          ),
        ),
      );
      await pumpTestFrames(tester);

      expect(find.byTooltip('Review AI suggestions'), findsNothing);
      expect(find.text('2'), findsNothing);

      pendingCountsUpdates.add(<int, int>{noteId: 2});
      await pumpTestFrames(tester);
      await pumpTestFrames(tester);

      expect(find.text('2'), findsOneWidget);
      expect(find.byTooltip('Review AI suggestions'), findsNothing);

      await cleanupNotesScreen(tester);
    });

    testWidgets(
        'ai indicator mode changes rebuild only the note ai control slot when render mode stays stable',
        (tester) async {
      final noteId = await repository.addNote(
        'Indicator note',
        'Alpha',
        aiStatus: AiNoteStatus.processing,
      );
      await repository.addNote(
        'Queued sibling',
        'Beta',
        aiStatus: AiNoteStatus.queued,
      );

      final buildCounts = <String, int>{};
      final queueUpdates = StreamController<AiNoteQueueStatus>.broadcast();

      addTearDown(queueUpdates.close);

      Stream<AiNoteQueueStatus> queueStream() async* {
        yield AiNoteQueueStatus(
          queuedCount: 1,
          activeCount: 1,
          maxQueuedCount: 6,
          activeNoteId: noteId + 1,
          activeStage: 'extract_actions',
          queuedNoteIds: [noteId],
          queuedNoteIdSet: {noteId},
        );
        yield* queueUpdates.stream;
      }

      if (!cleanupRegistered) {
        cleanupRegistered = true;
        addTearDown(() => cleanupNotesScreen(tester));
      }

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            notesRepositoryProvider.overrideWithValue(repository),
            noteCardNoteStreamProvider.overrideWith(
              (ref, currentNoteId) =>
                  Stream.value(_noteForId(repository.notes, currentNoteId)),
            ),
            noteAttachmentsProvider.overrideWith(
              (ref, currentNoteId) => Stream.value(const <NoteAttachment>[]),
            ),
            noteAttachmentsByNoteProvider.overrideWith(
              (ref) => Stream.value(const <int, List<NoteAttachment>>{}),
            ),
            pendingSuggestionCountsByNoteProvider.overrideWith(
              (ref) => Stream.value(const <int, int>{}),
            ),
            pendingSuggestionCountForVisibleNoteProvider.overrideWith(
              (ref, currentNoteId) => 0,
            ),
            pendingSuggestionCountStreamProvider.overrideWith(
              (ref, currentNoteId) => Stream.value(0),
            ),
            labelColorDefaultsProvider.overrideWith(
              (ref) => Stream.value(repository.labelColorDefaults),
            ),
            pinnedLabelsProvider.overrideWith(
              (ref) => Stream.value(const <String>[]),
            ),
            notesScreenBuildObserverProvider.overrideWith(
              (ref) => (target) {
                buildCounts[target] = (buildCounts[target] ?? 0) + 1;
              },
            ),
            aiNoteQueueStatusProvider.overrideWith((ref) => queueStream()),
          ],
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: const Scaffold(
              endDrawer: Drawer(),
              body: NotesScreen(),
            ),
          ),
        ),
      );
      await pumpTestFrames(tester);

      buildCounts.clear();
      queueUpdates.add(
        AiNoteQueueStatus(
          queuedCount: 1,
          activeCount: 1,
          maxQueuedCount: 6,
          activeNoteId: noteId,
          activeStage: 'refine_only',
          queuedNoteIds: [noteId + 1],
          queuedNoteIdSet: {noteId + 1},
        ),
      );
      await pumpTestFrames(tester);
      await pumpTestFrames(tester);

      expect(buildCounts['screen'] ?? 0, 0);
      expect(buildCounts['note:$noteId'] ?? 0, 0);
      expect(buildCounts['note-ai:$noteId'], greaterThan(0));
      expect(buildCounts['note:${noteId + 1}'] ?? 0, 0);

      await cleanupNotesScreen(tester);
    });

    testWidgets(
        'single active note update causes at most one sibling-mode transition for visible notes',
        (tester) async {
      await repository.addNote(
        'Active note',
        'Alpha',
        aiStatus: AiNoteStatus.processing,
      );
      await repository.addNote(
        'Stable note',
        'Beta',
        aiStatus: AiNoteStatus.succeeded,
      );
      await repository.addNote(
        'Stable note 2',
        'Gamma',
        aiStatus: AiNoteStatus.succeeded,
      );

      final buildCounts = <String, int>{};
      final queueUpdates = StreamController<AiNoteQueueStatus>.broadcast();

      addTearDown(queueUpdates.close);

      Stream<AiNoteQueueStatus> queueStream() async* {
        yield const AiNoteQueueStatus(
          queuedCount: 0,
          activeCount: 0,
          maxQueuedCount: 6,
        );
        yield* queueUpdates.stream;
      }

      if (!cleanupRegistered) {
        cleanupRegistered = true;
        addTearDown(() => cleanupNotesScreen(tester));
      }

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            notesRepositoryProvider.overrideWithValue(repository),
            noteCardNoteStreamProvider.overrideWith(
              (ref, noteId) =>
                  Stream.value(_noteForId(repository.notes, noteId)),
            ),
            noteAttachmentsProvider.overrideWith(
              (ref, noteId) => Stream.value(const <NoteAttachment>[]),
            ),
            noteAttachmentsByNoteProvider.overrideWith(
              (ref) => Stream.value(const <int, List<NoteAttachment>>{}),
            ),
            pendingSuggestionCountsByNoteProvider.overrideWith(
              (ref) => Stream.value(const <int, int>{}),
            ),
            pendingSuggestionCountStreamProvider.overrideWith(
              (ref, noteId) => ref
                  .watch(pendingSuggestionCountsByNoteProvider.stream)
                  .map((counts) => counts[noteId] ?? 0),
            ),
            labelColorDefaultsProvider.overrideWith(
              (ref) => Stream.value(repository.labelColorDefaults),
            ),
            pinnedLabelsProvider.overrideWith(
              (ref) => Stream.value(const <String>[]),
            ),
            notesScreenBuildObserverProvider.overrideWith(
              (ref) => (target) {
                buildCounts[target] = (buildCounts[target] ?? 0) + 1;
              },
            ),
            aiNoteQueueStatusProvider.overrideWith((ref) => queueStream()),
          ],
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: const Scaffold(
              endDrawer: Drawer(),
              body: NotesScreen(),
            ),
          ),
        ),
      );
      await pumpTestFrames(tester);

      buildCounts.clear();
      queueUpdates.add(
        const AiNoteQueueStatus(
          queuedCount: 0,
          activeCount: 1,
          maxQueuedCount: 6,
          activeNoteId: 1,
          activeStage: 'refine_only',
        ),
      );
      await pumpTestFrames(tester);

      expect(buildCounts['screen'] ?? 0, lessThanOrEqualTo(1));
      expect(buildCounts['note:1'], greaterThan(0));
      expect(buildCounts['note:2'] ?? 0, lessThanOrEqualTo(1));
      expect(buildCounts['note:3'] ?? 0, lessThanOrEqualTo(1));

      await cleanupNotesScreen(tester);
    });

    testWidgets(
        'notes with explicit color do not rebuild on label default updates',
        (tester) async {
      await repository.addNote(
        'Pinned color note',
        'Alpha',
        tags: '#work,#focus',
        colorIndex: 2,
        aiStatus: AiNoteStatus.succeeded,
      );
      await repository.addNote(
        'Derived color note',
        'Beta',
        tags: '#work,#focus',
        aiStatus: AiNoteStatus.succeeded,
      );

      final buildCounts = <String, int>{};
      final labelDefaultsUpdates =
          StreamController<Map<String, int>>.broadcast();

      addTearDown(labelDefaultsUpdates.close);

      Stream<Map<String, int>> labelDefaultsStream() async* {
        yield repository.labelColorDefaults;
        yield* labelDefaultsUpdates.stream;
      }

      if (!cleanupRegistered) {
        cleanupRegistered = true;
        addTearDown(() => cleanupNotesScreen(tester));
      }

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            notesRepositoryProvider.overrideWithValue(repository),
            noteCardNoteStreamProvider.overrideWith(
              (ref, noteId) =>
                  Stream.value(_noteForId(repository.notes, noteId)),
            ),
            noteAttachmentsProvider.overrideWith(
              (ref, noteId) => Stream.value(const <NoteAttachment>[]),
            ),
            noteAttachmentsByNoteProvider.overrideWith(
              (ref) => Stream.value(const <int, List<NoteAttachment>>{}),
            ),
            pendingSuggestionCountsByNoteProvider.overrideWith(
              (ref) => Stream.value(const <int, int>{}),
            ),
            pendingSuggestionCountStreamProvider.overrideWith(
              (ref, noteId) => ref
                  .watch(pendingSuggestionCountsByNoteProvider.stream)
                  .map((counts) => counts[noteId] ?? 0),
            ),
            labelColorDefaultsProvider.overrideWith(
              (ref) => labelDefaultsStream(),
            ),
            pinnedLabelsProvider.overrideWith(
              (ref) => Stream.value(const <String>[]),
            ),
            notesScreenBuildObserverProvider.overrideWith(
              (ref) => (target) {
                buildCounts[target] = (buildCounts[target] ?? 0) + 1;
              },
            ),
            aiNoteQueueStatusProvider.overrideWith(
              (ref) => Stream.value(
                const AiNoteQueueStatus(
                  queuedCount: 0,
                  activeCount: 0,
                  maxQueuedCount: 6,
                ),
              ),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: const Scaffold(
              endDrawer: Drawer(),
              body: NotesScreen(),
            ),
          ),
        ),
      );
      await pumpTestFrames(tester);

      buildCounts.clear();
      labelDefaultsUpdates.add(const <String, int>{'work': 5});
      await pumpTestFrames(tester);

      expect(buildCounts['note:1'] ?? 0, 0);
      expect(buildCounts['note:2'], greaterThan(0));

      await cleanupNotesScreen(tester);
    });

    testWidgets('only the active note keeps a pulsing AI indicator',
        (tester) async {
      await repository.addNote(
        'Active note',
        'Alpha',
        aiStatus: AiNoteStatus.processing,
      );
      await repository.addNote(
        'Queued note',
        'Beta',
        aiStatus: AiNoteStatus.queued,
      );

      if (!cleanupRegistered) {
        cleanupRegistered = true;
        addTearDown(() => cleanupNotesScreen(tester));
      }

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            notesRepositoryProvider.overrideWithValue(repository),
            noteCardNoteStreamProvider.overrideWith(
              (ref, noteId) =>
                  Stream.value(_noteForId(repository.notes, noteId)),
            ),
            noteAttachmentsProvider.overrideWith(
              (ref, noteId) => Stream.value(const <NoteAttachment>[]),
            ),
            noteAttachmentsByNoteProvider.overrideWith(
              (ref) => Stream.value(const <int, List<NoteAttachment>>{}),
            ),
            pendingSuggestionCountsByNoteProvider.overrideWith(
              (ref) => Stream.value(const <int, int>{}),
            ),
            pendingSuggestionCountStreamProvider.overrideWith(
              (ref, noteId) => ref
                  .watch(pendingSuggestionCountsByNoteProvider.stream)
                  .map((counts) => counts[noteId] ?? 0),
            ),
            labelColorDefaultsProvider.overrideWith(
              (ref) => Stream.value(repository.labelColorDefaults),
            ),
            pinnedLabelsProvider.overrideWith(
              (ref) => Stream.value(const <String>[]),
            ),
            aiNoteQueueStatusProvider.overrideWith(
              (ref) => Stream.value(
                const AiNoteQueueStatus(
                  queuedCount: 1,
                  activeCount: 1,
                  maxQueuedCount: 6,
                  activeNoteId: 1,
                  activeStage: 'refine_only_note',
                  queuedNoteIds: <int>[2],
                ),
              ),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: const Scaffold(
              endDrawer: Drawer(),
              body: NotesScreen(),
            ),
          ),
        ),
      );
      await pumpTestFrames(tester);

      expect(find.byType(SlowPulseIndicator), findsOneWidget);

      await cleanupNotesScreen(tester);
    });

    testWidgets(
        'moderate queue pressure switches visible cards into queueActive mode',
        (tester) async {
      for (var index = 0; index < 4; index++) {
        await repository.addNote(
          'Warm note $index',
          'Body $index',
          aiStatus: index == 0 ? AiNoteStatus.processing : AiNoteStatus.queued,
        );
      }

      if (!cleanupRegistered) {
        cleanupRegistered = true;
        addTearDown(() => cleanupNotesScreen(tester));
      }

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            notesRepositoryProvider.overrideWithValue(repository),
            noteCardNoteStreamProvider.overrideWith(
              (ref, noteId) =>
                  Stream.value(_noteForId(repository.notes, noteId)),
            ),
            noteAttachmentsProvider.overrideWith(
              (ref, noteId) => Stream.value(const <NoteAttachment>[]),
            ),
            noteAttachmentsByNoteProvider.overrideWith(
              (ref) => Stream.value(const <int, List<NoteAttachment>>{}),
            ),
            pendingSuggestionCountsByNoteProvider.overrideWith(
              (ref) => Stream.value(const <int, int>{}),
            ),
            pendingSuggestionCountStreamProvider.overrideWith(
              (ref, noteId) => ref
                  .watch(pendingSuggestionCountsByNoteProvider.stream)
                  .map((counts) => counts[noteId] ?? 0),
            ),
            labelColorDefaultsProvider.overrideWith(
              (ref) => Stream.value(repository.labelColorDefaults),
            ),
            pinnedLabelsProvider.overrideWith(
              (ref) => Stream.value(const <String>[]),
            ),
            aiNoteQueueStatusProvider.overrideWith(
              (ref) => Stream.value(
                const AiNoteQueueStatus(
                  queuedCount: 1,
                  activeCount: 1,
                  maxQueuedCount: 6,
                  activeNoteId: 1,
                  activeStage: 'refine_only_note',
                  activeElapsedMs: 4000,
                  queuedNoteIds: <int>[2],
                  queuedNoteIdSet: <int>{2},
                ),
              ),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: const Scaffold(
              endDrawer: Drawer(),
              body: NotesScreen(),
            ),
          ),
        ),
      );
      await pumpTestFrames(tester);

      final cards = tester.widgetList<NoteCard>(find.byType(NoteCard));
      expect(cards, isNotEmpty);
      for (final card in cards) {
        expect(card.performanceMode, NoteCardPerformanceMode.queueActive);
      }

      await cleanupNotesScreen(tester);
    });

    testWidgets(
        'active queue scrolling keeps involved cards in queueActive instead of scrolling mode',
        (tester) async {
      for (var index = 0; index < 8; index++) {
        await repository.addNote(
          'Queued note $index',
          'Body $index',
          aiStatus: index == 0 ? AiNoteStatus.processing : AiNoteStatus.queued,
        );
      }

      await pumpNotesScreen(
        tester,
        size: const Size(360, 640),
        overrides: [
          aiNoteQueueStatusProvider.overrideWith(
            (ref) => Stream.value(
              const AiNoteQueueStatus(
                queuedCount: 1,
                activeCount: 1,
                maxQueuedCount: 6,
                activeNoteId: 1,
                activeStage: 'refine_only_note',
                activeElapsedMs: 4800,
                queuedNoteIds: <int>[2],
                queuedNoteIdSet: <int>{2},
              ),
            ),
          ),
        ],
      );

      final scrollable = find.byType(CustomScrollView);
      expect(scrollable, findsOneWidget);

      var cards = tester.widgetList<NoteCard>(find.byType(NoteCard)).toList();
      expect(cards, isNotEmpty);
      expect(cards.first.performanceMode, NoteCardPerformanceMode.queueActive);
      expect(cards.elementAt(1).performanceMode,
          NoteCardPerformanceMode.queueActive);

      final gesture = await tester.startGesture(tester.getCenter(scrollable));
      await gesture.moveBy(const Offset(0, -160));
      await tester.pump();

      cards = tester.widgetList<NoteCard>(find.byType(NoteCard)).toList();
      expect(cards, isNotEmpty);
      expect(cards.first.performanceMode, NoteCardPerformanceMode.queueActive);
      expect(cards.elementAt(1).performanceMode,
          NoteCardPerformanceMode.queueActive);
      expect(
        cards.skip(2).every(
              (card) =>
                  card.performanceMode == NoteCardPerformanceMode.queueActive,
            ),
        isTrue,
      );

      await gesture.up();
      await pumpTestFrames(tester);
      await cleanupNotesScreen(tester);
    });

    testWidgets(
        'hot queue pressure switches visible cards into reduced paint mode',
        (tester) async {
      for (var index = 0; index < 4; index++) {
        await repository.addNote(
          'Hot note $index',
          'Body $index',
          aiStatus: index == 0 ? AiNoteStatus.processing : AiNoteStatus.queued,
        );
      }

      if (!cleanupRegistered) {
        cleanupRegistered = true;
        addTearDown(() => cleanupNotesScreen(tester));
      }

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            notesRepositoryProvider.overrideWithValue(repository),
            noteCardNoteStreamProvider.overrideWith(
              (ref, noteId) =>
                  Stream.value(_noteForId(repository.notes, noteId)),
            ),
            noteAttachmentsProvider.overrideWith(
              (ref, noteId) => Stream.value(const <NoteAttachment>[]),
            ),
            noteAttachmentsByNoteProvider.overrideWith(
              (ref) => Stream.value(const <int, List<NoteAttachment>>{}),
            ),
            pendingSuggestionCountsByNoteProvider.overrideWith(
              (ref) => Stream.value(const <int, int>{}),
            ),
            pendingSuggestionCountStreamProvider.overrideWith(
              (ref, noteId) => ref
                  .watch(pendingSuggestionCountsByNoteProvider.stream)
                  .map((counts) => counts[noteId] ?? 0),
            ),
            labelColorDefaultsProvider.overrideWith(
              (ref) => Stream.value(repository.labelColorDefaults),
            ),
            pinnedLabelsProvider.overrideWith(
              (ref) => Stream.value(const <String>[]),
            ),
            aiNoteQueueStatusProvider.overrideWith(
              (ref) => Stream.value(
                const AiNoteQueueStatus(
                  queuedCount: 3,
                  activeCount: 1,
                  maxQueuedCount: 6,
                  activeNoteId: 1,
                  activeStage: 'extract_actions',
                  activeElapsedMs: 18000,
                  queuedNoteIds: <int>[2, 3, 4],
                  queuedNoteIdSet: <int>{2, 3, 4},
                ),
              ),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: const Scaffold(
              endDrawer: Drawer(),
              body: NotesScreen(),
            ),
          ),
        ),
      );
      await pumpTestFrames(tester);

      final cards = tester.widgetList<NoteCard>(find.byType(NoteCard));
      expect(cards, isNotEmpty);
      expect(
        cards.every(
          (card) => card.performanceMode == NoteCardPerformanceMode.queueHot,
        ),
        isTrue,
      );

      await cleanupNotesScreen(tester);
    });

    testWidgets(
        'single long-running active note stays in queueActive mode instead of queueHot',
        (tester) async {
      for (var index = 0; index < 4; index++) {
        await repository.addNote(
          'Active note $index',
          'Body $index',
          aiStatus: index == 0 ? AiNoteStatus.processing : AiNoteStatus.queued,
        );
      }

      await pumpNotesScreen(
        tester,
        overrides: [
          aiNoteQueueStatusProvider.overrideWith(
            (ref) => Stream.value(
              const AiNoteQueueStatus(
                queuedCount: 0,
                activeCount: 1,
                maxQueuedCount: 6,
                activeNoteId: 1,
                activeStage: 'refine_only_note',
                activeElapsedMs: 18000,
              ),
            ),
          ),
        ],
      );

      final cards = tester.widgetList<NoteCard>(find.byType(NoteCard)).toList();
      expect(cards, isNotEmpty);
      expect(cards.first.performanceMode, NoteCardPerformanceMode.queueActive);
      expect(
        cards.skip(1).every(
              (card) =>
                  card.performanceMode == NoteCardPerformanceMode.queueActive,
            ),
        isTrue,
      );

      await cleanupNotesScreen(tester);
    });

    testWidgets(
        'single active note with light runtime pressure stays in queueActive mode',
        (tester) async {
      for (var index = 0; index < 4; index++) {
        await repository.addNote(
          'Pressure note $index',
          'Body $index',
          aiStatus:
              index == 0 ? AiNoteStatus.processing : AiNoteStatus.succeeded,
        );
      }

      await pumpNotesScreen(
        tester,
        overrides: [
          aiNoteQueueStatusProvider.overrideWith(
            (ref) => Stream.value(
              const AiNoteQueueStatus(
                queuedCount: 0,
                activeCount: 1,
                maxQueuedCount: 6,
                activeNoteId: 1,
                activeStage: 'refine_only',
                activeElapsedMs: 400,
                runtimePressureLevel: 1,
              ),
            ),
          ),
        ],
      );

      final cards = tester.widgetList<NoteCard>(find.byType(NoteCard)).toList();
      expect(cards, isNotEmpty);
      expect(cards.first.performanceMode, NoteCardPerformanceMode.queueActive);
      expect(
        cards.skip(1).every(
              (card) =>
                  card.performanceMode == NoteCardPerformanceMode.queueActive,
            ),
        isTrue,
      );

      await cleanupNotesScreen(tester);
    });

    testWidgets(
        'scroll diagnostics capture frame timing and queue state during a scroll window',
        (tester) async {
      for (var index = 0; index < 24; index++) {
        await repository.addNote(
          'Scroll note $index',
          'Body $index',
          aiStatus: index == 0 ? AiNoteStatus.processing : AiNoteStatus.queued,
        );
      }

      final diagnostics = _RecordingDiagnosticsService();
      final frameSampler = _FakeNotesFrameSampler();

      final runtimeDb = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(runtimeDb.close);
      final runtimeRepository = AiRuntimeRepository(runtimeDb);
      await runtimeRepository.ensureBundledModelsSeeded();
      final runtimeManager = AiRuntimeManager(
        repository: runtimeRepository,
        orchestrator: _UiTestRuntimeEngine(),
        managedModelDownloader: _UiTestManagedModelDownloader(),
        nativeRuntimeInfoOverride: const <String, Object?>{
          'supportsLiteRtLmRuntime': true,
        },
        isAndroidRuntimeOverride: true,
      );

      await runtimeManager.withScenarioNoteBackendLock(
        backendType: AiBackendType.androidLiteRtLm,
        reason: 'scenario_run:action_recall_smoke',
        run: () async {
          await pumpNotesScreen(
            tester,
            size: const Size(360, 640),
            overrides: [
              appDiagnosticsServiceProvider.overrideWithValue(diagnostics),
              notesFrameSamplerProvider.overrideWithValue(frameSampler),
              uiPerformanceDiagnosticsEnabledProvider.overrideWithValue(true),
              aiRuntimeManagerProvider.overrideWithValue(runtimeManager),
              aiNoteQueueStatusProvider.overrideWith(
                (ref) => Stream.value(
                  const AiNoteQueueStatus(
                    queuedCount: 2,
                    activeCount: 1,
                    maxQueuedCount: 6,
                    activeNoteId: 1,
                    activeStage: 'refine_only_note',
                    activeElapsedMs: 5200,
                    queuedNoteIds: <int>[2, 3],
                  ),
                ),
              ),
            ],
          );

          final scrollable = find.byType(CustomScrollView);
          expect(scrollable, findsOneWidget);

          final gesture =
              await tester.startGesture(tester.getCenter(scrollable));
          await gesture.moveBy(const Offset(0, -240));
          frameSampler.emit(const <NotesFrameSample>[
            NotesFrameSample(
              buildDuration: Duration(milliseconds: 8),
              rasterDuration: Duration(milliseconds: 6),
              totalSpan: Duration(milliseconds: 15),
            ),
            NotesFrameSample(
              buildDuration: Duration(milliseconds: 12),
              rasterDuration: Duration(milliseconds: 11),
              totalSpan: Duration(milliseconds: 28),
            ),
            NotesFrameSample(
              buildDuration: Duration(milliseconds: 18),
              rasterDuration: Duration(milliseconds: 17),
              totalSpan: Duration(milliseconds: 39),
            ),
          ]);
          await tester.pump();
          await gesture.up();
          await pumpTestFrames(tester);
        },
      );

      final events = diagnostics.recentEvents(
        scope: 'ui.notes',
        event: 'scroll_performance_window',
      );
      expect(events, isNotEmpty);
      final data = events.last.data;
      expect(data['queueDepth'], 3);
      expect(data['activeStage'], 'refine_only_note');
      expect(data['frameSampleCount'], 3);
      expect(data['framesOver16ms'], 2);
      expect(data['framesOver33ms'], 1);
      expect(data['runtimeBusy'], isFalse);
      expect(data['activeInferenceCount'], 0);
      expect(data['activeNoteInferenceCount'], 0);
      expect(data['usingBackgroundEngine'], isFalse);
      expect(data['scenarioRunActive'], isFalse);
      expect(data['scenarioRunId'], isNull);
      expect(data['scenarioMode'], isNull);
      expect(data['parallelSupported'], isFalse);
      expect(data['scenarioRouteLockActive'], isTrue);
      expect(
        data['scenarioRouteLockBackend'],
        AiBackendType.androidLiteRtLm.value,
      );
      expect(data['scrollUpdateCount'], greaterThanOrEqualTo(0));
      expect(data['noteCardBuilds'], greaterThan(0));
      expect(data['uniqueVisibleNotes'], greaterThan(0));

      await cleanupNotesScreen(tester);
    });

    testWidgets(
        'rebuild diagnostics ignore note-only metadata changes when visible rows are unchanged',
        (tester) async {
      final diagnostics = _RecordingDiagnosticsService();
      final noteId = await repository.addNote(
        'Projection note',
        'Alpha',
        aiStatus: AiNoteStatus.succeeded,
      );
      final initialNote = (await repository.getNoteById(noteId))!;
      final notesUpdates = StreamController<List<Note>>.broadcast();
      final queueUpdates = StreamController<AiNoteQueueStatus>.broadcast();

      addTearDown(notesUpdates.close);
      addTearDown(queueUpdates.close);

      Stream<List<Note>> notesStream() async* {
        yield <Note>[initialNote];
        yield* notesUpdates.stream;
      }

      Stream<AiNoteQueueStatus> queueStream() async* {
        yield const AiNoteQueueStatus(
          queuedCount: 0,
          activeCount: 0,
          maxQueuedCount: 6,
        );
        yield* queueUpdates.stream;
      }

      if (!cleanupRegistered) {
        cleanupRegistered = true;
        addTearDown(() => cleanupNotesScreen(tester));
      }

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            notesRepositoryProvider.overrideWithValue(repository),
            visibleNoteRowsProvider.overrideWith(
              (ref, query) => _visibleRowsStream(notesStream(), query),
            ),
            noteCardNoteStreamProvider.overrideWith(
              (ref, noteId) => notesStream().map(
                (notes) => _noteForId(notes, noteId),
              ),
            ),
            noteAttachmentsProvider.overrideWith(
              (ref, noteId) => Stream.value(const <NoteAttachment>[]),
            ),
            noteAttachmentsByNoteProvider.overrideWith(
              (ref) => Stream.value(const <int, List<NoteAttachment>>{}),
            ),
            pendingSuggestionCountsByNoteProvider.overrideWith(
              (ref) => Stream.value(const <int, int>{}),
            ),
            pendingSuggestionCountStreamProvider.overrideWith(
              (ref, noteId) => ref
                  .watch(pendingSuggestionCountsByNoteProvider.stream)
                  .map((counts) => counts[noteId] ?? 0),
            ),
            labelColorDefaultsProvider.overrideWith(
              (ref) => Stream.value(repository.labelColorDefaults),
            ),
            pinnedLabelsProvider.overrideWith(
              (ref) => Stream.value(const <String>[]),
            ),
            appDiagnosticsServiceProvider.overrideWithValue(diagnostics),
            uiPerformanceDiagnosticsEnabledProvider.overrideWithValue(true),
            aiNoteQueueStatusProvider.overrideWith((ref) => queueStream()),
          ],
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: const Scaffold(
              endDrawer: Drawer(),
              body: NotesScreen(),
            ),
          ),
        ),
      );
      await pumpTestFrames(tester);

      diagnostics.events.clear();
      queueUpdates.add(
        const AiNoteQueueStatus(
          queuedCount: 0,
          activeCount: 1,
          maxQueuedCount: 6,
          activeNoteId: 999,
          activeStage: 'refine_only',
        ),
      );
      await pumpTestFrames(tester);

      notesUpdates.add(<Note>[
        initialNote.copyWith(
          aiDecisionReason: const Value('background bookkeeping changed'),
        ),
      ]);
      await pumpTestFrames(tester);

      queueUpdates.add(
        const AiNoteQueueStatus(
          queuedCount: 0,
          activeCount: 0,
          maxQueuedCount: 6,
        ),
      );
      await pumpTestFrames(tester);

      final events = diagnostics.recentEvents(
        scope: 'ui.notes',
        event: 'rebuild_pressure_window',
      );
      expect(
        events.every(
          (record) =>
              record.data['changedProjectionNoteCount'] == 0 &&
              record.data['orderedIdEmissionCount'] == 0,
        ),
        isTrue,
      );

      await cleanupNotesScreen(tester);
    });

    testWidgets(
        'single note content updates do not rebuild sibling visible cards',
        (tester) async {
      final firstId = await repository.addNote(
        'First note',
        'Alpha',
        aiStatus: AiNoteStatus.processing,
      );
      final secondId = await repository.addNote(
        'Second note',
        'Beta',
        aiStatus: AiNoteStatus.succeeded,
      );
      final thirdId = await repository.addNote(
        'Third note',
        'Gamma',
        aiStatus: AiNoteStatus.succeeded,
      );

      final firstNote = (await repository.getNoteById(firstId))!;
      final secondNote = (await repository.getNoteById(secondId))!;
      final thirdNote = (await repository.getNoteById(thirdId))!;
      final notesUpdates = StreamController<List<Note>>.broadcast();
      final buildCounts = <String, int>{};

      addTearDown(notesUpdates.close);

      Stream<List<Note>> notesStream() async* {
        yield <Note>[firstNote, secondNote, thirdNote];
        yield* notesUpdates.stream;
      }

      if (!cleanupRegistered) {
        cleanupRegistered = true;
        addTearDown(() => cleanupNotesScreen(tester));
      }

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            notesRepositoryProvider.overrideWithValue(repository),
            visibleNoteRowsProvider.overrideWith(
              (ref, query) => _visibleRowsStream(
                notesStream(),
                NotesListQuery(
                  sortMode: NotesSortMode.manual,
                  searchQuery: query.searchQuery,
                  selectedLabel: query.selectedLabel,
                  pageSize: query.pageSize,
                ),
              ),
            ),
            noteCardNoteStreamProvider.overrideWith(
              (ref, noteId) => notesStream().map(
                (notes) => _noteForId(notes, noteId),
              ),
            ),
            noteAttachmentsProvider.overrideWith(
              (ref, noteId) => Stream.value(const <NoteAttachment>[]),
            ),
            noteAttachmentsByNoteProvider.overrideWith(
              (ref) => Stream.value(const <int, List<NoteAttachment>>{}),
            ),
            pendingSuggestionCountsByNoteProvider.overrideWith(
              (ref) => Stream.value(const <int, int>{}),
            ),
            pendingSuggestionCountStreamProvider.overrideWith(
              (ref, noteId) => ref
                  .watch(pendingSuggestionCountsByNoteProvider.stream)
                  .map((counts) => counts[noteId] ?? 0),
            ),
            labelColorDefaultsProvider.overrideWith(
              (ref) => Stream.value(repository.labelColorDefaults),
            ),
            pinnedLabelsProvider.overrideWith(
              (ref) => Stream.value(const <String>[]),
            ),
            notesScreenBuildObserverProvider.overrideWith(
              (ref) => (target) {
                buildCounts[target] = (buildCounts[target] ?? 0) + 1;
              },
            ),
            aiNoteQueueStatusProvider.overrideWith(
              (ref) => Stream.value(
                const AiNoteQueueStatus(
                  queuedCount: 0,
                  activeCount: 1,
                  maxQueuedCount: 6,
                  activeNoteId: 1,
                  activeStage: 'refine_only',
                ),
              ),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: const Scaffold(
              endDrawer: Drawer(),
              body: NotesScreen(),
            ),
          ),
        ),
      );
      await pumpTestFrames(tester);

      buildCounts.clear();
      notesUpdates.add(<Note>[
        firstNote.copyWith(
          refinedText: const Value('Alpha refined'),
          updatedAt: DateTime(2026, 4, 15, 12, 30),
        ),
        secondNote,
        thirdNote,
      ]);
      await pumpTestFrames(tester);

      expect(buildCounts['screen'] ?? 0, 0);
      expect(buildCounts['note:$firstId'], greaterThan(0));
      expect(buildCounts['note:$secondId'] ?? 0, 0);
      expect(buildCounts['note:$thirdId'] ?? 0, 0);

      await cleanupNotesScreen(tester);
    });

    testWidgets('visible row snapshot renders before live note stream emits',
        (tester) async {
      final noteId = await repository.addNote(
        'Snapshot title',
        'Snapshot body',
        refinedText: 'Snapshot refined',
        tags: 'Work,Deep',
        aiStatus: AiNoteStatus.processing,
        colorIndex: 2,
        isChecklist: true,
      );
      final initialNote = (await repository.getNoteById(noteId))!;
      final noteUpdates = StreamController<Note?>.broadcast();

      addTearDown(noteUpdates.close);

      Stream<Note?> noteStream() async* {
        yield null;
        yield* noteUpdates.stream;
      }

      if (!cleanupRegistered) {
        cleanupRegistered = true;
        addTearDown(() => cleanupNotesScreen(tester));
      }

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            notesRepositoryProvider.overrideWithValue(repository),
            visibleNoteRowsProvider.overrideWith(
              (ref, query) => Stream.value(
                _visibleRowsForQuery(<Note>[initialNote], query),
              ),
            ),
            noteCardNoteStreamProvider.overrideWith(
              (ref, id) => id == noteId ? noteStream() : Stream.value(null),
            ),
            noteAttachmentsProvider.overrideWith(
              (ref, noteId) => Stream.value(const <NoteAttachment>[]),
            ),
            noteAttachmentsByNoteProvider.overrideWith(
              (ref) => Stream.value(const <int, List<NoteAttachment>>{}),
            ),
            pendingSuggestionCountsByNoteProvider.overrideWith(
              (ref) => Stream.value(const <int, int>{}),
            ),
            pendingSuggestionCountStreamProvider.overrideWith(
              (ref, noteId) => ref
                  .watch(pendingSuggestionCountsByNoteProvider.stream)
                  .map((counts) => counts[noteId] ?? 0),
            ),
            labelColorDefaultsProvider.overrideWith(
              (ref) => Stream.value(repository.labelColorDefaults),
            ),
            pinnedLabelsProvider.overrideWith(
              (ref) => Stream.value(const <String>[]),
            ),
            aiNoteQueueStatusProvider.overrideWith(
              (ref) => Stream.value(
                const AiNoteQueueStatus(
                  queuedCount: 0,
                  activeCount: 0,
                  maxQueuedCount: 0,
                ),
              ),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: const Scaffold(
              endDrawer: Drawer(),
              body: NotesScreen(),
            ),
          ),
        ),
      );
      await pumpTestFrames(tester);

      expect(find.text('Snapshot title'), findsOneWidget);
      expect(find.text('Snapshot refined'), findsOneWidget);
      expect(find.byType(NoteCard), findsOneWidget);

      await cleanupNotesScreen(tester);
    });

    testWidgets('live note stream overrides the visible row snapshot',
        (tester) async {
      final noteId = await repository.addNote(
        'Snapshot title',
        'Snapshot body',
        refinedText: 'Snapshot refined',
        aiStatus: AiNoteStatus.processing,
      );
      final initialNote = (await repository.getNoteById(noteId))!;
      final liveNote = initialNote.copyWith(
        title: 'Live title',
        refinedText: const Value('Live refined'),
        aiStatus: AiNoteStatus.succeeded,
      );
      final noteUpdates = StreamController<Note?>.broadcast();

      addTearDown(noteUpdates.close);

      Stream<Note?> noteStream() async* {
        yield null;
        yield* noteUpdates.stream;
      }

      if (!cleanupRegistered) {
        cleanupRegistered = true;
        addTearDown(() => cleanupNotesScreen(tester));
      }

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            notesRepositoryProvider.overrideWithValue(repository),
            visibleNoteRowsProvider.overrideWith(
              (ref, query) => Stream.value(
                _visibleRowsForQuery(<Note>[initialNote], query),
              ),
            ),
            noteCardNoteStreamProvider.overrideWith(
              (ref, id) => id == noteId ? noteStream() : Stream.value(null),
            ),
            noteAttachmentsProvider.overrideWith(
              (ref, noteId) => Stream.value(const <NoteAttachment>[]),
            ),
            noteAttachmentsByNoteProvider.overrideWith(
              (ref) => Stream.value(const <int, List<NoteAttachment>>{}),
            ),
            pendingSuggestionCountsByNoteProvider.overrideWith(
              (ref) => Stream.value(const <int, int>{}),
            ),
            pendingSuggestionCountStreamProvider.overrideWith(
              (ref, noteId) => ref
                  .watch(pendingSuggestionCountsByNoteProvider.stream)
                  .map((counts) => counts[noteId] ?? 0),
            ),
            labelColorDefaultsProvider.overrideWith(
              (ref) => Stream.value(repository.labelColorDefaults),
            ),
            pinnedLabelsProvider.overrideWith(
              (ref) => Stream.value(const <String>[]),
            ),
            aiNoteQueueStatusProvider.overrideWith(
              (ref) => Stream.value(
                const AiNoteQueueStatus(
                  queuedCount: 0,
                  activeCount: 0,
                  maxQueuedCount: 0,
                ),
              ),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: const Scaffold(
              endDrawer: Drawer(),
              body: NotesScreen(),
            ),
          ),
        ),
      );
      await pumpTestFrames(tester);

      expect(find.text('Snapshot title'), findsOneWidget);
      expect(find.text('Snapshot refined'), findsOneWidget);

      noteUpdates.add(liveNote);
      await pumpTestFrames(tester);

      expect(find.text('Live title'), findsOneWidget);
      expect(find.text('Live refined'), findsOneWidget);
      expect(find.text('Snapshot title'), findsNothing);
      expect(find.text('Snapshot refined'), findsNothing);

      await cleanupNotesScreen(tester);
    });

    testWidgets(
        'non-visible note content updates do not rebuild the visible notes surface',
        (tester) async {
      final visibleId = await repository.addNote(
        'Visible alpha note',
        'Alpha body',
        aiStatus: AiNoteStatus.succeeded,
      );
      final hiddenId = await repository.addNote(
        'Hidden beta note',
        'Beta body',
        aiStatus: AiNoteStatus.succeeded,
      );

      final visibleNote = (await repository.getNoteById(visibleId))!;
      final hiddenNote = (await repository.getNoteById(hiddenId))!;
      final notesUpdates = StreamController<List<Note>>.broadcast();
      final buildCounts = <String, int>{};
      final container = ProviderContainer(
        overrides: [
          notesRepositoryProvider.overrideWithValue(repository),
          visibleNoteRowsProvider.overrideWith(
            (ref, query) => (() async* {
              yield _visibleRowsForQuery(
                  <Note>[visibleNote, hiddenNote], query);
              await for (final notes in notesUpdates.stream) {
                yield _visibleRowsForQuery(notes, query);
              }
            })()
                .distinct(
              (previous, next) => _visibleRowListsEqualForSortMode(
                previous,
                next,
                query.sortMode,
              ),
            ),
          ),
          noteCardNoteStreamProvider.overrideWith(
            (ref, noteId) => (() async* {
              yield _noteForId(<Note>[visibleNote, hiddenNote], noteId);
              yield* notesUpdates.stream.map(
                (notes) => _noteForId(notes, noteId),
              );
            })(),
          ),
          noteAttachmentsProvider.overrideWith(
            (ref, noteId) => Stream.value(const <NoteAttachment>[]),
          ),
          noteAttachmentsByNoteProvider.overrideWith(
            (ref) => Stream.value(const <int, List<NoteAttachment>>{}),
          ),
          pendingSuggestionCountsByNoteProvider.overrideWith(
            (ref) => Stream.value(const <int, int>{}),
          ),
          pendingSuggestionCountStreamProvider.overrideWith(
            (ref, noteId) => ref
                .watch(pendingSuggestionCountsByNoteProvider.stream)
                .map((counts) => counts[noteId] ?? 0),
          ),
          labelColorDefaultsProvider.overrideWith(
            (ref) => Stream.value(repository.labelColorDefaults),
          ),
          pinnedLabelsProvider.overrideWith(
            (ref) => Stream.value(const <String>[]),
          ),
          notesScreenBuildObserverProvider.overrideWith(
            (ref) => (target) {
              buildCounts[target] = (buildCounts[target] ?? 0) + 1;
            },
          ),
          aiNoteQueueStatusProvider.overrideWith(
            (ref) => Stream.value(
              const AiNoteQueueStatus(
                queuedCount: 0,
                activeCount: 0,
                maxQueuedCount: 0,
              ),
            ),
          ),
        ],
      );
      addTearDown(container.dispose);
      addTearDown(notesUpdates.close);
      container.read(searchQueryProvider.notifier).state = 'alpha';

      if (!cleanupRegistered) {
        cleanupRegistered = true;
        addTearDown(() => cleanupNotesScreen(tester));
      }

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: const Scaffold(
              endDrawer: Drawer(),
              body: NotesScreen(),
            ),
          ),
        ),
      );
      await pumpTestFrames(tester);

      buildCounts.clear();
      notesUpdates.add(<Note>[
        visibleNote,
        hiddenNote.copyWith(
          refinedText: const Value('Beta refined'),
          updatedAt: DateTime(2026, 4, 15, 12, 45),
        ),
      ]);
      await pumpTestFrames(tester);

      expect(buildCounts['screen'] ?? 0, 0);
      expect(buildCounts['note:$visibleId'] ?? 0, 0);
      expect(buildCounts['note:$hiddenId'] ?? 0, 0);

      await cleanupNotesScreen(tester);
    });

    testWidgets('ordinary idle scrolling keeps visible cards in normal mode',
        (tester) async {
      for (var index = 0; index < 4; index++) {
        await repository.addNote('Scroll mode $index', 'Body $index');
      }

      await pumpNotesScreen(
        tester,
        size: const Size(360, 640),
      );

      final scrollable = find.byType(CustomScrollView);
      expect(scrollable, findsOneWidget);

      final beforeScrollCards =
          tester.widgetList<NoteCard>(find.byType(NoteCard));
      expect(beforeScrollCards, isNotEmpty);
      expect(
        beforeScrollCards.every(
          (card) => card.performanceMode == NoteCardPerformanceMode.normal,
        ),
        isTrue,
      );

      final gesture = await tester.startGesture(tester.getCenter(scrollable));
      await gesture.moveBy(const Offset(0, -180));
      await tester.pump();

      final duringScrollCards =
          tester.widgetList<NoteCard>(find.byType(NoteCard));
      expect(duringScrollCards, isNotEmpty);
      expect(
        duringScrollCards.every(
          (card) => card.performanceMode == NoteCardPerformanceMode.normal,
        ),
        isTrue,
      );

      await gesture.up();
      await pumpTestFrames(tester);

      final afterScrollCards =
          tester.widgetList<NoteCard>(find.byType(NoteCard));
      expect(afterScrollCards, isNotEmpty);
      expect(
        afterScrollCards.every(
          (card) => card.performanceMode == NoteCardPerformanceMode.normal,
        ),
        isTrue,
      );

      await cleanupNotesScreen(tester);
    });

    testWidgets(
        'pure scrolling with stable visible rows does not rebuild NotesScreen',
        (tester) async {
      for (var index = 0; index < 12; index++) {
        await repository.addNote('Stable scroll $index', 'Body $index');
      }

      final buildCounts = <String, int>{};

      await pumpNotesScreen(
        tester,
        size: const Size(360, 640),
        overrides: [
          notesScreenBuildObserverProvider.overrideWith(
            (ref) => (target) {
              buildCounts[target] = (buildCounts[target] ?? 0) + 1;
            },
          ),
        ],
        startInGrid: true,
      );

      buildCounts.clear();
      final scrollable = find.byType(CustomScrollView);
      expect(scrollable, findsOneWidget);

      final gesture = await tester.startGesture(tester.getCenter(scrollable));
      await gesture.moveBy(const Offset(0, -220));
      await tester.pump();
      await gesture.up();
      await pumpTestFrames(tester);

      expect(buildCounts['screen'] ?? 0, 0);

      await cleanupNotesScreen(tester);
    });
  });
}
