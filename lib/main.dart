import 'dart:async';
import 'package:mind_flow/app/terms_gate.dart';
import 'dart:io';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mind_flow/ai/application/ai_cooling_status.dart';
import 'package:mind_flow/ai/application/ai_mode_transition_service.dart';
import 'package:mind_flow/app/app_lifecycle_policy.dart';
import 'package:mind_flow/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mind_flow/ai/application/ai_note_processor.dart';
import 'package:mind_flow/ai/application/ai_runtime_manager.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/notes_repository.dart';
import 'package:mind_flow/database/ai_chat_repository.dart';
import 'package:mind_flow/diagnostics/app_diagnostics.dart';
import 'package:mind_flow/diagnostics/ui_diagnostics_context.dart';
import 'package:mind_flow/platform/reminder_notification_service.dart';
import 'package:mind_flow/platform/background_ai_service_bridge.dart';
import 'package:mind_flow/theme/app_theme.dart';
import 'package:mind_flow/theme/theme_provider.dart';
import 'package:mind_flow/database/database_seeder.dart';
import 'package:mind_flow/router/app_router.dart';
import 'package:mind_flow/services/task_day_rollover_service.dart';
import 'package:mind_flow/ui/components/app_top_notification.dart';
import 'package:mind_flow/ui/components/ai_model_install_prompt.dart';
import 'package:mind_flow/ui/state/ai_mode_preferences.dart';
import 'package:mind_flow/ui/state/ai_runtime_localizations.dart';
import 'package:mind_flow/ui/state/ai_thermal_guard_preferences.dart';
import 'package:mind_flow/ui/state/beta_features_preferences.dart';
import 'package:mind_flow/ui/state/locale_preferences.dart';
import 'package:mind_flow/ui/state/stats_preferences.dart';
import 'package:mind_flow/ui/state/voice_privacy_preferences.dart';
import 'package:mind_flow/platform/thermal_guard_service.dart';

const _seedMockDataInDebug = bool.fromEnvironment(
  'SEED_MOCK_DATA',
  defaultValue: false,
);
final String _appProcessSessionId =
    '${DateTime.now().microsecondsSinceEpoch}-$pid';

Map<String, Object?> _buildRuntimeSnapshot(ProviderContainer container) {
  final queueStatus =
      container.read(aiNoteProcessorProvider).currentQueueStatus;
  final runtimeControl =
      container.read(aiRuntimeManagerProvider).currentRuntimeControlStatus;
  return <String, Object?>{
    'queueDepth': queueStatus.queuedCount,
    'activeCount': queueStatus.activeCount,
    'activeNoteId': queueStatus.activeNoteId,
    'queuePaused': queueStatus.isPaused,
    'runtimeCooldownRemainingMs': queueStatus.runtimeCooldownRemainingMs,
    'runtimeResidency': runtimeControl.residency.name,
    'backgroundQueuePaused': runtimeControl.backgroundQueuePaused,
    'runtimeResting': runtimeControl.runtimeResting,
    'runtimeRestReason': runtimeControl.runtimeRestReason,
    'runtimeRestUntil': runtimeControl.runtimeRestUntil?.toIso8601String(),
  };
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final prefs = await SharedPreferences.getInstance();
  if (!hasCurrentTerms(prefs)) {
    runApp(TermsGate(
      preferences: prefs,
      onAccepted: () => _startQtO(prefs),
    ));
    return;
  }
  await _startQtO(prefs);
}

Future<void> _startQtO(SharedPreferences prefs) async {
  final db = AppDatabase();
  final initialThemeMode = themeModeFromPreference(
    prefs.getString(themePreferenceKey),
  );
  final initialLocale = localeFromPreference(
    prefs.getString(appLocalePreferenceKey),
  );
  final initialShowPersonalScore =
      prefs.getBool(showPersonalScorePreferenceKey) ?? false;
  final initialBetaFeaturesEnabled =
      prefs.getBool(betaFeaturesEnabledPreferenceKey) ?? false;
  final initialAiThermalOverrideEnabled =
      prefs.getBool(aiThermalOverrideEnabledPreferenceKey) ?? false;
  final initialAiThermalMessagesEnabled =
      prefs.getBool(aiThermalMessagesEnabledPreferenceKey) ?? true;
  final initialAiEnabled = prefs.getBool(aiEnabledPreferenceKey) ?? true;
  final initialVoiceNetworkFallbackConsent =
      prefs.getBool(voiceNetworkFallbackConsentPreferenceKey) ?? false;
  final container = ProviderContainer(
    overrides: [
      databaseProvider.overrideWithValue(db),
      initialThemeModeProvider.overrideWithValue(initialThemeMode),
      persistThemeModeProvider.overrideWithValue(
        (mode) => prefs.setString(
          themePreferenceKey,
          themeModeToPreference(mode),
        ),
      ),
      initialAppLocaleProvider.overrideWithValue(initialLocale),
      persistAppLocaleProvider.overrideWithValue(
        (locale) => prefs.setString(
          appLocalePreferenceKey,
          localeToPreference(locale),
        ),
      ),
      initialShowPersonalScoreProvider.overrideWithValue(
        initialShowPersonalScore,
      ),
      persistShowPersonalScoreProvider.overrideWithValue(
        (value) => prefs.setBool(showPersonalScorePreferenceKey, value),
      ),
      initialBetaFeaturesEnabledProvider.overrideWithValue(
        initialBetaFeaturesEnabled,
      ),
      persistBetaFeaturesEnabledProvider.overrideWithValue(
        (value) => prefs.setBool(betaFeaturesEnabledPreferenceKey, value),
      ),
      initialVoiceNetworkFallbackConsentProvider.overrideWithValue(
        initialVoiceNetworkFallbackConsent,
      ),
      persistVoiceNetworkFallbackConsentProvider.overrideWithValue(
        (value) async {
          final persisted = await prefs.setBool(
            voiceNetworkFallbackConsentPreferenceKey,
            value,
          );
          if (!persisted) {
            throw StateError('Failed to persist voice privacy preference.');
          }
        },
      ),
      initialAiEnabledProvider.overrideWithValue(initialAiEnabled),
      initialAiModePhaseProvider.overrideWithValue(
        initialAiEnabled ? AiModePhase.enabled : AiModePhase.disabled,
      ),
      persistAiEnabledProvider.overrideWithValue((value) async {
        final persisted = await prefs.setBool(aiEnabledPreferenceKey, value);
        if (!persisted) {
          throw StateError('Failed to persist Local AI preference.');
        }
      }),
      initialAiThermalOverrideEnabledProvider.overrideWithValue(
        initialAiThermalOverrideEnabled,
      ),
      persistAiThermalOverrideEnabledProvider.overrideWithValue(
        (value) => prefs.setBool(aiThermalOverrideEnabledPreferenceKey, value),
      ),
      initialAiThermalMessagesEnabledProvider.overrideWithValue(
        initialAiThermalMessagesEnabled,
      ),
      persistAiThermalMessagesEnabledProvider.overrideWithValue(
        (value) => prefs.setBool(aiThermalMessagesEnabledPreferenceKey, value),
      ),
    ],
  );
  await container.read(aiChatRepositoryProvider).recoverInterruptedReplies();
  final diagnostics = container.read(appDiagnosticsServiceProvider);
  await diagnostics.initialize();
  final thermalSnapshot = await ThermalGuardService().getSnapshot();
  final deviceContext = <String, Object?>{
    'manufacturer': thermalSnapshot.manufacturer,
    'brand': thermalSnapshot.brand,
    'model': thermalSnapshot.model,
    'device': thermalSnapshot.device,
    'product': thermalSnapshot.product,
    'hardware': thermalSnapshot.hardware,
    'supportedAbis': thermalSnapshot.supportedAbis,
    'sdkInt': thermalSnapshot.sdkInt,
    'fingerprint': thermalSnapshot.fingerprint,
    'processId': pid,
    'processSessionId': _appProcessSessionId,
  };
  diagnostics.setDeviceContext(deviceContext);
  await diagnostics.recoverUnfinishedDangerousOperation();
  await diagnostics.recoverPreviousAppSessionSnapshot();
  await diagnostics.logEvent(
    scope: 'app',
    event: 'device_identity',
    data: deviceContext,
  );
  await diagnostics.logEvent(
    scope: 'app',
    event: 'startup',
    data: <String, Object?>{
      'platform': Platform.operatingSystem,
      'osVersion': Platform.operatingSystemVersion,
      'processors': Platform.numberOfProcessors,
      'processId': pid,
      'processSessionId': _appProcessSessionId,
      'runtimeSnapshot': _buildRuntimeSnapshot(container),
      if (diagnostics.lastRecoveredDangerousOperation != null)
        'recoveredDangerousOperation':
            diagnostics.lastRecoveredDangerousOperation!,
      if (diagnostics.lastRecoveredAppSessionSnapshot != null)
        'recoveredPreviousAppSession':
            diagnostics.lastRecoveredAppSessionSnapshot!,
    },
  );
  await diagnostics.recordAppSessionSnapshot(
    phase: 'startup',
    data: <String, Object?>{
      'startupAt': DateTime.now().toIso8601String(),
      ..._buildRuntimeSnapshot(container),
    },
  );

  FlutterError.onError = (FlutterErrorDetails details) {
    FlutterError.presentError(details);
    final view = PlatformDispatcher.instance.views.isEmpty
        ? null
        : PlatformDispatcher.instance.views.first;
    final uiContext = diagnostics.uiContextSnapshot(
      fallbackData: view == null ? null : buildViewDiagnosticsContext(view),
    );
    final errorText = details.exceptionAsString();
    unawaited(
      diagnostics.logError(
        scope: 'flutter',
        event: 'framework_error',
        error: errorText,
        stackTrace: details.stack,
        data: <String, Object?>{
          if (details.library != null) 'library': details.library!,
          if (details.context != null)
            'context': details.context!.toDescription(),
          if (uiContext.isNotEmpty) 'uiContext': uiContext,
          if (errorText.contains('A RenderFlex overflowed'))
            'layoutIssue': 'render_flex_overflow',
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
  StreamSubscription<AiNoteQueueStatus>? _backgroundDrainQueueSubscription;
  StreamSubscription<BackgroundAiServiceAction>?
      _backgroundDrainActionSubscription;
  String? _lastLoggedRoute;
  bool _uiContextCaptureScheduled = false;
  bool _backgroundDrainEntered = false;
  bool _backgroundDrainStartPending = false;
  int _backgroundDrainAttemptGeneration = 0;

  Map<String, Object?> _runtimeSnapshot() {
    final queueStatus = ref.read(aiNoteProcessorProvider).currentQueueStatus;
    final runtimeControl =
        ref.read(aiRuntimeManagerProvider).currentRuntimeControlStatus;
    return <String, Object?>{
      'queueDepth': queueStatus.queuedCount,
      'activeCount': queueStatus.activeCount,
      'activeNoteId': queueStatus.activeNoteId,
      'queuePaused': queueStatus.isPaused,
      'runtimeCooldownRemainingMs': queueStatus.runtimeCooldownRemainingMs,
      'runtimeResidency': runtimeControl.residency.name,
      'backgroundQueuePaused': runtimeControl.backgroundQueuePaused,
      'runtimeResting': runtimeControl.runtimeResting,
      'runtimeRestReason': runtimeControl.runtimeRestReason,
      'runtimeRestUntil': runtimeControl.runtimeRestUntil?.toIso8601String(),
    };
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    appRouter.routerDelegate.addListener(_logCurrentRoute);
    final reminderService = ref.read(reminderNotificationServiceProvider);
    final backgroundDrainBridge = ref.read(backgroundAiServiceBridgeProvider);
    _reminderTapSubscription = reminderService.tapStream.listen((
      payload,
    ) {
      switch (payload.routeType) {
        case 'routine':
          appRouter.go('/routine?routineId=${payload.entityId}&reminder=${DateTime.now().microsecondsSinceEpoch}');
          break;
        case 'task':
        default:
          appRouter.go('/tasks?taskId=${payload.entityId}&reminder=${DateTime.now().microsecondsSinceEpoch}');
          break;
      }
    });
    unawaited(reminderService.initialize());
    _backgroundDrainQueueSubscription =
        ref.read(aiNoteProcessorProvider).watchQueueStatus().listen((status) {
      unawaited(_syncBackgroundDrainNotification(status));
    });
    _backgroundDrainActionSubscription =
        backgroundDrainBridge.actionStream.listen((action) {
      unawaited(_handleBackgroundDrainAction(action));
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _logCurrentRoute();
      unawaited(() async {
        await ref.read(taskDayRolloverServiceProvider).initialize();
        if (!mounted) {
          return;
        }
        if (!ref.read(aiWorkAllowedProvider)) {
          await ref
              .read(aiModeTransitionServiceProvider)
              .reconcileDisabledStartup();
          return;
        }
        await ref.read(backgroundAiServiceBridgeProvider).initialize();
        if (!ref.read(aiWorkAllowedProvider)) {
          return;
        }
        await ref.read(aiRuntimeManagerProvider).initialize();
        if (!ref.read(aiWorkAllowedProvider)) {
          return;
        }
        await ref
            .read(aiNoteProcessorProvider)
            .recoverInterruptedNoteWork(reason: 'app_start');
        if (!mounted || !ref.read(aiWorkAllowedProvider)) {
          return;
        }
        final dialogContext = rootNavigatorKey.currentContext;
        if (dialogContext == null || !dialogContext.mounted) {
          return;
        }
        await promptForAiModelInstallIfNeeded(
          dialogContext,
          ref,
          source: 'app_open',
        );
      }());
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final diagnostics = ref.read(appDiagnosticsServiceProvider);
    final snapshot = <String, Object?>{
      'state': state.name,
      'processId': pid,
      'processSessionId': _appProcessSessionId,
      'lifecycleAt': DateTime.now().toIso8601String(),
      ..._runtimeSnapshot(),
    };
    unawaited(
      diagnostics.logEvent(
        scope: 'app',
        event: 'lifecycle',
        data: snapshot,
      ),
    );
    unawaited(
      diagnostics.recordAppSessionSnapshot(
        phase: 'lifecycle',
        data: <String, Object?>{
          'lastLifecycleState': state.name,
          ...snapshot,
        },
      ),
    );
    if (shouldResetBackgroundDrainForLifecycle(state)) {
      _backgroundDrainAttemptGeneration += 1;
      _backgroundDrainStartPending = false;
      _backgroundDrainEntered = false;
      unawaited(_handleAppResumed());
      return;
    }
    if (shouldEnterBackgroundDrainForLifecycle(
      state,
      alreadyEntered: _backgroundDrainEntered || _backgroundDrainStartPending,
      aiWorkAllowed: ref.read(aiWorkAllowedProvider),
    )) {
      _backgroundDrainStartPending = true;
      final attemptGeneration = ++_backgroundDrainAttemptGeneration;
      unawaited(
        diagnostics.logEvent(
          scope: 'app',
          event: 'background_drain_requested',
          data: <String, Object?>{
            'state': state.name,
            'reason': 'app_${state.name}',
            ..._runtimeSnapshot(),
          },
        ),
      );
      unawaited(
        () async {
          await _enterBackgroundDrainWithConfirmedService(
            reason: 'app_${state.name}',
            attemptGeneration: attemptGeneration,
          );
        }(),
      );
    }
  }

  @override
  void didHaveMemoryPressure() {
    final diagnostics = ref.read(appDiagnosticsServiceProvider);
    const reason = 'app_memory_pressure';
    final snapshot = <String, Object?>{
      'processId': pid,
      'processSessionId': _appProcessSessionId,
      'memoryPressureAt': DateTime.now().toIso8601String(),
      ..._runtimeSnapshot(),
    };
    unawaited(
      diagnostics.logEvent(
        scope: 'app',
        event: 'memory_pressure',
        data: snapshot,
      ),
    );
    unawaited(
      diagnostics.recordAppSessionSnapshot(
        phase: 'memory_pressure',
        data: <String, Object?>{
          'lastLifecycleState': 'memory_pressure',
          ...snapshot,
        },
      ),
    );
    unawaited(
      ref.read(aiNoteProcessorProvider).handleMemoryPressure(
          reason: 'QtO is easing note AI after memory pressure.'),
    );
    unawaited(
      ref.read(aiRuntimeManagerProvider).handleMemoryPressure(reason),
    );
  }

  Future<void> _handleAppResumed() async {
    await ref.read(taskDayRolloverServiceProvider).handleAppResumed();
    final backgroundBridge = ref.read(backgroundAiServiceBridgeProvider);
    if (ref.read(aiWorkAllowedProvider)) {
      await backgroundBridge.stopBackgroundDrainNotification(
        stopReason: 'app_resumed',
      );
    } else {
      await backgroundBridge.clearDisabledStartupNotification();
    }
    if (!ref.read(aiWorkAllowedProvider)) {
      return;
    }
    ref.read(aiRuntimeManagerProvider).recordUserInteraction(
          reason: 'app_resumed',
        );
    if (!ref.read(aiWorkAllowedProvider)) {
      return;
    }
    await ref.read(aiRuntimeManagerProvider).refreshInstalledModelStates();
    if (!ref.read(aiWorkAllowedProvider)) {
      return;
    }
    await ref
        .read(aiNoteProcessorProvider)
        .resumeForegroundProcessing(reason: 'app_resumed');
    if (!ref.read(aiWorkAllowedProvider)) {
      return;
    }
    await _recoverInterruptedAiNotes('app_resumed');
  }

  Future<void> _recoverInterruptedAiNotes(String reason) {
    return ref
        .read(aiNoteProcessorProvider)
        .recoverInterruptedNoteWork(reason: reason);
  }

  @override
  void didChangeMetrics() {
    _scheduleUiContextCapture();
  }

  @override
  void didChangeTextScaleFactor() {
    _scheduleUiContextCapture();
  }

  @override
  void didChangeLocales(List<Locale>? locales) {
    _scheduleUiContextCapture();
  }

  @override
  void dispose() {
    appRouter.routerDelegate.removeListener(_logCurrentRoute);
    WidgetsBinding.instance.removeObserver(this);
    _reminderTapSubscription?.cancel();
    _backgroundDrainQueueSubscription?.cancel();
    _backgroundDrainActionSubscription?.cancel();
    super.dispose();
  }

  void _logCurrentRoute() {
    final location = _resolveCurrentRoute();
    _scheduleUiContextCapture();
    if (location == null || location == _lastLoggedRoute) {
      return;
    }
    _lastLoggedRoute = location;
    ref.read(aiRuntimeManagerProvider).recordUserInteraction(
          reason: 'route_changed:$location',
        );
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

  String? _resolveCurrentRoute() {
    String? location;
    try {
      final dynamic delegate = appRouter.routerDelegate;
      final dynamic configuration = delegate.currentConfiguration;
      final dynamic uri = configuration.uri;
      location = uri?.toString();
    } catch (_) {
      location = null;
    }
    return location;
  }

  void _scheduleUiContextCapture() {
    if (_uiContextCaptureScheduled || !mounted) {
      return;
    }
    _uiContextCaptureScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _uiContextCaptureScheduled = false;
      if (!mounted) {
        return;
      }
      _captureUiContext();
    });
  }

  void _captureUiContext() {
    final mediaQuery = MediaQuery.maybeOf(context);
    if (mediaQuery == null) {
      return;
    }
    ref.read(appDiagnosticsServiceProvider).setUiContext(
          buildUiDiagnosticsContext(
            route: _resolveCurrentRoute() ?? _lastLoggedRoute,
            viewportSize: mediaQuery.size,
            devicePixelRatio: mediaQuery.devicePixelRatio,
            locale: Localizations.maybeLocaleOf(context),
            textScaleFactor: mediaQuery.textScaler.scale(1),
            viewInsets: mediaQuery.viewInsets,
            viewPadding: mediaQuery.viewPadding,
            shellDirection: Directionality.maybeOf(context),
          ),
        );
  }

  Future<void> _syncBackgroundDrainNotification([
    AiNoteQueueStatus? status,
  ]) async {
    final bridge = ref.read(backgroundAiServiceBridgeProvider);
    if (!ref.read(aiWorkAllowedProvider)) {
      await bridge.clearDisabledStartupNotification();
      return;
    }
    final processor = ref.read(aiNoteProcessorProvider);
    final request = resolveBackgroundAiServiceRequest(
      backgroundDrainEntered: _backgroundDrainEntered,
      session: processor.backgroundDrainSession,
      queueStatus: status ?? processor.currentQueueStatus,
    );
    final result = await bridge.syncBackgroundDrainNotification(request);
    if (request != null && !result.confirmed) {
      await ref.read(aiNoteProcessorProvider).failClosedBackgroundDrain(
            reason: 'foreground_service_${result.code}',
          );
      _backgroundDrainStartPending = false;
      await bridge.stopBackgroundDrainNotification(
        stopReason: result.code,
      );
    }
    if (!ref.read(aiWorkAllowedProvider)) {
      await bridge.clearDisabledStartupNotification();
    }
  }

  Future<void> _enterBackgroundDrainWithConfirmedService({
    required String reason,
    required int attemptGeneration,
  }) async {
    final processor = ref.read(aiNoteProcessorProvider);
    final request = buildInitialBackgroundAiServiceRequest(
      reason: reason,
      queueStatus: processor.currentQueueStatus,
    );
    if (request == null) {
      if (attemptGeneration == _backgroundDrainAttemptGeneration) {
        _backgroundDrainStartPending = false;
      }
      return;
    }

    final bridge = ref.read(backgroundAiServiceBridgeProvider);
    final result = await bridge.syncBackgroundDrainNotification(request);
    if (attemptGeneration != _backgroundDrainAttemptGeneration ||
        !_backgroundDrainStartPending) {
      if (result.confirmed) {
        await bridge.stopBackgroundDrainNotification(
          stopReason: 'lifecycle_changed_before_confirmation',
        );
      }
      return;
    }
    _backgroundDrainStartPending = false;
    if (!result.confirmed) {
      _backgroundDrainEntered = true;
      await processor.failClosedBackgroundDrain(
        reason: 'foreground_service_${result.code}',
      );
      await ref.read(appDiagnosticsServiceProvider).logEvent(
        scope: 'app',
        event: 'background_drain_service_refused',
        data: <String, Object?>{
          'code': result.code,
          'operation': result.operation.name,
          ..._runtimeSnapshot(),
        },
      );
      return;
    }

    _backgroundDrainEntered = true;
    final remainingMillis =
        request.deadlineEpochMillis - DateTime.now().millisecondsSinceEpoch;
    await processor.enterBackgroundDrainMode(
      reason: reason,
      maxDuration: Duration(
        milliseconds: remainingMillis.clamp(0, 75000),
      ),
    );
    if (attemptGeneration != _backgroundDrainAttemptGeneration) {
      await processor.resumeForegroundProcessing(
        reason: 'lifecycle_changed_during_background_entry',
      );
      await bridge.stopBackgroundDrainNotification(
        stopReason: 'lifecycle_changed_during_background_entry',
      );
      return;
    }
    await _syncBackgroundDrainNotification();
  }

  Future<void> _handleBackgroundDrainAction(
    BackgroundAiServiceAction action,
  ) async {
    final diagnostics = ref.read(appDiagnosticsServiceProvider);
    await diagnostics.logEvent(
      scope: 'app',
      event: 'background_drain_notification_action',
      data: <String, Object?>{
        'action': action.name,
        ..._runtimeSnapshot(),
      },
    );
    _backgroundDrainEntered = false;
    final backgroundBridge = ref.read(backgroundAiServiceBridgeProvider);
    if (!ref.read(aiWorkAllowedProvider)) {
      await backgroundBridge.clearDisabledStartupNotification();
      return;
    }
    await backgroundBridge.stopBackgroundDrainNotification(
      stopReason: action.name,
    );
    switch (action) {
      case BackgroundAiServiceAction.pause:
        await ref.read(aiNoteProcessorProvider).failClosedBackgroundDrain(
              reason: 'notification_pause',
            );
        await ref.read(setAiRuntimeQueuePausedControlProvider)(true);
        break;
      case BackgroundAiServiceAction.stop:
        await ref.read(aiNoteProcessorProvider).failClosedBackgroundDrain(
              reason: 'notification_stop',
            );
        await ref.read(setAiRuntimeQueuePausedControlProvider)(true);
        await ref.read(unloadAiRuntimeControlProvider)();
        break;
      case BackgroundAiServiceAction.timeout:
        await ref.read(aiNoteProcessorProvider).failClosedBackgroundDrain(
              reason: 'android_short_service_timeout',
            );
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final ref = this.ref;
    final themeMode = ref.watch(themeModeProvider);
    final locale = ref.watch(appLocaleProvider);
    _scheduleUiContextCapture();

    return MaterialApp.router(
      title: 'QtO',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: themeMode,
      themeAnimationDuration: Duration.zero,
      themeAnimationCurve: Curves.linear,
      locale: locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      builder: buildFixedAppShellDirection,
      routerConfig: appRouter,
    );
  }
}

Widget buildFixedAppShellDirection(BuildContext context, Widget? child) {
  return Directionality(
    textDirection: TextDirection.ltr,
    child: _ThermalNotificationListener(
      child: child ?? const SizedBox.shrink(),
    ),
  );
}

class _ThermalNotificationListener extends ConsumerStatefulWidget {
  const _ThermalNotificationListener({required this.child});

  final Widget child;

  @override
  ConsumerState<_ThermalNotificationListener> createState() =>
      _ThermalNotificationListenerState();
}

class _ThermalNotificationListenerState
    extends ConsumerState<_ThermalNotificationListener> {
  @override
  Widget build(BuildContext context) {
    final queueStatus = ref.watch(aiNoteQueueStatusProvider).valueOrNull;
    final workStatus = ref.watch(aiRuntimeWorkStatusProvider).valueOrNull;
    ref.listen(aiCoolingStatusProvider, (previous, next) {
      final messagesEnabled = ref.read(aiThermalMessagesEnabledProvider);
      final overlay = rootNavigatorKey.currentState?.overlay;
      final localizedMessage = localizedAiCoolingMessage(context, next);
      final attempt = evaluateThermalTopMessageAttempt(
        previous,
        next,
        messagesEnabled: messagesEnabled,
        hasOverlay: overlay != null,
        queueStatus: queueStatus,
        workStatus: workStatus,
      );
      final shouldLogAttempt = next.kind == AiCoolingStatusKind.warm ||
          next.kind == AiCoolingStatusKind.hot ||
          next.kind == AiCoolingStatusKind.critical;
      if (shouldLogAttempt) {
        unawaited(
          ref.read(appDiagnosticsServiceProvider).logEvent(
            scope: 'ui',
            event: 'thermal_top_message',
            data: <String, Object?>{
              'attempt': attempt.name,
              'kind': next.kind.name,
              'messagesEnabled': messagesEnabled,
              'hasOverlay': overlay != null,
              'message': localizedMessage,
            },
          ),
        );
      }
      if (attempt != ThermalTopMessageAttemptResult.shown ||
          localizedMessage == null ||
          overlay == null) {
        return;
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) {
          return;
        }
        AppTopNotification.showOnOverlay(
          overlay,
          message: localizedMessage,
          tone: next.kind == AiCoolingStatusKind.critical
              ? AppTopNotificationTone.error
              : AppTopNotificationTone.warning,
          duration: thermalTopMessageDuration(next.kind),
          icon: localizedAiCoolingIcon(next),
        );
      });
    });

    return widget.child;
  }
}
