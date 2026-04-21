import 'dart:async';

enum AiWorkType {
  chatInteractive,
  noteRefine,
  noteRetry,
  benchmark,
  warmup,
}

enum AiWorkPriority {
  interactive,
  background,
  maintenance,
}

extension AiWorkTypePriority on AiWorkType {
  AiWorkPriority get priority {
    switch (this) {
      case AiWorkType.chatInteractive:
        return AiWorkPriority.interactive;
      case AiWorkType.noteRefine:
      case AiWorkType.noteRetry:
        return AiWorkPriority.background;
      case AiWorkType.benchmark:
      case AiWorkType.warmup:
        return AiWorkPriority.maintenance;
    }
  }
}

class AiWorkSchedulerStatus {
  const AiWorkSchedulerStatus({
    required this.parallelSupported,
    required this.activeWorkTypes,
    required this.pendingInteractive,
    required this.pendingBackground,
    required this.pendingMaintenance,
    required this.backgroundPausedForInteractive,
    required this.backgroundManuallyPaused,
    this.backgroundPauseReason,
  });

  final bool parallelSupported;
  final List<AiWorkType> activeWorkTypes;
  final int pendingInteractive;
  final int pendingBackground;
  final int pendingMaintenance;
  final bool backgroundPausedForInteractive;
  final bool backgroundManuallyPaused;
  final String? backgroundPauseReason;
}

class AiWorkPermit {
  AiWorkPermit._(this._scheduler, this._workType);

  final AiWorkScheduler _scheduler;
  final AiWorkType _workType;
  bool _released = false;

  void release() {
    if (_released) {
      return;
    }
    _released = true;
    _scheduler._release(_workType);
  }
}

class AiBackgroundPauseHandle {
  AiBackgroundPauseHandle._(this._scheduler, this._id);

  final AiWorkScheduler _scheduler;
  final int _id;
  bool _released = false;

  void release() {
    if (_released) {
      return;
    }
    _released = true;
    _scheduler._releaseBackgroundPause(_id);
  }
}

class AiWorkScheduler {
  AiWorkScheduler({bool parallelSupported = false})
      : _parallelSupported = parallelSupported,
        _statusController = StreamController<AiWorkSchedulerStatus>.broadcast();

  bool _parallelSupported;
  final StreamController<AiWorkSchedulerStatus> _statusController;
  int _activeCount = 0;
  int _pendingInteractive = 0;
  int _pendingBackground = 0;
  int _pendingMaintenance = 0;
  final Set<AiWorkType> _activeWorkTypes = <AiWorkType>{};
  final Map<int, String> _backgroundPauseReasons = <int, String>{};
  int _nextBackgroundPauseId = 0;
  Completer<void>? _stateChanged;

  bool get isParallelSupported => _parallelSupported;

  void updateParallelSupport(bool enabled) {
    if (_parallelSupported == enabled) {
      return;
    }
    _parallelSupported = enabled;
    _notifyStateChanged();
  }

  AiWorkSchedulerStatus get currentStatus => AiWorkSchedulerStatus(
        parallelSupported: _parallelSupported,
        activeWorkTypes: _activeWorkTypes.toList(growable: false),
        pendingInteractive: _pendingInteractive,
        pendingBackground: _pendingBackground,
        pendingMaintenance: _pendingMaintenance,
        backgroundPausedForInteractive: _pendingInteractive > 0 &&
            (_pendingBackground > 0 ||
                _pendingMaintenance > 0 ||
                _activeWorkTypes.any(
                  (item) => item.priority != AiWorkPriority.interactive,
                )),
        backgroundManuallyPaused: _backgroundPauseReasons.isNotEmpty,
        backgroundPauseReason: _backgroundPauseReasons.isEmpty
            ? null
            : _backgroundPauseReasons.values.last,
      );

  Stream<AiWorkSchedulerStatus> watchStatus() async* {
    yield currentStatus;
    yield* _statusController.stream;
  }

  AiBackgroundPauseHandle pauseBackground(String reason) {
    final id = _nextBackgroundPauseId++;
    final normalizedReason = reason.trim();
    _backgroundPauseReasons[id] = normalizedReason.isEmpty
        ? 'Background AI is paused.'
        : normalizedReason;
    _notifyStateChanged();
    return AiBackgroundPauseHandle._(this, id);
  }

  Future<AiWorkPermit> acquire(AiWorkType workType) async {
    final priority = workType.priority;
    _incrementPending(priority);
    _emitStatus();
    var started = false;
    try {
      while (true) {
        if (_canStart(priority)) {
          _decrementPending(priority);
          _activeCount++;
          _activeWorkTypes.add(workType);
          _emitStatus();
          started = true;
          return AiWorkPermit._(this, workType);
        }
        await _waitForStateChange();
      }
    } catch (_) {
      if (!started) {
        _decrementPending(priority);
        _notifyStateChanged();
      }
      rethrow;
    }
  }

  bool _canStart(AiWorkPriority priority) {
    if (_backgroundPauseReasons.isNotEmpty &&
        priority == AiWorkPriority.background) {
      return false;
    }

    if (!_parallelSupported) {
      if (_activeCount > 0) {
        return false;
      }
      switch (priority) {
        case AiWorkPriority.interactive:
          return true;
        case AiWorkPriority.background:
          return _pendingInteractive == 0;
        case AiWorkPriority.maintenance:
          return _pendingInteractive == 0 && _pendingBackground == 0;
      }
    }

    final hasActiveInteractive = _activeWorkTypes.any(
      (item) => item.priority == AiWorkPriority.interactive,
    );
    final hasActiveBackground = _activeWorkTypes.any(
      (item) => item.priority == AiWorkPriority.background,
    );
    final hasActiveMaintenance = _activeWorkTypes.any(
      (item) => item.priority == AiWorkPriority.maintenance,
    );

    switch (priority) {
      case AiWorkPriority.interactive:
        return !hasActiveInteractive && !hasActiveMaintenance;
      case AiWorkPriority.background:
        return !hasActiveBackground &&
            !hasActiveMaintenance &&
            _pendingInteractive == 0;
      case AiWorkPriority.maintenance:
        return !hasActiveInteractive &&
            !hasActiveBackground &&
            _pendingInteractive == 0 &&
            _pendingBackground == 0;
    }
  }

  void _release(AiWorkType workType) {
    if (_activeCount > 0) {
      _activeCount--;
    }
    _activeWorkTypes.remove(workType);
    _notifyStateChanged();
  }

  void _releaseBackgroundPause(int id) {
    if (!_backgroundPauseReasons.containsKey(id)) {
      return;
    }
    _backgroundPauseReasons.remove(id);
    _notifyStateChanged();
  }

  Future<void> _waitForStateChange() {
    return (_stateChanged ??= Completer<void>()).future;
  }

  void _notifyStateChanged() {
    _emitStatus();
    final completer = _stateChanged;
    _stateChanged = null;
    if (completer != null && !completer.isCompleted) {
      completer.complete();
    }
  }

  void _emitStatus() {
    if (!_statusController.isClosed) {
      _statusController.add(currentStatus);
    }
  }

  void _incrementPending(AiWorkPriority priority) {
    switch (priority) {
      case AiWorkPriority.interactive:
        _pendingInteractive++;
        break;
      case AiWorkPriority.background:
        _pendingBackground++;
        break;
      case AiWorkPriority.maintenance:
        _pendingMaintenance++;
        break;
    }
  }

  void _decrementPending(AiWorkPriority priority) {
    switch (priority) {
      case AiWorkPriority.interactive:
        if (_pendingInteractive > 0) {
          _pendingInteractive--;
        }
        break;
      case AiWorkPriority.background:
        if (_pendingBackground > 0) {
          _pendingBackground--;
        }
        break;
      case AiWorkPriority.maintenance:
        if (_pendingMaintenance > 0) {
          _pendingMaintenance--;
        }
        break;
    }
  }
}
