import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/ai/application/ai_thermal_guard.dart';
import 'package:mind_flow/ai/application/ai_thermal_policy.dart';
import 'package:mind_flow/platform/thermal_guard_service.dart';

void main() {
  group('AiThermalGuard', () {
    test('keeps critical cooldown active even after the next sample cools',
        () async {
      final service = _FakeThermalGuardService(
        initialSnapshot: const DeviceThermalSnapshot(
          level: DeviceThermalLevel.normal,
          source: 'android',
          supportsNativeThermal: true,
        ),
      );
      var now = DateTime(2026, 5, 6, 10, 0);
      final guard = AiThermalGuard(
        service: service,
        policy: const AiThermalPolicy(),
        now: () => now,
      );
      addTearDown(guard.dispose);

      await guard.initialize();

      service.emit(
        const DeviceThermalSnapshot(
          level: DeviceThermalLevel.critical,
          batteryTempC: 45.1,
          source: 'android',
          supportsNativeThermal: true,
        ),
      );
      await pumpEventQueue();

      final blockedDecision = await guard.getDecision(
        workKind: AiThermalWorkKind.chat,
        wantsGpu: false,
        overrideEnabled: true,
      );

      expect(blockedDecision.allowed, isFalse);
      expect(guard.currentState.blockedUntil, isNotNull);

      now = now.add(const Duration(minutes: 4));
      service.emit(
        const DeviceThermalSnapshot(
          level: DeviceThermalLevel.normal,
          source: 'android',
          supportsNativeThermal: true,
        ),
      );
      await pumpEventQueue();

      final stillBlockedDecision = await guard.getDecision(
        workKind: AiThermalWorkKind.chat,
        wantsGpu: false,
        overrideEnabled: false,
      );

      expect(stillBlockedDecision.allowed, isFalse);

      now = DateTime(2026, 5, 6, 10, 5, 1);

      final recoveredDecision = await guard.getDecision(
        workKind: AiThermalWorkKind.chat,
        wantsGpu: false,
        overrideEnabled: false,
      );

      expect(recoveredDecision.allowed, isTrue);
      expect(guard.currentState.blockedUntil, isNull);
    });

    test('blocks hot manual chat during the forced break, then downgrades to warm mode',
        () async {
      final service = _FakeThermalGuardService(
        initialSnapshot: const DeviceThermalSnapshot(
          level: DeviceThermalLevel.normal,
          source: 'android',
          supportsNativeThermal: true,
        ),
      );
      var now = DateTime(2026, 5, 6, 11, 0);
      final guard = AiThermalGuard(
        service: service,
        policy: const AiThermalPolicy(),
        now: () => now,
      );
      addTearDown(guard.dispose);

      await guard.initialize();

      service.emit(
        const DeviceThermalSnapshot(
          level: DeviceThermalLevel.hot,
          batteryTempC: 42.1,
          source: 'android',
          supportsNativeThermal: true,
          thermalStatus: 3,
          thermalStatusName: 'severe',
        ),
      );
      await pumpEventQueue();

      final blockedDecision = await guard.getDecision(
        workKind: AiThermalWorkKind.chat,
        wantsGpu: true,
        overrideEnabled: false,
      );

      expect(blockedDecision.allowed, isFalse);
      expect(guard.currentState.blockedUntil, DateTime(2026, 5, 6, 11, 1));

      now = DateTime(2026, 5, 6, 11, 1, 1);
      service.emit(
        const DeviceThermalSnapshot(
          level: DeviceThermalLevel.hot,
          batteryTempC: 42.1,
          source: 'android',
          supportsNativeThermal: true,
          thermalStatus: 3,
          thermalStatusName: 'severe',
        ),
      );
      await pumpEventQueue();

      final extendedDecision = await guard.getDecision(
        workKind: AiThermalWorkKind.chat,
        wantsGpu: true,
        overrideEnabled: false,
      );

      expect(extendedDecision.allowed, isFalse);
      expect(guard.currentState.blockedUntil, DateTime(2026, 5, 6, 11, 2, 1));

      now = DateTime(2026, 5, 6, 11, 2, 2);
      service.emit(
        const DeviceThermalSnapshot(
          level: DeviceThermalLevel.warm,
          batteryTempC: 40.1,
          source: 'android',
          supportsNativeThermal: true,
          thermalStatus: 2,
          thermalStatusName: 'moderate',
        ),
      );
      await pumpEventQueue();

      final recoveredDecision = await guard.getDecision(
        workKind: AiThermalWorkKind.chat,
        wantsGpu: true,
        overrideEnabled: false,
      );

      expect(recoveredDecision.allowed, isTrue);
      expect(recoveredDecision.forceCpu, isTrue);
      expect(guard.currentState.blockedUntil, isNull);
      expect(guard.currentState.snapshot.level, DeviceThermalLevel.warm);
    });
  });
}

class _FakeThermalGuardService extends ThermalGuardService {
  _FakeThermalGuardService({required DeviceThermalSnapshot initialSnapshot})
      : _snapshot = initialSnapshot;

  final _controller = StreamController<DeviceThermalSnapshot>.broadcast();
  DeviceThermalSnapshot _snapshot;

  @override
  Future<DeviceThermalSnapshot> getSnapshot() async => _snapshot;

  @override
  Stream<DeviceThermalSnapshot> watch() async* {
    yield _snapshot;
    yield* _controller.stream;
  }

  void emit(DeviceThermalSnapshot snapshot) {
    _snapshot = snapshot;
    _controller.add(snapshot);
  }

  @override
  Future<void> dispose() async {
    await _controller.close();
  }
}
