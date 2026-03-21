import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/notes_repository.dart';
import 'package:mind_flow/theme/app_theme.dart';
import 'package:mind_flow/theme/theme_provider.dart';
import 'package:mind_flow/database/database_seeder.dart';
import 'package:mind_flow/router/app_router.dart';

const _seedMockDataInDebug = bool.fromEnvironment(
  'SEED_MOCK_DATA',
  defaultValue: false,
);

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  final db = AppDatabase();
  final container = ProviderContainer(
    overrides: [
      databaseProvider.overrideWithValue(db),
    ],
  );

  if (_seedMockDataInDebug) {
    await container.read(databaseSeederProvider).seedMockDataIfEmpty();
  }

  runApp(
    UncontrolledProviderScope(
      container: container,
      child: const MindFlowApp(),
    ),
  );
}

class MindFlowApp extends ConsumerWidget {
  const MindFlowApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);

    return MaterialApp.router(
      title: 'MindFlow',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: themeMode,
      routerConfig: appRouter,
    );
  }
}
