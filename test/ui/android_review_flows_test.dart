import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/notes_repository.dart';
import 'package:mind_flow/database/tasks_repository.dart';
import 'package:mind_flow/database/routines_repository.dart';
import 'package:mind_flow/l10n/app_localizations.dart';
import 'package:mind_flow/services/backup_service.dart';
import 'package:mind_flow/ui/screens/tasks_screen.dart';
import 'package:mind_flow/ui/screens/routine_screen.dart';
import 'package:mind_flow/ui/screens/trash_screen.dart';
import 'package:mind_flow/ui/widgets/task_detail_sheet.dart';
import 'package:mind_flow/ui/widgets/routine_editor_dialog.dart';
import 'package:mind_flow/ui/widgets/backup_manager_dialog.dart';

class _FailingBackup extends BackupService {
  _FailingBackup(AppDatabase db)
      : super(db: db, notesRepository: NotesRepository(db));
  @override
  Future<List<LocalBackupSummary>> listBackups() async => [
        LocalBackupSummary(
            fileName: 'bad.zip',
            filePath: 'synthetic.zip',
            createdAt: _created,
            sizeBytes: 12)
      ];
  static final _created = DateTime(2026);
  @override
  Future<BackupOperationSummary> restoreBackup(String filePath) async =>
      throw const FormatException('private path/content should not be shown');
}

void main() {
  late AppDatabase db;
  late ProviderContainer container;
  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    container =
        ProviderContainer(overrides: [databaseProvider.overrideWithValue(db)]);
  });
  tearDown(() async {
    container.dispose();
    await db.close();
  });

  Future<void> pump(WidgetTester tester, Widget child,
      {String locale = 'en'}) async {
    tester.view.physicalSize = const Size(1000, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
            locale: Locale(locale),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            home: Scaffold(body: child))));
    await tester.pumpAndSettle();
  }

  testWidgets(
      'task reminder opens future task despite a retained different date',
      (tester) async {
    final id = await TasksRepository(db)
        .addTask(title: 'Reminder target', dueAt: DateTime(2027, 2, 3));
    container.read(selectedDateProvider.notifier).state = DateTime(2026, 1, 1);
    await pump(tester, TasksScreen(initialTaskId: id, reminderRequest: 'cold'));
    expect(find.byType(TaskDetailSheet), findsOneWidget);
    expect(container.read(selectedDateProvider), DateTime(2027, 2, 3));
    expect(tester.widget<TaskDetailSheet>(find.byType(TaskDetailSheet)).task.id,
        id);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
      'warm task reminder opens target once on an already mounted screen',
      (tester) async {
    final id = await TasksRepository(db)
        .addTask(title: 'Warm target', dueAt: DateTime(2027, 2, 3));
    await pump(tester, const TasksScreen());
    await pump(tester, TasksScreen(initialTaskId: id, reminderRequest: 'warm'));
    expect(find.byType(TaskDetailSheet), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.byType(TaskDetailSheet), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
      'deleted task reminder falls back without opening obsolete details',
      (tester) async {
    final id = await TasksRepository(db).addTask(title: 'Deleted');
    await TasksRepository(db).moveTaskToTrash(id);
    await pump(
        tester, TasksScreen(initialTaskId: id, reminderRequest: 'deleted'));
    expect(find.byType(TaskDetailSheet), findsNothing);
    expect(find.text('This task is no longer available.'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('routine reminder opens the existing target editor',
      (tester) async {
    final id = await RoutinesRepository(db).addRoutine(title: 'Routine target');
    await pump(
        tester, RoutineScreen(initialRoutineId: id, reminderRequest: 'cold'));
    expect(find.byType(RoutineEditorDialog), findsOneWidget);
    expect(
        tester
            .widget<RoutineEditorDialog>(find.byType(RoutineEditorDialog))
            .routine!
            .id,
        id);
    await tester.pumpWidget(const SizedBox());
  });

  for (final locale in ['en', 'de', 'ar', 'ru']) {
    testWidgets('trash removal guidance is localized in $locale',
        (tester) async {
      await pump(tester, const TrashScreen(), locale: locale);
      final expected = {
        'en': 'Notes',
        'de': 'Notizen',
        'ar': 'الملاحظات',
        'ru': 'Заметки'
      }[locale]!;
      expect(find.text(expected), findsOneWidget);
      if (locale != 'en') { expect(find.text('Notes'), findsNothing); }
      expect(tester.takeException(), isNull);
      if (locale == 'ar')
        expect(Directionality.of(tester.element(find.text(expected))),
            TextDirection.rtl);
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('failed restore shows safe localized error and clears busy state',
      (tester) async {
    final fake = _FailingBackup(db);
    container.dispose();
    container = ProviderContainer(overrides: [
      databaseProvider.overrideWithValue(db),
      backupServiceProvider.overrideWithValue(fake),
      localBackupsProvider.overrideWith((ref) => fake.listBackups()),
      localExportedNotesProvider.overrideWith((ref) async => [])
    ]);
    await pump(tester, const BackupManagerDialog(), locale: 'de');
    await tester.tap(find.byIcon(Icons.restore_rounded).first);
    await tester.pumpAndSettle();
    final dialogContext = tester.element(find.byType(BackupManagerDialog));
    final label =
        AppLocalizations.of(dialogContext)!.backupManagerRestoreButton;
    await tester.tap(find.text(label).last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('Der Sicherungsvorgang ist fehlgeschlagen'),
        findsOneWidget);
    expect(find.textContaining('private path/content'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.tap(find.byIcon(Icons.restore_rounded).first);
    await tester.pumpAndSettle();
    expect(
        find.text(AppLocalizations.of(dialogContext)!
            .backupManagerRestoreConfirmTitle),
        findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
