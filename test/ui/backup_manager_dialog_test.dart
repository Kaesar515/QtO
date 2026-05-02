import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/notes_repository.dart';
import 'package:mind_flow/l10n/app_localizations.dart';
import 'package:mind_flow/platform/platform_file_picker_service.dart';
import 'package:mind_flow/platform/platform_share_service.dart';
import 'package:mind_flow/services/backup_service.dart';
import 'package:mind_flow/theme/app_theme.dart';
import 'package:mind_flow/ui/widgets/backup_manager_dialog.dart';

import '../helpers/overflow_test_guard.dart';

class _FakeBackupService extends BackupService {
  static final AppDatabase _db =
      AppDatabase.forTesting(NativeDatabase.memory());

  _FakeBackupService({
    List<LocalBackupSummary>? backups,
  }) : super(
          db: _db,
          notesRepository: NotesRepository(_db),
        ) {
    this.backups = backups ??
        <LocalBackupSummary>[
          LocalBackupSummary(
            fileName:
                'mindflow-backup-2026-04-30T19-40-05-201031-with-a-very-long-name.zip',
            filePath:
                'memory://mindflow-backup-2026-04-30T19-40-05-201031-with-a-very-long-name.zip',
            createdAt: DateTime(2026, 4, 30, 19, 40),
            sizeBytes: 3 * 1024 * 1024,
          ),
        ];
  }

  late final List<LocalBackupSummary> backups;

  String? restoredPath;
  String? deletedPath;

  @override
  Future<List<LocalBackupSummary>> listBackups() async => backups;

  @override
  Future<BackupOperationSummary> restoreBackup(String filePath) async {
    restoredPath = filePath;
    return const BackupOperationSummary(
      notes: 1,
      attachments: 0,
      tasks: 1,
      routines: 1,
      aiSuggestions: 0,
    );
  }

  @override
  Future<void> deleteBackup(String filePath) async {
    deletedPath = filePath;
  }
}

class _FakePlatformFilePickerService extends PlatformFilePickerService {
  const _FakePlatformFilePickerService();

  @override
  Future<PickedImportFile?> pickBackupImportFile() async => null;

  @override
  Future<String?> saveFileCopy({
    required String fileName,
    required Uint8List bytes,
    String? dialogTitle,
    List<String>? allowedExtensions,
  }) async {
    return null;
  }
}

class _FakePlatformShareService extends PlatformShareService {
  const _FakePlatformShareService();

  @override
  Future<PlatformShareResult> shareFileDetailed({
    required String filePath,
    String mimeType = 'application/octet-stream',
    String? subject,
    String? text,
    String chooserTitle = 'Share',
  }) async {
    return const PlatformShareResult(
      shared: false,
      reason: 'unsupported_platform',
    );
  }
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
          builder: (_) => const BackupManagerDialog(),
        );
      });
    }
    return const Scaffold(body: SizedBox.shrink());
  }
}

void main() {
  testWidgets('backup manager dialog uses split tablet layout on wide screens', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1366, 1024);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final fakeService = _FakeBackupService();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          backupServiceProvider.overrideWithValue(fakeService),
          localBackupsProvider.overrideWith(
            (ref) async => fakeService.listBackups(),
          ),
          platformFilePickerServiceProvider.overrideWithValue(
            const _FakePlatformFilePickerService(),
          ),
          platformShareServiceProvider.overrideWithValue(
            const _FakePlatformShareService(),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          home: const _DialogLauncher(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final description = tester.getTopLeft(
      find.textContaining('Create a full app backup'),
    );
    final fileName = tester.getTopLeft(
      find.textContaining('mindflow-backup-2026-04-30T19-40-05-201031'),
    );

    expect(fileName.dx, greaterThan(description.dx + 220));
    expect((fileName.dy - description.dy).abs(), lessThan(40));
  });

  testWidgets(
    'backup manager dialog survives compact German width with larger text',
    (tester) async {
      final collector = FlutterErrorCollector()..start();
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final fakeService = _FakeBackupService();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            backupServiceProvider.overrideWithValue(fakeService),
            localBackupsProvider.overrideWith(
              (ref) async => fakeService.listBackups(),
            ),
            platformFilePickerServiceProvider.overrideWithValue(
              const _FakePlatformFilePickerService(),
            ),
            platformShareServiceProvider.overrideWithValue(
              const _FakePlatformShareService(),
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

      expect(find.byType(BackupManagerDialog), findsOneWidget);
      expect(tester.takeException(), isNull);
      collector.expectNoOverflow();
      collector.stop();

      final dialogContext = tester.element(find.byType(BackupManagerDialog));
      final l10n = AppLocalizations.of(dialogContext)!;
      final scrollable = find.byType(Scrollable).first;

      await tester.scrollUntilVisible(
        find.byIcon(Icons.restore_rounded),
        180,
        scrollable: scrollable,
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.restore_rounded).first);
      await tester.pumpAndSettle();
      expect(find.text(l10n.backupManagerRestoreConfirmTitle), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.text(l10n.commonCancel));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.byIcon(Icons.delete_outline_rounded),
        180,
        scrollable: scrollable,
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.delete_outline_rounded).first);
      await tester.pumpAndSettle();
      expect(find.text(l10n.backupManagerDeleteConfirmTitle), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
