import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/ai/application/ai_thermal_policy.dart';
import 'package:mind_flow/platform/thermal_guard_service.dart';

void main() {
  group('AiThermalPolicy', () {
    const policy = AiThermalPolicy();

    test('keeps normal manual chat on the requested executor', () {
      final decision = policy.decide(
        snapshot: const DeviceThermalSnapshot(
          level: DeviceThermalLevel.normal,
          source: 'android',
          supportsNativeThermal: true,
        ),
        workKind: AiThermalWorkKind.chat,
        wantsGpu: true,
        overrideEnabled: false,
      );

      expect(decision.allowed, isTrue);
      expect(decision.forceCpu, isFalse);
      expect(decision.pauseBackground, isFalse);
      expect(decision.cancelActive, isFalse);
    });

    test('treats raw android thermal none plus cool battery as normal', () {
      final decision = policy.decide(
        snapshot: const DeviceThermalSnapshot(
          level: DeviceThermalLevel.unknown,
          batteryTempC: 38.7,
          source: 'android',
          supportsNativeThermal: true,
          thermalStatus: 0,
          thermalStatusName: 'none',
        ),
        workKind: AiThermalWorkKind.chat,
        wantsGpu: true,
        overrideEnabled: false,
      );

      expect(decision.allowed, isTrue);
      expect(decision.forceCpu, isFalse);
      expect(decision.pauseBackground, isFalse);
    });

    test('blocks quick benchmark while warm', () {
      final decision = policy.decide(
        snapshot: const DeviceThermalSnapshot(
          level: DeviceThermalLevel.warm,
          batteryTempC: 41.3,
          source: 'android',
          supportsNativeThermal: true,
        ),
        workKind: AiThermalWorkKind.quickBenchmark,
        wantsGpu: true,
        overrideEnabled: false,
      );

      expect(decision.allowed, isFalse);
      expect(decision.forceCpu, isTrue);
      expect(decision.reason, contains('benchmark'));
    });

    test('forces a cooling break for raw severe thermal status', () {
      final decision = policy.decide(
        snapshot: const DeviceThermalSnapshot(
          level: DeviceThermalLevel.unknown,
          batteryTempC: 38.9,
          source: 'android',
          supportsNativeThermal: true,
          thermalStatus: 3,
          thermalStatusName: 'severe',
        ),
        workKind: AiThermalWorkKind.chat,
        wantsGpu: true,
        overrideEnabled: false,
      );

      expect(decision.allowed, isFalse);
      expect(decision.forceCpu, isTrue);
      expect(decision.pauseBackground, isTrue);
      expect(decision.cancelActive, isFalse);
      expect(decision.reason, contains('cooling break'));
    });

    test('does not let override bypass critical heat protection', () {
      final decision = policy.decide(
        snapshot: const DeviceThermalSnapshot(
          level: DeviceThermalLevel.critical,
          batteryTempC: 45.2,
          source: 'android',
          supportsNativeThermal: true,
        ),
        workKind: AiThermalWorkKind.chat,
        wantsGpu: true,
        overrideEnabled: true,
      );

      expect(decision.allowed, isFalse);
      expect(decision.forceCpu, isTrue);
      expect(decision.cancelActive, isTrue);
      expect(decision.unloadModel, isTrue);
    });

    test('treats raw battery critical threshold as non-bypassable block', () {
      final decision = policy.decide(
        snapshot: const DeviceThermalSnapshot(
          level: DeviceThermalLevel.unknown,
          batteryTempC: 43.5,
          source: 'android',
          supportsNativeThermal: true,
          thermalStatus: 1,
          thermalStatusName: 'light',
        ),
        workKind: AiThermalWorkKind.chat,
        wantsGpu: true,
        overrideEnabled: true,
      );

      expect(decision.allowed, isFalse);
      expect(decision.cancelActive, isTrue);
      expect(decision.unloadModel, isTrue);
    });

    test('keeps unknown platforms conservative for benchmarks', () {
      final decision = policy.decide(
        snapshot: const DeviceThermalSnapshot(
          level: DeviceThermalLevel.unknown,
          source: 'software_fallback',
          supportsNativeThermal: false,
        ),
        workKind: AiThermalWorkKind.quickBenchmark,
        wantsGpu: false,
        overrideEnabled: false,
      );

      expect(decision.allowed, isFalse);
      expect(decision.forceCpu, isTrue);
      expect(decision.reason, contains('benchmark'));
    });
  });
}
