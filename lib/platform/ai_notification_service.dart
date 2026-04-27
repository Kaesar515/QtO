import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mind_flow/database/ai_repository.dart';

final aiNotificationServiceProvider = Provider<AiNotificationService>((ref) {
  final service = AiNotificationService(
    aiRepository: ref.watch(aiRepositoryProvider),
  );
  ref.onDispose(service.dispose);
  return service;
});

class AiNotificationPayload {
  const AiNotificationPayload({
    required this.jobId,
    required this.noteId,
    required this.noteRevision,
  });

  final int jobId;
  final int noteId;
  final int noteRevision;

  Map<String, dynamic> toMap() {
    return {
      'jobId': jobId,
      'noteId': noteId,
      'noteRevision': noteRevision,
    };
  }

  static AiNotificationPayload? fromMap(Map<dynamic, dynamic>? map) {
    if (map == null) {
      return null;
    }
    final jobId = map['jobId'];
    final noteId = map['noteId'];
    final noteRevision = map['noteRevision'];
    if (jobId is! int || noteId is! int || noteRevision is! int) {
      return null;
    }
    return AiNotificationPayload(
      jobId: jobId,
      noteId: noteId,
      noteRevision: noteRevision,
    );
  }
}

class AiNotificationService with WidgetsBindingObserver {
  AiNotificationService({
    required AiRepository aiRepository,
  }) : _aiRepository = aiRepository;

  static const MethodChannel _channel =
      MethodChannel('mindflow/ai_notifications');

  final AiRepository _aiRepository;
  final StreamController<AiNotificationPayload> _tapController =
      StreamController<AiNotificationPayload>.broadcast();

  bool _isInitialized = false;
  bool _isForeground = true;

  Stream<AiNotificationPayload> get tapStream => _tapController.stream;

  Future<void> initialize() async {
    if (_isInitialized) {
      return;
    }
    _isInitialized = true;
    WidgetsBinding.instance.addObserver(this);

    if (!_supportsPlatform) {
      return;
    }

    _channel.setMethodCallHandler(_handleMethodCall);
    try {
      await _channel.invokeMethod<void>('initializeNotifications');
      await _channel.invokeMethod<bool>('requestPermissionIfNeeded');
      final initialPayload = AiNotificationPayload.fromMap(
        await _channel.invokeMapMethod<dynamic, dynamic>(
          'consumeInitialNotificationPayload',
        ),
      );
      if (initialPayload != null) {
        scheduleMicrotask(() => _tapController.add(initialPayload));
      }
    } on PlatformException {
      // Notification support is best-effort; the app keeps working if native
      // delivery is unavailable.
    }
  }

  Future<void> notifyReviewReadyIfNeeded({
    required int jobId,
    required int noteId,
    required int noteRevision,
    required String noteTitle,
  }) async {
    if (!_supportsPlatform || _isForeground) {
      return;
    }

    final pendingCount =
        await _aiRepository.pendingSuggestionCountForNoteRevision(
      noteId: noteId,
      noteRevision: noteRevision,
    );
    if (pendingCount <= 0) {
      return;
    }

    try {
      final shown = await _channel.invokeMethod<bool>(
            'showAiReviewNotification',
            {
              'jobId': jobId,
              'noteId': noteId,
              'noteRevision': noteRevision,
              'title': noteTitle.trim().isEmpty ? 'QtO note ready' : noteTitle,
              'body': pendingCount == 1
                  ? '1 AI suggestion is ready for review.'
                  : '$pendingCount AI suggestions are ready for review.',
            },
          ) ??
          false;
      if (shown) {
        await _aiRepository.markJobNotified(jobId);
      }
    } on PlatformException {
      // Ignore notification delivery failures; the inbox still contains the
      // pending work.
    }
  }

  Future<void> syncRevisionNotificationState({
    required int noteId,
    required int noteRevision,
  }) async {
    if (!_supportsPlatform) {
      return;
    }

    final pendingCount =
        await _aiRepository.pendingSuggestionCountForNoteRevision(
      noteId: noteId,
      noteRevision: noteRevision,
    );
    if (pendingCount > 0) {
      return;
    }

    final job = await _aiRepository.getJobForNoteRevision(
      noteId: noteId,
      noteRevision: noteRevision,
    );
    if (job?.notifiedAt == null) {
      return;
    }

    try {
      await _channel.invokeMethod<void>(
        'cancelAiReviewNotification',
        {'jobId': job!.id},
      );
    } on PlatformException {
      // Ignore cancellation failures. Pending state in-app is already correct.
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _isForeground = state == AppLifecycleState.resumed;
  }

  Future<void> dispose() async {
    if (_isInitialized) {
      WidgetsBinding.instance.removeObserver(this);
    }
    await _tapController.close();
  }

  Future<void> _handleMethodCall(MethodCall call) async {
    if (call.method != 'onNotificationTapped') {
      return;
    }
    final payload = AiNotificationPayload.fromMap(call.arguments as Map?);
    if (payload != null && !_tapController.isClosed) {
      _tapController.add(payload);
    }
  }

  bool get _supportsPlatform => Platform.isAndroid || Platform.isIOS;
}
