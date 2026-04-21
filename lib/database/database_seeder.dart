import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/notes_repository.dart';
import 'package:mind_flow/database/tasks_repository.dart';
import 'package:mind_flow/database/routines_repository.dart';

// Provider to optionally trigger seeding on the first launch or during dev
final databaseSeederProvider = Provider((ref) {
  final db = ref.watch(databaseProvider);
  final notesRepo = ref.watch(notesRepositoryProvider);
  final tasksRepo = ref.watch(tasksRepositoryProvider);
  final routinesRepo = ref.watch(routinesRepositoryProvider);
  return DatabaseSeeder(db, notesRepo, tasksRepo, routinesRepo);
});

class DatabaseSeeder {
  final AppDatabase db;
  final NotesRepository notesRepo;
  final TasksRepository tasksRepo;
  final RoutinesRepository routinesRepo;

  DatabaseSeeder(this.db, this.notesRepo, this.tasksRepo, this.routinesRepo);

  Future<void> seedMockDataIfEmpty() async {
    // Check if db has any notes
    final countNotes = await (db.select(db.notes)..limit(1)).get();
    if (countNotes.isNotEmpty) return; // DB is not empty

    if (kDebugMode) {
      print("Seeding mock data for MindFlow UI Design development...");
    }

    // Seed Notes
    await notesRepo.addNote(
      'Quarterly Growth Strategy',
      'need to focus on high-intent leads from q3. also use new CRM integration to automate follow up. saves a lot of time like 40%',
      refinedText:
          'Prioritize high-intent leads from the Q3 funnel. Automate follow-up sequences using the new CRM integration to reduce manual overhead by 40%.',
      tags: '#work,#strategy',
      aiStatus: 'succeeded',
    );

    await notesRepo.addNote(
      'Creative Direction: Project Neon',
      'let make the typo brutalist and use some liquid motion gradients. should feel industrial but also organic at same time.',
      refinedText:
          'Focus on brutalist typography paired with liquid motion gradients. The aesthetic should feel both industrial and organic.',
      tags: '#Design,#Visuals',
      aiStatus: 'succeeded',
    );

    // Seed Tasks (Due today and tomorrow)
    final today = DateTime.now();

    await tasksRepo.addTask(
      sourceNoteId: null,
      title: 'Review quarterly projections',
      status: 'pending',
      category: 'Work',
      dueAt: DateTime(today.year, today.month, today.day, 9, 30),
    );

    await tasksRepo.addTask(
      sourceNoteId: null,
      title: 'Client Presentation Sync',
      status: 'pending',
      category: 'Work',
      dueAt: DateTime(today.year, today.month, today.day, 14, 0),
    ); // Imagine we UI tag it as "High Priority"

    // Seed Routines (And mock some logs)
    final r1Id = await routinesRepo.addRoutine(
        title: 'Meditation', details: '15 min • 07:30 AM');
    await routinesRepo.addRoutine(
        title: 'Deep Work: Reading', details: '45 min • 08:30 AM');
    await routinesRepo.addRoutine(title: 'Drink Water', details: '2L daily');

    // Add some logs to act as streaks for the UI Prototype (Routine stats show 4/6 completed)
    await routinesRepo.toggleRoutineCompletion(r1Id, today, true);
    // Just completing Meditation for today as an example

    if (kDebugMode) {
      print("Database seeded with sample MindFlow data.");
    }
  }
}
