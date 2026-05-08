import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mind_flow/ai/application/ai_thermal_policy.dart';
import 'package:mind_flow/platform/thermal_guard_service.dart';

class AiThermalGuardState {
  const AiThermalGuardState({
    required this.snapshot,
    this.cooldownLevel,
    this.blockedUntil,
  });

  final DeviceThermalSnapshot snapshot;
  final DeviceThermalLevel? cooldownLevel;
  final DateTime? blockedUntil;

  AiThermalGuardState copyWith({
    DeviceThermalSnapshot? snapshot,
    DeviceThermalLevel? cooldownLevel,
    DateTime? blockedUntil,
    bool clearCooldown = false,
  }) {
    return AiThermalGuardState(
      snapshot: snapshot ?? this.snapshot,
      cooldownLevel: clearCooldown ? null : cooldownLevel ?? this.cooldownLevel,
      blockedUntil: clearCooldown ? null : blockedUntil ?? this.blockedUntil,
    );
  }
}

class AiThermalGuard {
  static const Duration _hotCooldownStep = Duration(minutes: 1);
  static const Duration _criticalCooldownStep = Duration(minutes: 5);

  AiThermalGuard({
    required ThermalGuardService service,
    required AiThermalPolicy policy,
    DateTime Function()? now,
  }) : _service = service,
       _policy = policy,
       _now = now ?? DateTime.now;

  final ThermalGuardService _service;
  final AiThermalPolicy _policy;
  final DateTime Function() _now;
  final StreamController<AiThermalGuardState> _stateController =
      StreamController<AiThermalGuardState>.broadcast();

  StreamSubscription<DeviceThermalSnapshot>? _subscription;
  bool _initialized = false;
  AiThermalGuardState _state = const AiThermalGuardState(
    snapshot: DeviceThermalSnapshot.softwareFallback,
  );

  AiThermalGuardState get currentState => _state;

  Stream<AiThermalGuardState> watchState() async* {
    yield _state;
    yield* _stateController.stream;
  }

  Future<void> initialize() async {
    if (_initialized) {
      return;
    }
    _initialized = true;
    _applySnapshot(await _service.getSnapshot());
    _subscription = _service.watch().listen(_applySnapshot);
  }

  Future<AiThermalDecision> getDecision({
    required AiThermalWorkKind workKind,
    required bool wantsGpu,
    required bool overrideEnabled,
  }) async {
    await initialize();
    _clearExpiredCooldownIfNeeded();
    _refreshCooldownFromCurrentLevel();

    final activeBlockedUntil = _state.blockedUntil;
    if (activeBlockedUntil != null && _now().isBefore(activeBlockedUntil)) {
      if (_state.cooldownLevel == DeviceThermalLevel.critical ||
          _state.cooldownLevel == DeviceThermalLevel.shutdown) {
        return AiThermalDecision(
          allowed: false,
          forceCpu: true,
          pauseBackground: true,
          cancelActive: false,
          unloadModel: false,
          reason:
              'Device is cooling down until ${activeBlockedUntil.toIso8601String()}.',
        );
      }
      if (_state.cooldownLevel == DeviceThermalLevel.hot) {
        return AiThermalDecision(
          allowed: false,
          forceCpu: true,
          pauseBackground: true,
          cancelActive: false,
          unloadModel: false,
          reason:
              'Device is cooling down until ${activeBlockedUntil.toIso8601String()}.',
        );
      }
    }

    return _policy.decide(
      snapshot: _state.snapshot,
      workKind: workKind,
      wantsGpu: wantsGpu,
      overrideEnabled: overrideEnabled,
    );
  }

  Future<void> dispose() async {
    await _subscription?.cancel();
    await _stateController.close();
    await _service.dispose();
  }

  void _applySnapshot(DeviceThermalSnapshot snapshot) {
    final now = _now();
    final normalizedSnapshot = _policy.normalizeSnapshot(snapshot);
    var nextState = _state.copyWith(snapshot: normalizedSnapshot);
    switch (normalizedSnapshot.level) {
      case DeviceThermalLevel.critical:
      case DeviceThermalLevel.shutdown:
        nextState = nextState.copyWith(
          cooldownLevel: normalizedSnapshot.level,
          blockedUntil: now.add(_criticalCooldownStep),
        );
      case DeviceThermalLevel.hot:
        final existingBlockedUntil = _state.blockedUntil;
        final cooldownStillActive =
            _state.cooldownLevel == DeviceThermalLevel.hot &&
            existingBlockedUntil != null &&
            existingBlockedUntil.isAfter(now);
        if (!cooldownStillActive) {
          nextState = nextState.copyWith(
            cooldownLevel: DeviceThermalLevel.hot,
            blockedUntil: now.add(_hotCooldownStep),
          );
        }
      case DeviceThermalLevel.normal:
      case DeviceThermalLevel.warm:
      case DeviceThermalLevel.unknown:
        break;
    }
    _state = nextState;
    _stateController.add(_state);
  }

  void _clearExpiredCooldownIfNeeded() {
    final blockedUntil = _state.blockedUntil;
    if (blockedUntil == null) {
      return;
    }
    if (_now().isBefore(blockedUntil)) {
      return;
    }
    _state = _state.copyWith(clearCooldown: true);
    _stateController.add(_state);
  }

  void _refreshCooldownFromCurrentLevel() {
    final level = _state.snapshot.level;
    final now = _now();
    if (level == DeviceThermalLevel.critical ||
        level == DeviceThermalLevel.shutdown) {
      final nextBlockedUntil = now.add(_criticalCooldownStep);
      if (_state.blockedUntil == null ||
          nextBlockedUntil.isAfter(_state.blockedUntil!)) {
        _state = _state.copyWith(
          cooldownLevel: level,
          blockedUntil: nextBlockedUntil,
        );
        _stateController.add(_state);
      }
      return;
    }
    if (level == DeviceThermalLevel.hot) {
      if (_state.blockedUntil == null ||
          _state.cooldownLevel != DeviceThermalLevel.hot) {
        _state = _state.copyWith(
          cooldownLevel: DeviceThermalLevel.hot,
          blockedUntil: now.add(_hotCooldownStep),
        );
        _stateController.add(_state);
      }
    }
  }
}

final aiThermalPolicyProvider = Provider<AiThermalPolicy>(
  (ref) => const AiThermalPolicy(),
);

final thermalGuardServiceProvider = Provider<ThermalGuardService>(
  (ref) => ThermalGuardService(),
);

final aiThermalGuardProvider = Provider<AiThermalGuard>((ref) {
  final guard = AiThermalGuard(
    service: ref.watch(thermalGuardServiceProvider),
    policy: ref.watch(aiThermalPolicyProvider),
  );
  ref.onDispose(() {
    unawaited(guard.dispose());
  });
  return guard;
});

final aiThermalGuardStateProvider =
    StreamProvider.autoDispose<AiThermalGuardState>((ref) {
      final guard = ref.watch(aiThermalGuardProvider);
      unawaited(guard.initialize());
      return guard.watchState();
    });
