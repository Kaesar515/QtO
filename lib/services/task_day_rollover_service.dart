import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mind_flow/database/tasks_repository.dart';
import 'package:mind_flow/diagnostics/app_diagnostics.dart';

final taskDayRolloverServiceProvider = Provider<TaskDayRolloverService>((ref) {
  final service = TaskDayRolloverService(
    tasksRepository: ref.watch(tasksRepositoryProvider),
    diagnostics: ref.watch(appDiagnosticsServiceProvider),
  );
  ref.onDispose(service.dispose);
  return service;
});

class TaskDayRolloverService {
  TaskDayRolloverService({
    required TasksRepository tasksRepository,
    AppDiagnosticsService? diagnostics,
    DateTime Function()? clock,
    bool enableMidnightTimer = true,
  })  : _tasksRepository = tasksRepository,
        _diagnostics = diagnostics,
        _clock = clock ?? DateTime.now,
        _enableMidnightTimer = enableMidnightTimer;

  final TasksRepository _tasksRepository;
  final AppDiagnosticsService? _diagnostics;
  final DateTime Function() _clock;
  final bool _enableMidnightTimer;

  Timer? _midnightTimer;
  Future<void>? _activeRun;
  bool _disposed = false;

  Future<void> initialize() async {
    await _runCheck(reason: 'app_start');
    _scheduleNextMidnightCheck();
  }

  Future<void> handleAppResumed() async {
    await _runCheck(reason: 'app_resumed');
    _scheduleNextMidnightCheck();
  }

  void dispose() {
    _disposed = true;
    _midnightTimer?.cancel();
    _midnightTimer = null;
  }

  Future<void> _runCheck({required String reason}) {
    if (_disposed) {
      return Future<void>.value();
    }
    final existing = _activeRun;
    if (existing != null) {
      return existing;
    }
    late final Future<void> future;
    future = _performCheck(reason: reason).whenComplete(() {
      if (identical(_activeRun, future)) {
        _activeRun = null;
      }
    });
    _activeRun = future;
    return future;
  }

  Future<void> _performCheck({required String reason}) async {
    final now = _clock();
    final carriedCount = await _tasksRepository.carryForwardUnfinishedTodayTasks(
      now: now,
    );
    await _diagnostics?.logEvent(
      scope: 'tasks',
      event: 'midnight_rollover_checked',
      data: <String, Object?>{
        'reason': reason,
        'carriedCount': carriedCount,
        'dayKey': _dayKey(now),
      },
    );
  }

  void _scheduleNextMidnightCheck() {
    _midnightTimer?.cancel();
    if (_disposed || !_enableMidnightTimer) {
      return;
    }
    final now = _clock();
    final nextMidnight = DateTime(now.year, now.month, now.day + 1);
    final delay = nextMidnight.difference(now);
    final safeDelay =
        delay <= Duration.zero ? const Duration(seconds: 1) : delay;
    _midnightTimer = Timer(safeDelay, () async {
      await _runCheck(reason: 'midnight_timer');
      _scheduleNextMidnightCheck();
    });
  }

  String _dayKey(DateTime date) {
    final normalized = DateTime(date.year, date.month, date.day);
    return '${normalized.year.toString().padLeft(4, '0')}-${normalized.month.toString().padLeft(2, '0')}-${normalized.day.toString().padLeft(2, '0')}';
  }
}
