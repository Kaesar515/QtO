import 'dart:io';

import 'package:drift/drift.dart';
import 'package:mind_flow/ai/domain/entities/ai_suggestion_status.dart';
import 'package:drift/native.dart';
import 'package:mind_flow/ai/ai_note_status.dart';
import 'package:mind_flow/domain/task_priority.dart';
import 'package:mind_flow/database/label_codec.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'labels.dart';
import 'pinned_labels.dart';
part 'app_database.g.dart';

@DataClassName('Note')
class Notes extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get title => text().withLength(min: 1, max: 255)();
  TextColumn get originalText => text()();
  TextColumn get refinedText => text().nullable()();
  TextColumn get aiStatus =>
      text().withDefault(const Constant(AiNoteStatus.queued))();
  TextColumn get aiError => text().nullable()();
  IntColumn get aiRevision => integer().withDefault(const Constant(0))();
  TextColumn get aiPrimaryKind => text().nullable()();
  TextColumn get aiPrimaryCategory => text().nullable()();
  RealColumn get aiConfidence => real().nullable()();
  TextColumn get aiIntentClass => text().nullable()();
  TextColumn get aiDecisionReason => text().nullable()();
  DateTimeColumn get lastAiProcessedAt => dateTime().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  TextColumn get tags => text().nullable()();
  IntColumn get manualOrder => integer().withDefault(const Constant(0))();
  BoolColumn get isPinned => boolean().withDefault(const Constant(false))();
  BoolColumn get isArchived => boolean().withDefault(const Constant(false))();
  DateTimeColumn get trashedAt => dateTime().nullable()();
  IntColumn get colorIndex => integer().nullable()();
  BoolColumn get isChecklist => boolean().withDefault(const Constant(false))();
}

@DataClassName('NoteAttachment')
class NoteAttachments extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get noteId =>
      integer().references(Notes, #id, onDelete: KeyAction.cascade)();
  TextColumn get filePath => text()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

@DataClassName('Task')
class Tasks extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get sourceNoteId => integer().nullable()();
  TextColumn get title => text()();
  TextColumn get details => text().nullable()();
  DateTimeColumn get dueAt => dateTime().nullable()();
  DateTimeColumn get reminderAt => dateTime().nullable()();
  TextColumn get status => text().withDefault(const Constant('pending'))();
  TextColumn get category => text().nullable()();
  TextColumn get placement => text().withDefault(const Constant('backlog'))();
  TextColumn get priority => text().withDefault(const Constant('important'))();
  DateTimeColumn get archivedAt => dateTime().nullable()();
  DateTimeColumn get trashedAt => dateTime().nullable()();
  IntColumn get manualOrder => integer().withDefault(const Constant(0))();
}

@DataClassName('RoutineItem')
class RoutineItems extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get sourceNoteId => integer().nullable()();
  TextColumn get title => text()();
  TextColumn get details => text().nullable()();
  TextColumn get repeatPattern => text().withDefault(const Constant('daily'))();
  TextColumn get repeatDaysCsv => text().nullable()();
  IntColumn get scheduledMinutes => integer().nullable()();
  IntColumn get reminderMinutes => integer().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  IntColumn get manualOrder => integer().withDefault(const Constant(0))();
  BoolColumn get archived => boolean().withDefault(const Constant(false))();
  DateTimeColumn get trashedAt => dateTime().nullable()();
}

@DataClassName('RoutineLog')
class RoutineLogs extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get routineItemId =>
      integer().customConstraint('NOT NULL REFERENCES routine_items(id)')();
  TextColumn get dayKey => text()(); // Format: YYYY-MM-DD
  BoolColumn get completed => boolean().withDefault(const Constant(false))();
  DateTimeColumn get completedAt => dateTime().nullable()();
}

@DataClassName('EventSuggestion')
class EventSuggestions extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get sourceNoteId =>
      integer().customConstraint('NOT NULL REFERENCES notes(id)')();
  TextColumn get title => text()();
  DateTimeColumn get startAt => dateTime().nullable()();
  DateTimeColumn get endAt => dateTime().nullable()();
  BoolColumn get confirmedToCalendar =>
      boolean().withDefault(const Constant(false))();
}

@DataClassName('AiJob')
class AiJobs extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get noteId =>
      integer().customConstraint('NOT NULL REFERENCES notes(id)')();
  IntColumn get noteRevision => integer()();
  TextColumn get status => text().withDefault(const Constant('queued'))();
  DateTimeColumn get startedAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get finishedAt => dateTime().nullable()();
  DateTimeColumn get notifiedAt => dateTime().nullable()();
  TextColumn get errorStage => text().nullable()();
  TextColumn get errorMessage => text().nullable()();
  TextColumn get modelName => text().nullable()();
  TextColumn get promptVersion => text().nullable()();
}

@DataClassName('AiSuggestionEntry')
class AiSuggestions extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get sourceNoteId =>
      integer().customConstraint('NOT NULL REFERENCES notes(id)')();
  IntColumn get noteRevision => integer()();
  TextColumn get kind => text()();
  TextColumn get status => text().withDefault(const Constant('pending'))();
  TextColumn get title => text()();
  TextColumn get details => text().nullable()();
  TextColumn get category => text().nullable()();
  TextColumn get commandIntent => text().nullable()();
  TextColumn get suggestedDestination => text().nullable()();
  DateTimeColumn get dueAt => dateTime().nullable()();
  DateTimeColumn get startAt => dateTime().nullable()();
  DateTimeColumn get endAt => dateTime().nullable()();
  TextColumn get repeatPattern => text().nullable()();
  RealColumn get confidence => real().nullable()();
  TextColumn get extractedText => text().nullable()();
  TextColumn get appliedEntityType => text().nullable()();
  IntColumn get appliedEntityId => integer().nullable()();
  TextColumn get externalRef => text().nullable()();
  TextColumn get metadataJson => text().nullable()();
  TextColumn get strength => text().withDefault(const Constant('explicit'))();
  TextColumn get surfaceState => text().withDefault(const Constant('inbox'))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get trashedAt => dateTime().nullable()();
  BoolColumn get trashedWithSourceNote =>
      boolean().withDefault(const Constant(false))();
}

@DataClassName('AiChatConversation')
class AiChatConversations extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get title => text().withDefault(const Constant('New chat'))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
}

@DataClassName('AiChatMessage')
class AiChatMessages extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get conversationId => integer()
      .customConstraint('NOT NULL REFERENCES ai_chat_conversations(id)')();
  TextColumn get role => text()();
  TextColumn get content => text().named('text')();
  TextColumn get attachmentPath => text().nullable()();
  TextColumn get thinking => text().nullable()();
  TextColumn get status => text().withDefault(const Constant('sent'))();
  TextColumn get error => text().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

@DataClassName('AiManagedModel')
class AiModelLibrary extends Table {
  TextColumn get modelId => text()();
  TextColumn get displayName => text()();
  TextColumn get modelFileName => text()();
  TextColumn get quantization => text()();
  TextColumn get runtimeCompatibilityVersion => text()();
  TextColumn get installSource => text()();
  TextColumn get bundledAssetPath => text().nullable()();
  TextColumn get artifactManifestJson => text()();
  TextColumn get checksum => text().nullable()();
  IntColumn get expectedSizeBytes => integer()();
  TextColumn get installState =>
      text().withDefault(const Constant('not_installed'))();
  BoolColumn get isActive => boolean().withDefault(const Constant(false))();
  BoolColumn get isUserPreferred =>
      boolean().withDefault(const Constant(false))();
  BoolColumn get isPreinstalled =>
      boolean().withDefault(const Constant(false))();
  TextColumn get installedPath => text().nullable()();
  IntColumn get downloadedBytes => integer().nullable()();
  IntColumn get downloadTotalBytes => integer().nullable()();
  IntColumn get downloadTaskId => integer().nullable()();
  TextColumn get downloadStagingPath => text().nullable()();
  TextColumn get downloadStatusDetail => text().nullable()();
  IntColumn get downloadRetryCount => integer().withDefault(const Constant(0))();
  DateTimeColumn get installedAt => dateTime().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column<Object>> get primaryKey => {modelId};
}

@DataClassName('AiRuntimeProfileRecord')
class AiRuntimeProfiles extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get deviceKey => text()();
  TextColumn get modelId => text()();
  TextColumn get appRuntimeVersion => text()();
  TextColumn get osVersion => text()();
  TextColumn get backendType => text()();
  TextColumn get runtimeExecutor => text().nullable()();
  TextColumn get runtimeProfile => text().nullable()();
  TextColumn get requestedRuntimeExecutor => text().nullable()();
  TextColumn get actualRuntimeExecutor => text().nullable()();
  BoolColumn get available => boolean().withDefault(const Constant(false))();
  BoolColumn get compatible => boolean().withDefault(const Constant(false))();
  BoolColumn get successful => boolean().withDefault(const Constant(false))();
  IntColumn get loadMs => integer().withDefault(const Constant(0))();
  IntColumn get promptMs => integer().withDefault(const Constant(0))();
  IntColumn get firstTokenMs => integer().withDefault(const Constant(0))();
  RealColumn get decodeMsPerToken => real().withDefault(const Constant(0))();
  IntColumn get realisticCaseMs => integer().withDefault(const Constant(0))();
  RealColumn get memoryMb => real().withDefault(const Constant(0))();
  RealColumn get stabilityPenalty => real().withDefault(const Constant(0))();
  RealColumn get thermalPenalty => real().withDefault(const Constant(0))();
  RealColumn get score => real().withDefault(const Constant(0))();
  TextColumn get failureReason => text().nullable()();
  DateTimeColumn get lastBenchAt =>
      dateTime().withDefault(currentDateAndTime)();
}

@DataClassName('AiRuntimeSelectionRecord')
class AiRuntimeSelections extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get deviceKey => text()();
  TextColumn get modelId => text()();
  TextColumn get selectedBackend => text()();
  TextColumn get selectedRuntimeExecutor => text().nullable()();
  TextColumn get rankedBackendsJson => text()();
  TextColumn get selectionReason => text()();
  TextColumn get calibrationState =>
      text().withDefault(const Constant('never_run'))();
  TextColumn get calibrationVersion => text()();
  TextColumn get performanceMode =>
      text().withDefault(const Constant('balanced'))();
  TextColumn get manualOverrideBackend => text().nullable()();
  TextColumn get lastFallbackReason => text().nullable()();
  DateTimeColumn get lastBenchAt => dateTime().nullable()();
  DateTimeColumn get lastWarmAt => dateTime().nullable()();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
}

@DataClassName('AiRuntimeEventRecord')
class AiRuntimeEvents extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get deviceKey => text()();
  TextColumn get modelId => text()();
  TextColumn get backendType => text().nullable()();
  TextColumn get eventType => text()();
  TextColumn get details => text()();
  TextColumn get failureReason => text().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

@DriftDatabase(
  tables: [
    Notes,
    NoteAttachments,
    Tasks,
    RoutineItems,
    RoutineLogs,
    EventSuggestions,
    AiJobs,
    AiSuggestions,
    Labels,
    PinnedLabels,
    AiChatConversations,
    AiChatMessages,
    AiModelLibrary,
    AiRuntimeProfiles,
    AiRuntimeSelections,
    AiRuntimeEvents,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_openConnection());
  AppDatabase.forTesting(super.executor);

  @override
  int get schemaVersion => 33;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await m.createAll();
          await _ensureRoutineLogUniqueness();
          await _ensureNotesSurfaceIndexes();
          await _ensureTrashIndexes();
          await _ensureAiRuntimeIndexes();
          await _createCustomTablesIfNeeded();
        },
        onUpgrade: (m, from, to) async {
          if (from < 2) {
            if (!await _hasColumn('notes', 'ai_status')) {
              await m.addColumn(notes, notes.aiStatus);
            }
            if (!await _hasColumn('notes', 'ai_error')) {
              await m.addColumn(notes, notes.aiError);
            }
            if (await _hasColumn('notes', 'ai_status') &&
                await _hasColumn('notes', 'refined_text')) {
              await customStatement('''
                UPDATE notes
                SET ai_status = CASE
                  WHEN refined_text IS NOT NULL AND TRIM(refined_text) != '' THEN '${AiNoteStatus.succeeded}'
                  ELSE '${AiNoteStatus.queued}'
                END
              ''');
            }
          }
          if (from < 3) {
            if (!await _hasTable('tasks')) {
              await m.createTable(tasks);
            }
            if (!await _hasTable('routine_items')) {
              await m.createTable(routineItems);
            }
            if (!await _hasTable('routine_logs')) {
              await m.createTable(routineLogs);
            }
            if (!await _hasTable('event_suggestions')) {
              await m.createTable(eventSuggestions);
            }
          }
          if (from < 4) {
            if (!await _hasColumn('notes', 'is_pinned')) {
              await m.addColumn(notes, notes.isPinned);
            }
            if (!await _hasColumn('notes', 'is_archived')) {
              await m.addColumn(notes, notes.isArchived);
            }
            if (!await _hasColumn('notes', 'updated_at')) {
              await customStatement(
                'ALTER TABLE notes ADD COLUMN updated_at INTEGER NOT NULL DEFAULT 0',
              );
            }
            if (await _hasColumn('notes', 'updated_at') &&
                await _hasColumn('notes', 'created_at')) {
              await customStatement(
                'UPDATE notes SET updated_at = created_at WHERE updated_at IS NULL OR updated_at = 0',
              );
            }
          }
          if (from < 5) {
            if (!await _hasColumn('notes', 'manual_order')) {
              await m.addColumn(notes, notes.manualOrder);
            }

            final orderedRows = await customSelect(
              '''
              SELECT id
              FROM notes
              ORDER BY is_pinned DESC, updated_at DESC, created_at DESC, id DESC
              ''',
            ).get();

            for (var index = 0; index < orderedRows.length; index++) {
              await customStatement(
                'UPDATE notes SET manual_order = ? WHERE id = ?',
                [
                  index,
                  orderedRows[index].read<int>('id'),
                ],
              );
            }
          }
          if (from < 6) {
            if (!await _hasColumn('notes', 'ai_revision')) {
              await m.addColumn(notes, notes.aiRevision);
            }
            if (!await _hasColumn('notes', 'ai_primary_kind')) {
              await m.addColumn(notes, notes.aiPrimaryKind);
            }
            if (!await _hasColumn('notes', 'ai_primary_category')) {
              await m.addColumn(notes, notes.aiPrimaryCategory);
            }
            if (!await _hasColumn('notes', 'ai_confidence')) {
              await m.addColumn(notes, notes.aiConfidence);
            }
            if (!await _hasColumn('notes', 'last_ai_processed_at')) {
              await m.addColumn(notes, notes.lastAiProcessedAt);
            }
            if (!await _hasColumn('tasks', 'placement')) {
              await m.addColumn(tasks, tasks.placement);
            }
            if (!await _hasTable('ai_jobs')) {
              await m.createTable(aiJobs);
            }
            if (!await _hasTable('ai_suggestions')) {
              await m.createTable(aiSuggestions);
            }

            await customStatement(
              'UPDATE notes SET ai_revision = 1 WHERE ai_revision IS NULL OR ai_revision = 0',
            );

            await customStatement(
              '''
              CREATE INDEX IF NOT EXISTS idx_ai_jobs_note_revision
              ON ai_jobs (note_id, note_revision)
              ''',
            );
            await customStatement(
              '''
              CREATE INDEX IF NOT EXISTS idx_ai_suggestions_note_status
              ON ai_suggestions (source_note_id, note_revision, status)
              ''',
            );

            if (await _hasTable('event_suggestions')) {
              final legacyRows = await customSelect(
                '''
                SELECT
                  es.id AS legacy_id,
                  es.source_note_id AS source_note_id,
                  COALESCE(n.ai_revision, 1) AS note_revision,
                  es.title AS title,
                  es.start_at AS start_at,
                  es.end_at AS end_at,
                  es.confirmed_to_calendar AS confirmed_to_calendar
                FROM event_suggestions es
                LEFT JOIN notes n ON n.id = es.source_note_id
                ''',
              ).get();

              for (final row in legacyRows) {
                await into(aiSuggestions).insert(
                  AiSuggestionsCompanion.insert(
                    sourceNoteId: row.read<int>('source_note_id'),
                    noteRevision: row.read<int>('note_revision'),
                    kind: 'event',
                    status: Value(
                      row.read<bool>('confirmed_to_calendar')
                          ? AiSuggestionStatus.applied.value
                          : AiSuggestionStatus.pending.value,
                    ),
                    title: row.read<String>('title'),
                    category: const Value('event'),
                    commandIntent: const Value('add_to_calendar'),
                    suggestedDestination: const Value('calendar'),
                    startAt: Value(row.read<DateTime?>('start_at')),
                    endAt: Value(row.read<DateTime?>('end_at')),
                    extractedText: Value(
                      'Migrated from legacy event_suggestions:${row.read<int>('legacy_id')}',
                    ),
                  ),
                  mode: InsertMode.insertOrIgnore,
                );
              }
            }
          }
          if (from < 7) {
            if (!await _hasColumn('notes', 'ai_intent_class')) {
              await m.addColumn(notes, notes.aiIntentClass);
            }
            if (!await _hasColumn('notes', 'ai_decision_reason')) {
              await m.addColumn(notes, notes.aiDecisionReason);
            }
            if (!await _hasColumn('ai_suggestions', 'strength')) {
              await m.addColumn(aiSuggestions, aiSuggestions.strength);
            }
            if (!await _hasColumn('ai_suggestions', 'surface_state')) {
              await m.addColumn(aiSuggestions, aiSuggestions.surfaceState);
            }

            await customStatement('''
              UPDATE ai_suggestions
              SET strength = COALESCE(NULLIF(TRIM(strength), ''), 'explicit')
            ''');
            await customStatement('''
              UPDATE ai_suggestions
              SET surface_state = COALESCE(NULLIF(TRIM(surface_state), ''), 'inbox')
            ''');

            await customStatement(
              '''
              CREATE INDEX IF NOT EXISTS idx_ai_suggestions_status_surface
              ON ai_suggestions (status, surface_state, created_at)
              ''',
            );
          }
          if (from < 8) {
            if (!await _hasTable('ai_chat_conversations')) {
              await m.createTable(aiChatConversations);
            }
            if (!await _hasTable('ai_chat_messages')) {
              await m.createTable(aiChatMessages);
            }
            await customStatement(
              '''
              CREATE INDEX IF NOT EXISTS idx_ai_chat_messages_conversation_created
              ON ai_chat_messages (conversation_id, created_at)
              ''',
            );
          }
          if (from < 9) {
            if (!await _hasColumn('ai_chat_messages', 'attachment_path')) {
              await m.addColumn(aiChatMessages, aiChatMessages.attachmentPath);
            }
          }
          if (from < 10) {
            if (!await _hasColumn('ai_chat_messages', 'thinking')) {
              await m.addColumn(aiChatMessages, aiChatMessages.thinking);
            }
          }
          if (from < 11) {
            if (!await _hasTable('note_attachments')) {
              await m.createTable(noteAttachments);
            }
            await customStatement(
              '''
              CREATE INDEX IF NOT EXISTS idx_note_attachments_note_created
              ON note_attachments (note_id, created_at)
              ''',
            );
          }
          if (from < 12) {
            if (!await _hasColumn('notes', 'color_index')) {
              await m.addColumn(notes, notes.colorIndex);
            }
          }
          if (from < 13) {
            if (!await _hasTable('pinned_labels')) {
              await m.createTable(pinnedLabels);
            }
          }
          if (from < 14) {
            if (!await _hasColumn('notes', 'is_checklist')) {
              await m.addColumn(notes, notes.isChecklist);
            }
          }
          if (from < 15) {
            if (!await _hasColumn('notes', 'trashed_at')) {
              await m.addColumn(notes, notes.trashedAt);
            }
            if (!await _hasTable('labels')) {
              await m.createTable(labels);
            }
            await _normalizeStoredLabels();
          }
          if (from < 16) {
            if (!await _hasColumn('tasks', 'priority')) {
              await m.addColumn(tasks, tasks.priority);
            }
            if (!await _hasColumn('tasks', 'archived_at')) {
              await m.addColumn(tasks, tasks.archivedAt);
            }
            if (!await _hasColumn('labels', 'default_color_index')) {
              await m.addColumn(labels, labels.defaultColorIndex);
            }

            await customStatement('''
              UPDATE tasks
              SET priority = COALESCE(NULLIF(TRIM(priority), ''), '${TaskPriority.important.value}')
            ''');
          }
          if (from < 17) {
            if (!await _hasColumn('tasks', 'manual_order')) {
              await m.addColumn(tasks, tasks.manualOrder);
            }

            final orderedRows = await customSelect(
              '''
              SELECT id
              FROM tasks
              ORDER BY
                CASE WHEN archived_at IS NULL THEN 0 ELSE 1 END,
                manual_order ASC,
                due_at ASC,
                title COLLATE NOCASE ASC,
                id ASC
              ''',
            ).get();

            for (var index = 0; index < orderedRows.length; index++) {
              await customStatement(
                'UPDATE tasks SET manual_order = ? WHERE id = ?',
                [index, orderedRows[index].read<int>('id')],
              );
            }
          }
          if (from < 18) {
            if (!await _hasColumn('routine_items', 'repeat_days_csv')) {
              await m.addColumn(routineItems, routineItems.repeatDaysCsv);
            }
          }
          if (from < 19) {
            if (!await _hasColumn('ai_jobs', 'notified_at')) {
              await m.addColumn(aiJobs, aiJobs.notifiedAt);
            }
          }
          if (from < 20) {
            if (!await _hasColumn('routine_items', 'manual_order')) {
              await m.addColumn(routineItems, routineItems.manualOrder);
            }

            final orderedRows = await customSelect(
              '''
              SELECT id
              FROM routine_items
              ORDER BY archived ASC, created_at ASC, id ASC
              ''',
            ).get();

            for (var index = 0; index < orderedRows.length; index++) {
              await customStatement(
                'UPDATE routine_items SET manual_order = ? WHERE id = ?',
                [index, orderedRows[index].read<int>('id')],
              );
            }
          }
          if (from < 21) {
            if (!await _hasColumn('tasks', 'reminder_at')) {
              await m.addColumn(tasks, tasks.reminderAt);
            }
            if (!await _hasColumn('routine_items', 'reminder_minutes')) {
              await m.addColumn(routineItems, routineItems.reminderMinutes);
            }
          }
          if (from < 22) {
            if (!await _hasTable('ai_model_library')) {
              await m.createTable(aiModelLibrary);
            }
            if (!await _hasTable('ai_runtime_profiles')) {
              await m.createTable(aiRuntimeProfiles);
            }
            if (!await _hasTable('ai_runtime_selections')) {
              await m.createTable(aiRuntimeSelections);
            }
            if (!await _hasTable('ai_runtime_events')) {
              await m.createTable(aiRuntimeEvents);
            }
            await _ensureAiRuntimeIndexes();
          }
          if (from < 23) {
            await _createCustomTablesIfNeeded();
          }
          if (from < 24) {
            if (!await _hasColumn('routine_items', 'scheduled_minutes')) {
              await m.addColumn(routineItems, routineItems.scheduledMinutes);
            }
          }
          if (from < 25) {
            if (!await _hasColumn(
              'ai_runtime_selections',
              'selected_runtime_executor',
            )) {
              await m.addColumn(
                aiRuntimeSelections,
                aiRuntimeSelections.selectedRuntimeExecutor,
              );
            }
          }
          if (from < 26) {
            if (!await _hasColumn('ai_runtime_profiles', 'runtime_executor')) {
              await m.addColumn(
                aiRuntimeProfiles,
                aiRuntimeProfiles.runtimeExecutor,
              );
            }
            if (!await _hasColumn('ai_runtime_profiles', 'runtime_profile')) {
              await m.addColumn(
                aiRuntimeProfiles,
                aiRuntimeProfiles.runtimeProfile,
              );
            }
            if (!await _hasColumn(
              'ai_runtime_profiles',
              'requested_runtime_executor',
            )) {
              await m.addColumn(
                aiRuntimeProfiles,
                aiRuntimeProfiles.requestedRuntimeExecutor,
              );
            }
            if (!await _hasColumn(
              'ai_runtime_profiles',
              'actual_runtime_executor',
            )) {
              await m.addColumn(
                aiRuntimeProfiles,
                aiRuntimeProfiles.actualRuntimeExecutor,
              );
            }
            await customStatement(
              'DROP INDEX IF EXISTS idx_ai_runtime_profiles_identity',
            );
            await _ensureAiRuntimeIndexes();
          }
          if (from < 27) {
            await _ensureNotesSurfaceIndexes();
          }
          if (from < 28) {
            if (!await _hasColumn('ai_model_library', 'downloaded_bytes')) {
              await m.addColumn(aiModelLibrary, aiModelLibrary.downloadedBytes);
            }
          }
          if (from < 29) {
            if (!await _hasColumn('ai_model_library', 'download_task_id')) {
              await m.addColumn(aiModelLibrary, aiModelLibrary.downloadTaskId);
            }
            if (!await _hasColumn(
                'ai_model_library', 'download_staging_path')) {
              await m.addColumn(
                aiModelLibrary,
                aiModelLibrary.downloadStagingPath,
              );
            }
          }
          if (from < 30) {
            if (!await _hasColumn('ai_model_library', 'download_total_bytes')) {
              await m.addColumn(
                aiModelLibrary,
                aiModelLibrary.downloadTotalBytes as GeneratedColumn<Object>,
              );
            }
            if (!await _hasColumn(
              'ai_model_library',
              'download_status_detail',
            )) {
              await m.addColumn(
                aiModelLibrary,
                aiModelLibrary.downloadStatusDetail as GeneratedColumn<Object>,
              );
            }
          }
          if (from < 31) {
            if (!await _hasColumn('ai_model_library', 'is_user_preferred')) {
              await m.addColumn(
                aiModelLibrary,
                aiModelLibrary.isUserPreferred as GeneratedColumn<Object>,
              );
            }
            if (!await _hasColumn(
              'ai_model_library',
              'download_retry_count',
            )) {
              await m.addColumn(
                aiModelLibrary,
                aiModelLibrary.downloadRetryCount as GeneratedColumn<Object>,
              );
            }
          }
          if (from < 32) {
            if (!await _hasColumn('tasks', 'trashed_at')) {
              await m.addColumn(
                tasks,
                tasks.trashedAt as GeneratedColumn<Object>,
              );
            }
            if (!await _hasColumn('routine_items', 'trashed_at')) {
              await m.addColumn(
                routineItems,
                routineItems.trashedAt as GeneratedColumn<Object>,
              );
            }
            if (!await _hasColumn('ai_suggestions', 'trashed_at')) {
              await m.addColumn(
                aiSuggestions,
                aiSuggestions.trashedAt as GeneratedColumn<Object>,
              );
            }
            if (!await _hasColumn(
              'ai_suggestions',
              'trashed_with_source_note',
            )) {
              await m.addColumn(
                aiSuggestions,
                aiSuggestions.trashedWithSourceNote as GeneratedColumn<Object>,
              );
            }
            await _ensureTrashIndexes();
          }
          if (from < 33) {
            await _createCustomTablesIfNeeded();
            await customStatement('DELETE FROM routine_logs WHERE routine_item_id NOT IN (SELECT id FROM routine_items)');
            await customStatement('DELETE FROM note_attachments WHERE note_id NOT IN (SELECT id FROM notes)');
            await customStatement('DELETE FROM note_editor_states WHERE note_id NOT IN (SELECT id FROM notes)');
            await _ensureRoutineLogUniqueness();
          }
        },
      );

  Future<void> _ensureRoutineLogUniqueness() async {
    // The last persisted toggle is authoritative for old duplicate day rows.
    await customStatement('DELETE FROM routine_logs WHERE id NOT IN '
      '(SELECT MAX(id) FROM routine_logs GROUP BY routine_item_id, day_key)');
    await customStatement('CREATE UNIQUE INDEX IF NOT EXISTS idx_routine_logs_day '
      'ON routine_logs (routine_item_id, day_key)');
  }

  Future<void> _ensureNotesSurfaceIndexes() async {
    await customStatement(
      '''
      CREATE INDEX IF NOT EXISTS idx_notes_active_manual
      ON notes (is_archived, trashed_at, is_pinned, manual_order, id DESC)
      ''',
    );
    await customStatement(
      '''
      CREATE INDEX IF NOT EXISTS idx_notes_active_updated
      ON notes (is_archived, trashed_at, is_pinned, updated_at DESC, id DESC)
      ''',
    );
    await customStatement(
      '''
      CREATE INDEX IF NOT EXISTS idx_notes_active_created
      ON notes (is_archived, trashed_at, is_pinned, created_at DESC, id DESC)
      ''',
    );
  }

  Future<void> _ensureAiRuntimeIndexes() async {
    await customStatement(
      '''
      CREATE UNIQUE INDEX IF NOT EXISTS idx_ai_runtime_profiles_identity
      ON ai_runtime_profiles (
        device_key,
        model_id,
        app_runtime_version,
        os_version,
        backend_type,
        COALESCE(runtime_executor, ''),
        COALESCE(runtime_profile, '')
      )
      ''',
    );
    await customStatement(
      '''
      CREATE UNIQUE INDEX IF NOT EXISTS idx_ai_runtime_selections_identity
      ON ai_runtime_selections (device_key, model_id)
      ''',
    );
    await customStatement(
      '''
      CREATE INDEX IF NOT EXISTS idx_ai_runtime_events_lookup
      ON ai_runtime_events (device_key, model_id, created_at DESC)
      ''',
    );
  }

  Future<void> _ensureTrashIndexes() async {
    await customStatement(
      '''
      CREATE INDEX IF NOT EXISTS idx_tasks_active_order
      ON tasks (archived_at, trashed_at, manual_order, due_at, title)
      ''',
    );
    await customStatement(
      '''
      CREATE INDEX IF NOT EXISTS idx_tasks_trash
      ON tasks (trashed_at DESC, id DESC)
      ''',
    );
    await customStatement(
      '''
      CREATE INDEX IF NOT EXISTS idx_routine_items_active_order
      ON routine_items (archived, trashed_at, manual_order, created_at)
      ''',
    );
    await customStatement(
      '''
      CREATE INDEX IF NOT EXISTS idx_routine_items_trash
      ON routine_items (trashed_at DESC, id DESC)
      ''',
    );
    await customStatement(
      '''
      CREATE INDEX IF NOT EXISTS idx_ai_suggestions_visible_pending
      ON ai_suggestions (status, trashed_at, source_note_id, note_revision)
      ''',
    );
    await customStatement(
      '''
      CREATE INDEX IF NOT EXISTS idx_ai_suggestions_trash
      ON ai_suggestions (trashed_at DESC, trashed_with_source_note, id DESC)
      ''',
    );
  }

  Future<void> _createCustomTablesIfNeeded() async {
    await customStatement('''
      CREATE TABLE IF NOT EXISTS note_editor_states (
        note_id INTEGER NOT NULL PRIMARY KEY REFERENCES notes(id) ON DELETE CASCADE,
        original_body_size TEXT NOT NULL DEFAULT 'normal',
        original_style_ranges_json TEXT,
        original_typing_style_json TEXT,
        refined_body_size TEXT NOT NULL DEFAULT 'normal',
        refined_style_ranges_json TEXT,
        refined_typing_style_json TEXT,
        updated_at INTEGER NOT NULL DEFAULT 0
      )
    ''');
  }

  Future<void> _normalizeStoredLabels() async {
    final allNotes = await select(notes).get();
    for (final note in allNotes) {
      final encoded = encodeStoredLabels(decodeStoredLabels(note.tags));
      if (encoded != note.tags) {
        await (update(notes)..where((t) => t.id.equals(note.id))).write(
          NotesCompanion(
            tags: Value(encoded),
          ),
        );
      }

      for (final label in decodeStoredLabels(encoded)) {
        await into(labels).insert(
          LabelsCompanion.insert(name: label),
          mode: InsertMode.insertOrIgnore,
        );
      }
    }

    if (!await _hasTable('pinned_labels')) {
      return;
    }

    final pinnedRows = await select(pinnedLabels).get();
    for (final pinned in pinnedRows) {
      final normalized = normalizeLabelName(pinned.label);
      await (delete(pinnedLabels)..where((t) => t.label.equals(pinned.label)))
          .go();
      if (normalized == null) {
        continue;
      }
      await into(pinnedLabels).insert(
        PinnedLabelsCompanion.insert(label: normalized),
        mode: InsertMode.insertOrIgnore,
      );
      await into(labels).insert(
        LabelsCompanion.insert(name: normalized),
        mode: InsertMode.insertOrIgnore,
      );
    }
  }

  Future<bool> _hasTable(String tableName) async {
    final result = await customSelect(
      'SELECT name FROM sqlite_master WHERE type = ? AND name = ? LIMIT 1',
      variables: [Variable.withString('table'), Variable.withString(tableName)],
    ).getSingleOrNull();
    return result != null;
  }

  Future<bool> _hasColumn(String tableName, String columnName) async {
    final result = await customSelect('PRAGMA table_info($tableName)').get();
    return result.any((row) => row.read<String>('name') == columnName);
  }
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final dbFolder = await getApplicationDocumentsDirectory();
    final file = File(p.join(dbFolder.path, 'db.sqlite'));
    return NativeDatabase.createInBackground(file);
  });
}
