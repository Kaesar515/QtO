import 'dart:async';
import 'dart:io';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mind_flow/ai/application/ai_note_processor.dart';
import 'package:mind_flow/ai/application/ai_runtime_manager.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/notes_repository.dart';
import 'package:mind_flow/diagnostics/app_diagnostics.dart';
import 'package:mind_flow/platform/reminder_notification_service.dart';
import 'package:mind_flow/theme/app_theme.dart';
import 'package:mind_flow/theme/theme_provider.dart';
import 'package:mind_flow/database/database_seeder.dart';
import 'package:mind_flow/router/app_router.dart';
import 'package:mind_flow/services/task_day_rollover_service.dart';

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
  final diagnostics = container.read(appDiagnosticsServiceProvider);
  await diagnostics.initialize();
  await diagnostics.logEvent(
    scope: 'app',
    event: 'startup',
    data: <String, Object?>{
      'platform': Platform.operatingSystem,
      'osVersion': Platform.operatingSystemVersion,
      'processors': Platform.numberOfProcessors,
    },
  );

  FlutterError.onError = (FlutterErrorDetails details) {
    FlutterError.presentError(details);
    unawaited(
      diagnostics.logError(
        scope: 'flutter',
        event: 'framework_error',
        error: details.exceptionAsString(),
        stackTrace: details.stack,
        data: <String, Object?>{
          if (details.library != null) 'library': details.library!,
          if (details.context != null)
            'context': details.context!.toDescription(),
        },
      ),
    );
  };

  PlatformDispatcher.instance.onError = (Object error, StackTrace stackTrace) {
    unawaited(
      diagnostics.logError(
        scope: 'flutter',
        event: 'platform_error',
        error: error,
        stackTrace: stackTrace,
      ),
    );
    return false;
  };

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

class MindFlowApp extends ConsumerStatefulWidget {
  const MindFlowApp({super.key});

  @override
  ConsumerState<MindFlowApp> createState() => _MindFlowAppState();
}

class _MindFlowAppState extends ConsumerState<MindFlowApp>
    with WidgetsBindingObserver {
  StreamSubscription<Object?>? _reminderTapSubscription;
  String? _lastLoggedRoute;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    appRouter.routerDelegate.addListener(_logCurrentRoute);
    final reminderService = ref.read(reminderNotificationServiceProvider);
    _reminderTapSubscription = reminderService.tapStream.listen((
      payload,
    ) {
      switch (payload.routeType) {
        case 'routine':
          appRouter.go('/routine');
          break;
        case 'task':
        default:
          appRouter.go('/tasks');
          break;
      }
    });
    unawaited(reminderService.initialize());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _logCurrentRoute();
      unawaited(() async {
        await ref.read(taskDayRolloverServiceProvider).initialize();
        await ref.read(aiRuntimeManagerProvider).initialize();
        await ref
            .read(aiNoteProcessorProvider)
            .recoverInterruptedNoteWork(reason: 'app_start');
      }());
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    unawaited(
      ref.read(appDiagnosticsServiceProvider).logEvent(
        scope: 'app',
        event: 'lifecycle',
        data: <String, Object?>{
          'state': state.name,
        },
      ),
    );
    if (state == AppLifecycleState.resumed) {
      unawaited(_handleAppResumed());
      return;
    }
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      unawaited(
        ref.read(aiNoteProcessorProvider).enterBackgroundDrainMode(
              reason: 'app_${state.name}',
            ),
      );
    }
  }

  Future<void> _handleAppResumed() async {
    await ref
        .read(aiNoteProcessorProvider)
        .resumeForegroundProcessing(reason: 'app_resumed');
    await ref.read(taskDayRolloverServiceProvider).handleAppResumed();
    await _recoverInterruptedAiNotes('app_resumed');
  }

  Future<void> _recoverInterruptedAiNotes(String reason) {
    return ref
        .read(aiNoteProcessorProvider)
        .recoverInterruptedNoteWork(reason: reason);
  }

  @override
  void dispose() {
    appRouter.routerDelegate.removeListener(_logCurrentRoute);
    WidgetsBinding.instance.removeObserver(this);
    _reminderTapSubscription?.cancel();
    super.dispose();
  }

  void _logCurrentRoute() {
    String? location;
    try {
      final dynamic delegate = appRouter.routerDelegate;
      final dynamic configuration = delegate.currentConfiguration;
      final dynamic uri = configuration.uri;
      location = uri?.toString();
    } catch (_) {
      location = null;
    }
    if (location == null || location == _lastLoggedRoute) {
      return;
    }
    _lastLoggedRoute = location;
    unawaited(
      ref.read(appDiagnosticsServiceProvider).logEvent(
        scope: 'ui',
        event: 'route_changed',
        data: <String, Object?>{
          'location': location,
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ref = this.ref;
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
