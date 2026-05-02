import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/notes_repository.dart';
import 'package:mind_flow/l10n/app_localizations.dart';
import 'package:mind_flow/platform/platform_file_picker_service.dart';
import 'package:mind_flow/services/backup_service.dart';
import 'package:mind_flow/theme/app_theme.dart';
import 'package:mind_flow/ui/widgets/note_import_dialog.dart';

import '../helpers/overflow_test_guard.dart';

class _FakeBackupService extends BackupService {
  static final AppDatabase _db =
      AppDatabase.forTesting(NativeDatabase.memory());

  _FakeBackupService({
    List<LocalExportedNoteSummary>? exports,
  }) : super(
          db: _db,
          notesRepository: NotesRepository(_db),
        ) {
    this.exports = exports ??
        <LocalExportedNoteSummary>[
          LocalExportedNoteSummary(
            fileName: 'meeting.txt',
            filePath: 'memory://meeting.txt',
            modifiedAt: DateTime(2026, 4, 29, 12, 30),
            sizeBytes: 320,
          ),
        ];
  }

  late final List<LocalExportedNoteSummary> exports;

  String? importedPath;

  @override
  Future<List<LocalExportedNoteSummary>> listExportedNotes() async => exports;

  @override
  Future<NoteImportSummary> importNotesFromExportFile(String filePath) async {
    importedPath = filePath;
    return const NoteImportSummary(importedCount: 1);
  }
}

class _FakePlatformFilePickerService extends PlatformFilePickerService {
  const _FakePlatformFilePickerService(this.result);

  final PickedImportFile? result;

  @override
  Future<PickedImportFile?> pickNoteImportFile() async => result;
}

class _DialogLauncher extends StatefulWidget {
  const _DialogLauncher();

  @override
  State<_DialogLauncher> createState() => _DialogLauncherState();
}

class _DialogLauncherState extends State<_DialogLauncher> {
  bool _opened = false;

  @override
  Widget build(BuildContext context) {
    if (!_opened) {
      _opened = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) {
          return;
        }
        showDialog<void>(
          context: context,
          builder: (_) => const NoteImportDialog(),
        );
      });
    }
    return const Scaffold(body: SizedBox.shrink());
  }
}

void main() {
  testWidgets('note import dialog uses two panes on wide tablets', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1366, 1024);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final fakeService = _FakeBackupService(
      exports: <LocalExportedNoteSummary>[
        LocalExportedNoteSummary(
          fileName: 'meeting.txt',
          filePath: 'memory://meeting.txt',
          modifiedAt: DateTime(2026, 4, 29, 12, 30),
          sizeBytes: 320,
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          backupServiceProvider.overrideWithValue(fakeService),
          platformFilePickerServiceProvider.overrideWithValue(
            const _FakePlatformFilePickerService(null),
          ),
          localExportedNotesProvider.overrideWith(
            (ref) async => fakeService.listExportedNotes(),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          home: const _DialogLauncher(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final importButton = tester.getTopLeft(
      find.byIcon(Icons.folder_open_rounded),
    );
    final localFilesTitle = tester.getTopLeft(
      find.text('Recent local note export files'),
    );

    expect(localFilesTitle.dx, greaterThan(importButton.dx + 220));
    expect(localFilesTitle.dy, lessThan(importButton.dy + 120));
  });

  testWidgets('note import dialog lists local exported note files', (
    tester,
  ) async {
    final fakeService = _FakeBackupService();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          backupServiceProvider.overrideWithValue(fakeService),
          platformFilePickerServiceProvider.overrideWithValue(
            const _FakePlatformFilePickerService(null),
          ),
          localExportedNotesProvider.overrideWith(
            (ref) async => fakeService.listExportedNotes(),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          home: const Scaffold(body: NoteImportDialog()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Recent local note export files'), findsOneWidget);
    expect(find.text('meeting.txt'), findsOneWidget);
    expect(find.text('Import file'), findsNWidgets(2));

    await tester.tap(find.text('Import file').last);
    await tester.pumpAndSettle();

    expect(fakeService.importedPath, 'memory://meeting.txt');
  });

  testWidgets('note import dialog imports a picked external file', (
    tester,
  ) async {
    final fakeService = _FakeBackupService();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          backupServiceProvider.overrideWithValue(fakeService),
          platformFilePickerServiceProvider.overrideWithValue(
            const _FakePlatformFilePickerService(
              PickedImportFile(
                path: 'storage://telegram/meeting.json',
                name: 'meeting.json',
                sizeBytes: 512,
              ),
            ),
          ),
          localExportedNotesProvider.overrideWith(
            (ref) async => const <LocalExportedNoteSummary>[],
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          home: const Scaffold(body: NoteImportDialog()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Import file').first);
    await tester.pumpAndSettle();

    expect(find.text('meeting.json'), findsOneWidget);

    await tester.tap(find.text('Import'));
    await tester.pumpAndSettle();

    expect(fakeService.importedPath, 'storage://telegram/meeting.json');
  });

  testWidgets(
    'note import dialog survives compact German width with larger text',
    (tester) async {
      final collector = FlutterErrorCollector()..start();
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final fakeService = _FakeBackupService(
        exports: <LocalExportedNoteSummary>[
          LocalExportedNoteSummary(
            fileName:
                'mindflow-meeting-notes-export-with-a-very-long-name.json',
            filePath:
                'memory://mindflow-meeting-notes-export-with-a-very-long-name.json',
            modifiedAt: DateTime(2026, 4, 29, 12, 30),
            sizeBytes: 320 * 1024,
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            backupServiceProvider.overrideWithValue(fakeService),
            platformFilePickerServiceProvider.overrideWithValue(
              const _FakePlatformFilePickerService(
                PickedImportFile(
                  path: 'storage://downloads/mindflow-super-long-export-name.json',
                  name: 'mindflow-super-long-export-name.json',
                  sizeBytes: 512 * 1024,
                ),
              ),
            ),
            localExportedNotesProvider.overrideWith(
              (ref) async => fakeService.listExportedNotes(),
            ),
          ],
          child: MaterialApp(
            locale: const Locale('de'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            theme: AppTheme.darkTheme,
            builder: (context, child) {
              final mediaQuery = MediaQuery.of(context);
              return MediaQuery(
                data: mediaQuery.copyWith(
                  textScaler: const TextScaler.linear(1.6),
                ),
                child: child!,
              );
            },
            home: const _DialogLauncher(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(NoteImportDialog), findsOneWidget);
      expect(tester.takeException(), isNull);
      collector.expectNoOverflow();
      collector.stop();
    },
  );
}
