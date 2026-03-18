import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/notes_repository.dart';

final tasksRepositoryProvider = Provider<TasksRepository>((ref) {
  final db = ref.watch(databaseProvider);
  return TasksRepository(db);
});

class TasksRepository {
  final AppDatabase db;
  TasksRepository(this.db);

  Stream<List<Task>> watchAllTasks() {
    return (db.select(db.tasks)..orderBy([(t) => OrderingTerm.asc(t.dueAt)])).watch();
  }

  Stream<List<Task>> watchTasksByDate(DateTime date) {
    // Simple filter for same day - exact implementation depends on how you want to handle dueAt
    final startOfDay = DateTime(date.year, date.month, date.day);
    final endOfDay = startOfDay.add(const Duration(days: 1));
    
    return (db.select(db.tasks)
      ..where((t) => t.dueAt.isBetweenValues(startOfDay, endOfDay))
      ..orderBy([(t) => OrderingTerm.asc(t.dueAt)])).watch();
  }

  Future<int> addTask({
    int? sourceNoteId,
    required String title,
    String? details,
    DateTime? dueAt,
    String status = 'pending',
    String? category,
  }) {
    return db.into(db.tasks).insert(TasksCompanion.insert(
      sourceNoteId: Value(sourceNoteId),
      title: title,
      details: Value(details),
      dueAt: Value(dueAt),
      status: Value(status),
      category: Value(category),
    ));
  }

  Future<Task?> getTaskById(int id) {
    return (db.select(db.tasks)..where((t) => t.id.equals(id))).getSingleOrNull();
  }

  Future<bool> updateTask(Task task) {
    return db.update(db.tasks).replace(task);
  }

  Future<int> deleteTask(int id) {
    return (db.delete(db.tasks)..where((t) => t.id.equals(id))).go();
  }
}
