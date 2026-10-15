import 'package:mind_flow/ui/state/locale_preferences.dart';
import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mind_flow/ai/application/ai_background_drain_session.dart';
import 'package:mind_flow/ai/application/ai_note_processor.dart';

final backgroundAiServiceBridgeProvider =
    Provider<BackgroundAiServiceBridge>((ref) {
  final bridge = BackgroundAiServiceBridge(languageCode: () =>
      (ref.read(appLocaleProvider) ?? PlatformDispatcher.instance.locale).languageCode);
  ref.onDispose(bridge.dispose);
  return bridge;
});

enum BackgroundAiServiceAction { pause, stop, timeout }

enum BackgroundAiServiceOperation { initialize, start, update, stop }

@immutable
class BackgroundAiServiceResult {
  const BackgroundAiServiceResult({
    required this.operation,
    required this.confirmed,
    required this.code,
    this.message,
  });

  const BackgroundAiServiceResult.confirmed(
    this.operation, {
    this.code = 'confirmed',
  })  : confirmed = true,
        message = null;

  final BackgroundAiServiceOperation operation;
  final bool confirmed;
  final String code;
  final String? message;
}

@immutable
class BackgroundAiServiceRequest {
  const BackgroundAiServiceRequest({
    required this.reason,
    required this.maxTotalNotes,
    required this.remainingAdditionalStarts,
    required this.queuedCount,
    required this.activeCount,
    required this.queuePaused,
    required this.deadlineEpochMillis,
    this.activeNoteId,
    this.stopReason,
  });

  final String reason;
  final int maxTotalNotes;
  final int remainingAdditionalStarts;
  final int queuedCount;
  final int activeCount;
  final bool queuePaused;
  final int deadlineEpochMillis;
  final int? activeNoteId;
  final String? stopReason;

  Map<String, Object?> toMap() {
    return <String, Object?>{
      'reason': reason,
      'maxTotalNotes': maxTotalNotes,
      'remainingAdditionalStarts': remainingAdditionalStarts,
      'queuedCount': queuedCount,
      'activeCount': activeCount,
      'queuePaused': queuePaused,
      'deadlineEpochMillis': deadlineEpochMillis,
      'activeNoteId': activeNoteId,
      'stopReason': stopReason,
    };
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is BackgroundAiServiceRequest &&
        other.reason == reason &&
        other.maxTotalNotes == maxTotalNotes &&
        other.remainingAdditionalStarts == remainingAdditionalStarts &&
        other.queuedCount == queuedCount &&
        other.activeCount == activeCount &&
        other.queuePaused == queuePaused &&
        other.deadlineEpochMillis == deadlineEpochMillis &&
        other.activeNoteId == activeNoteId &&
        other.stopReason == stopReason;
  }

  @override
  int get hashCode => Object.hash(
        reason,
        maxTotalNotes,
        remainingAdditionalStarts,
        queuedCount,
        activeCount,
        queuePaused,
        deadlineEpochMillis,
        activeNoteId,
        stopReason,
      );
}

BackgroundAiServiceRequest? buildInitialBackgroundAiServiceRequest({
  required String reason,
  required AiNoteQueueStatus queueStatus,
  DateTime? now,
  int maxTotalNotes = 3,
  Duration maxDuration = const Duration(seconds: 75),
}) {
  final hasActiveWork = queueStatus.activeCount > 0;
  if (!hasActiveWork && queueStatus.queuedCount <= 0) {
    return null;
  }
  final boundedMaxTotalNotes = maxTotalNotes.clamp(0, 3);
  final remainingAdditionalStarts =
      (boundedMaxTotalNotes - (hasActiveWork ? 1 : 0)).clamp(0, 3);
  final startedAt = now ?? DateTime.now();
  return BackgroundAiServiceRequest(
    reason: reason,
    maxTotalNotes: boundedMaxTotalNotes,
    remainingAdditionalStarts: remainingAdditionalStarts,
    queuedCount: queueStatus.queuedCount,
    activeCount: queueStatus.activeCount,
    queuePaused: queueStatus.isPaused,
    activeNoteId: queueStatus.activeNoteId,
    deadlineEpochMillis: startedAt.add(maxDuration).millisecondsSinceEpoch,
  );
}

BackgroundAiServiceRequest? resolveBackgroundAiServiceRequest({
  required bool backgroundDrainEntered,
  required AiBackgroundDrainSession? session,
  required AiNoteQueueStatus queueStatus,
}) {
  if (!backgroundDrainEntered || session == null) {
    return null;
  }
  if (session.stopReason != null) {
    return null;
  }
  final hasActiveWork = queueStatus.activeCount > 0;
  final canContinueQueuedWork =
      queueStatus.queuedCount > 0 && session.stopReason == null;
  if (!hasActiveWork && !canContinueQueuedWork) {
    return null;
  }
  return BackgroundAiServiceRequest(
    reason: session.reason,
    maxTotalNotes: session.maxTotalNotes,
    remainingAdditionalStarts: session.remainingAdditionalStarts,
    queuedCount: queueStatus.queuedCount,
    activeCount: queueStatus.activeCount,
    queuePaused: queueStatus.isPaused,
    deadlineEpochMillis:
        session.startedAt.add(session.maxDuration).millisecondsSinceEpoch,
    activeNoteId: queueStatus.activeNoteId,
    stopReason: session.stopReason,
  );
}

class BackgroundAiServiceBridge {
  BackgroundAiServiceBridge({
    String Function()? languageCode,
    MethodChannel? channel,
    bool? supportsPlatformOverride,
  })  : _languageCode = languageCode ?? (() => 'en'),
        _channel = channel ?? const MethodChannel(_channelName),
        _supportsPlatformOverride = supportsPlatformOverride;

  static const String _channelName = 'mindflow/background_ai_service';

  final String Function() _languageCode;
  final MethodChannel _channel;
  final bool? _supportsPlatformOverride;
  final StreamController<BackgroundAiServiceAction> _actionController =
      StreamController<BackgroundAiServiceAction>.broadcast();

  bool _isInitialized = false;
  bool _notificationVisible = false;
  BackgroundAiServiceRequest? _lastRequest;

  Stream<BackgroundAiServiceAction> get actionStream =>
      _actionController.stream;

  Future<BackgroundAiServiceResult> initialize() async {
    if (_isInitialized) {
      return const BackgroundAiServiceResult.confirmed(
        BackgroundAiServiceOperation.initialize,
      );
    }
    _isInitialized = true;
    if (!_supportsPlatform) {
      return const BackgroundAiServiceResult.confirmed(
        BackgroundAiServiceOperation.initialize,
        code: 'not_required',
      );
    }
    _channel.setMethodCallHandler(_handleMethodCall);
    try {
      await _channel.invokeMethod<void>('initializeBackgroundDrainService');
      final initialAction = _parseAction(
        await _channel.invokeMapMethod<dynamic, dynamic>(
          'consumeInitialBackgroundDrainAction',
        ),
      );
      if (initialAction != null && !_actionController.isClosed) {
        scheduleMicrotask(() => _actionController.add(initialAction));
      }
      return const BackgroundAiServiceResult.confirmed(
        BackgroundAiServiceOperation.initialize,
      );
    } on PlatformException catch (error) {
      return BackgroundAiServiceResult(
        operation: BackgroundAiServiceOperation.initialize,
        confirmed: false,
        code: error.code,
        message: error.message,
      );
    }
  }

  Future<BackgroundAiServiceResult> syncBackgroundDrainNotification(
    BackgroundAiServiceRequest? request,
  ) async {
    if (!_supportsPlatform) {
      _notificationVisible = request != null;
      _lastRequest = request;
      return BackgroundAiServiceResult.confirmed(
        request == null
            ? BackgroundAiServiceOperation.stop
            : BackgroundAiServiceOperation.start,
        code: 'not_required',
      );
    }
    if (request == null) {
      return stopBackgroundDrainNotification();
    }
    final method = _notificationVisible
        ? 'updateBackgroundDrainNotification'
        : 'startBackgroundDrainNotification';
    if (_notificationVisible && request == _lastRequest) {
      return const BackgroundAiServiceResult.confirmed(
        BackgroundAiServiceOperation.update,
        code: 'unchanged',
      );
    }
    final operation = _notificationVisible
        ? BackgroundAiServiceOperation.update
        : BackgroundAiServiceOperation.start;
    try {
      final response = await _channel.invokeMapMethod<dynamic, dynamic>(
        method,
        {...request.toMap(), 'locale': _languageCode()},
      );
      final confirmed = response?['confirmed'] == true;
      if (!confirmed) {
        return BackgroundAiServiceResult(
          operation: operation,
          confirmed: false,
          code: response?['code']?.toString() ?? 'not_confirmed',
          message: response?['message']?.toString(),
        );
      }
      _notificationVisible = true;
      _lastRequest = request;
      return BackgroundAiServiceResult.confirmed(
        operation,
        code: response?['code']?.toString() ?? 'confirmed',
      );
    } on PlatformException catch (error) {
      return BackgroundAiServiceResult(
        operation: operation,
        confirmed: false,
        code: error.code,
        message: error.message,
      );
    }
  }

  Future<BackgroundAiServiceResult> stopBackgroundDrainNotification({
    String? stopReason,
  }) async {
    final hadVisibleNotification = _notificationVisible || _lastRequest != null;
    _notificationVisible = false;
    _lastRequest = null;
    if (!_supportsPlatform || !hadVisibleNotification) {
      return const BackgroundAiServiceResult.confirmed(
        BackgroundAiServiceOperation.stop,
        code: 'already_stopped',
      );
    }
    try {
      await _channel.invokeMethod<void>(
        'stopBackgroundDrainNotification',
        <String, Object?>{
          'stopReason': stopReason,
        },
      );
      return const BackgroundAiServiceResult.confirmed(
        BackgroundAiServiceOperation.stop,
      );
    } on PlatformException catch (error) {
      return BackgroundAiServiceResult(
        operation: BackgroundAiServiceOperation.stop,
        confirmed: false,
        code: error.code,
        message: error.message,
      );
    }
  }

  Future<void> clearDisabledStartupNotification() async {
    _notificationVisible = false;
    _lastRequest = null;
    if (!_supportsPlatform) {
      return;
    }
    try {
      await _channel.invokeMethod<void>(
        'stopBackgroundDrainNotification',
        const <String, Object?>{
          'stopReason': 'ai_disabled_startup',
        },
      );
    } on PlatformException {
      // Best effort only.
    }
  }

  Future<void> dispose() async {
    await _actionController.close();
  }

  Future<void> _handleMethodCall(MethodCall call) async {
    if (call.method != 'onBackgroundDrainAction') {
      return;
    }
    final action = _parseAction(call.arguments as Map?);
    if (action != null && !_actionController.isClosed) {
      _actionController.add(action);
    }
  }

  BackgroundAiServiceAction? _parseAction(Map<dynamic, dynamic>? map) {
    final rawAction = map?['action'];
    if (rawAction is! String) {
      return null;
    }
    switch (rawAction) {
      case 'pause':
        return BackgroundAiServiceAction.pause;
      case 'stop':
        return BackgroundAiServiceAction.stop;
      case 'timeout':
        return BackgroundAiServiceAction.timeout;
      default:
        return null;
    }
  }

  bool get _supportsPlatform =>
      _supportsPlatformOverride ?? (!kIsWeb && Platform.isAndroid);
}
