import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mind_flow/ai/application/ai_background_drain_session.dart';
import 'package:mind_flow/ai/application/ai_note_processor.dart';

final backgroundAiServiceBridgeProvider =
    Provider<BackgroundAiServiceBridge>((ref) {
  final bridge = BackgroundAiServiceBridge();
  ref.onDispose(bridge.dispose);
  return bridge;
});

enum BackgroundAiServiceAction { pause, stop }

@immutable
class BackgroundAiServiceRequest {
  const BackgroundAiServiceRequest({
    required this.reason,
    required this.maxTotalNotes,
    required this.remainingAdditionalStarts,
    required this.queuedCount,
    required this.activeCount,
    required this.queuePaused,
    this.activeNoteId,
    this.stopReason,
  });

  final String reason;
  final int maxTotalNotes;
  final int remainingAdditionalStarts;
  final int queuedCount;
  final int activeCount;
  final bool queuePaused;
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
        activeNoteId,
        stopReason,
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
    activeNoteId: queueStatus.activeNoteId,
    stopReason: session.stopReason,
  );
}

class BackgroundAiServiceBridge {
  BackgroundAiServiceBridge({
    MethodChannel? channel,
    bool? supportsPlatformOverride,
  })  : _channel = channel ?? const MethodChannel(_channelName),
        _supportsPlatformOverride = supportsPlatformOverride;

  static const String _channelName = 'mindflow/background_ai_service';

  final MethodChannel _channel;
  final bool? _supportsPlatformOverride;
  final StreamController<BackgroundAiServiceAction> _actionController =
      StreamController<BackgroundAiServiceAction>.broadcast();

  bool _isInitialized = false;
  bool _notificationVisible = false;
  BackgroundAiServiceRequest? _lastRequest;

  Stream<BackgroundAiServiceAction> get actionStream => _actionController.stream;

  Future<void> initialize() async {
    if (_isInitialized) {
      return;
    }
    _isInitialized = true;
    if (!_supportsPlatform) {
      return;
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
    } on PlatformException {
      // Best effort only. Hidden drain keeps working without the service bridge.
    }
  }

  Future<void> syncBackgroundDrainNotification(
    BackgroundAiServiceRequest? request,
  ) async {
    if (!_supportsPlatform) {
      _notificationVisible = request != null;
      _lastRequest = request;
      return;
    }
    if (request == null) {
      await stopBackgroundDrainNotification();
      return;
    }
    final method = _notificationVisible
        ? 'updateBackgroundDrainNotification'
        : 'startBackgroundDrainNotification';
    if (_notificationVisible && request == _lastRequest) {
      return;
    }
    try {
      await _channel.invokeMethod<void>(method, request.toMap());
      _notificationVisible = true;
      _lastRequest = request;
    } on PlatformException {
      // Best effort only. The queue must not fail because the notification did.
    }
  }

  Future<void> stopBackgroundDrainNotification({
    String? stopReason,
  }) async {
    final hadVisibleNotification = _notificationVisible || _lastRequest != null;
    _notificationVisible = false;
    _lastRequest = null;
    if (!_supportsPlatform || !hadVisibleNotification) {
      return;
    }
    try {
      await _channel.invokeMethod<void>(
        'stopBackgroundDrainNotification',
        <String, Object?>{
          'stopReason': stopReason,
        },
      );
    } on PlatformException {
      // Best effort only.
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
      default:
        return null;
    }
  }

  bool get _supportsPlatform =>
      _supportsPlatformOverride ?? (!kIsWeb && Platform.isAndroid);
}
