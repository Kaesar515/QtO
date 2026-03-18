import 'dart:io';

import 'package:drift/drift.dart';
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
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  TextColumn get tags => text().nullable()();
  BoolColumn get isPinned => boolean().withDefault(const Constant(false))();
  BoolColumn get isArchived => boolean().withDefault(const Constant(false))();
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
  IntColumn get routineItemId => integer().customConstraint('REFERENCES routine_items(id)')();
  TextColumn get dayKey => text()(); // Format: YYYY-MM-DD
  BoolColumn get completed => boolean().withDefault(const Constant(false))();
  DateTimeColumn get completedAt => dateTime().nullable()();
}

@DataClassName('EventSuggestion')
class EventSuggestions extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get sourceNoteId => integer().customConstraint('REFERENCES notes(id)')();
  TextColumn get title => text()();
  DateTimeColumn get startAt => dateTime().nullable()();
  DateTimeColumn get endAt => dateTime().nullable()();
  BoolColumn get confirmedToCalendar => boolean().withDefault(const Constant(false))();
}

@DriftDatabase(tables: [Notes, Tasks, RoutineItems, RoutineLogs, EventSuggestions])
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_openConnection());
  AppDatabase.forTesting(super.executor);

  @override
  int get schemaVersion => 4;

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
