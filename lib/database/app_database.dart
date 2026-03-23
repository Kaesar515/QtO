import 'dart:io';

import 'package:drift/drift.dart';
import 'package:mind_flow/ai/domain/entities/ai_suggestion_status.dart';
import 'package:drift/native.dart';
import 'package:mind_flow/ai/ai_note_status.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

part 'app_database.g.dart';

@DataClassName('Note')
class Notes extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get title => text().withLength(min: 1, max: 255)();
  TextColumn get originalText => text()();
  TextColumn get refinedText => text().nullable()();
  TextColumn get aiStatus => text().withDefault(const Constant(AiNoteStatus.queued))();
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
}

@DataClassName('NoteAttachment')
class NoteAttachments extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get noteId => integer().references(Notes, #id, onDelete: KeyAction.cascade)();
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
  TextColumn get status => text().withDefault(const Constant('pending'))();
  TextColumn get category => text().nullable()();
  TextColumn get placement =>
      text().withDefault(const Constant('backlog'))();
}

@DataClassName('RoutineItem')
class RoutineItems extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get sourceNoteId => integer().nullable()();
  TextColumn get title => text()();
  TextColumn get details => text().nullable()();
  TextColumn get repeatPattern => text().withDefault(const Constant('daily'))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  BoolColumn get archived => boolean().withDefault(const Constant(false))();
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
  BoolColumn get confirmedToCalendar => boolean().withDefault(const Constant(false))();
}

@DataClassName('AiJob')
class AiJobs extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get noteId =>
      integer().customConstraint('NOT NULL REFERENCES notes(id)')();
  IntColumn get noteRevision => integer()();
  TextColumn get status =>
      text().withDefault(const Constant('queued'))();
  DateTimeColumn get startedAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get finishedAt => dateTime().nullable()();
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
  TextColumn get status =>
      text().withDefault(const Constant('pending'))();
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
  TextColumn get strength =>
      text().withDefault(const Constant('explicit'))();
  TextColumn get surfaceState =>
      text().withDefault(const Constant('inbox'))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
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
    AiChatConversations,
    AiChatMessages,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_openConnection());
  AppDatabase.forTesting(super.executor);

  @override
  int get schemaVersion => 11;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await m.createAll();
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
        },
      );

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
