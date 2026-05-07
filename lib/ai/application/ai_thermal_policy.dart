import 'package:mind_flow/platform/thermal_guard_service.dart';

enum AiThermalWorkKind {
  chat,
  noteRefine,
  backgroundNote,
  modelSwitch,
  executorSwitch,
  compatibilityCheck,
  quickBenchmark,
  deepBenchmark,
}

class AiThermalDecision {
  const AiThermalDecision({
    required this.allowed,
    required this.forceCpu,
    required this.pauseBackground,
    required this.cancelActive,
    required this.unloadModel,
    required this.reason,
  });

  final bool allowed;
  final bool forceCpu;
  final bool pauseBackground;
  final bool cancelActive;
  final bool unloadModel;
  final String reason;
}

class AiThermalPolicy {
  const AiThermalPolicy();

  static const int _thermalStatusNone = 0;
  static const int _thermalStatusLight = 1;
  static const int _thermalStatusModerate = 2;
  static const int _thermalStatusSevere = 3;
  static const int _thermalStatusCritical = 4;
  static const int _thermalStatusEmergency = 5;

  DeviceThermalLevel effectiveLevel(DeviceThermalSnapshot snapshot) {
    final thermalStatus = snapshot.thermalStatus;
    if (snapshot.supportsNativeThermal && thermalStatus != null) {
      if (thermalStatus >= _thermalStatusEmergency) {
        return DeviceThermalLevel.shutdown;
      }
      if (thermalStatus >= _thermalStatusCritical) {
        return DeviceThermalLevel.critical;
      }
      if (thermalStatus >= _thermalStatusSevere) {
        return DeviceThermalLevel.hot;
      }
      if (thermalStatus >= _thermalStatusModerate) {
        return DeviceThermalLevel.warm;
      }
      if (thermalStatus == _thermalStatusNone ||
          thermalStatus == _thermalStatusLight) {
        final batteryLevel = _batteryLevelForSnapshot(snapshot);
        return batteryLevel ?? DeviceThermalLevel.normal;
      }
    }

    final batteryLevel = _batteryLevelForSnapshot(snapshot);
    if (batteryLevel != null) {
      return batteryLevel;
    }
    return snapshot.level;
  }

  AiThermalDecision decide({
    required DeviceThermalSnapshot snapshot,
    required AiThermalWorkKind workKind,
    required bool wantsGpu,
    required bool overrideEnabled,
  }) {
    final level = effectiveLevel(snapshot);
    final overrideApplies =
        overrideEnabled && _isOverrideableManualWork(workKind);
    switch (level) {
      case DeviceThermalLevel.shutdown:
      case DeviceThermalLevel.critical:
        return const AiThermalDecision(
          allowed: false,
          forceCpu: true,
          pauseBackground: true,
          cancelActive: true,
          unloadModel: true,
          reason: 'Device is too hot. AI stays blocked until cooldown.',
        );
      case DeviceThermalLevel.hot:
        if (overrideApplies) {
          return const AiThermalDecision(
            allowed: true,
            forceCpu: false,
            pauseBackground: true,
            cancelActive: false,
            unloadModel: false,
            reason:
                'Risky thermal override is active. Manual AI work may continue.',
          );
        }
        return const AiThermalDecision(
          allowed: false,
          forceCpu: true,
          pauseBackground: true,
          cancelActive: false,
          unloadModel: false,
          reason:
              'Your device is hotter than usual. QtO is taking a short cooling break to protect performance and battery health.',
        );
      case DeviceThermalLevel.warm:
        if (overrideApplies) {
          return const AiThermalDecision(
            allowed: true,
            forceCpu: false,
            pauseBackground: true,
            cancelActive: false,
            unloadModel: false,
            reason:
                'Risky thermal override is active. Manual AI work may continue.',
          );
        }
        if (_isBenchmark(workKind)) {
          return const AiThermalDecision(
            allowed: false,
            forceCpu: true,
            pauseBackground: true,
            cancelActive: false,
            unloadModel: false,
            reason: 'Device is warm. benchmark work is temporarily blocked.',
          );
        }
        return AiThermalDecision(
          allowed: true,
          forceCpu: wantsGpu,
          pauseBackground: workKind != AiThermalWorkKind.chat,
          cancelActive: false,
          unloadModel: false,
          reason:
              'Your device is a bit warm, which is normal during local AI work. QtO will take a cooling break if needed. A short break is optional.',
        );
      case DeviceThermalLevel.unknown:
        if (_isBenchmark(workKind)) {
          return const AiThermalDecision(
            allowed: false,
            forceCpu: true,
            pauseBackground: true,
            cancelActive: false,
            unloadModel: false,
            reason:
                'Device thermal state is unknown. benchmark work stays blocked.',
          );
        }
        return const AiThermalDecision(
          allowed: true,
          forceCpu: true,
          pauseBackground: false,
          cancelActive: false,
          unloadModel: false,
          reason: 'Device thermal state is unknown. CPU-preferred safety is on.',
        );
      case DeviceThermalLevel.normal:
        return const AiThermalDecision(
          allowed: true,
          forceCpu: false,
          pauseBackground: false,
          cancelActive: false,
          unloadModel: false,
          reason: 'AI allowed.',
        );
    }
  }

  DeviceThermalSnapshot normalizeSnapshot(DeviceThermalSnapshot snapshot) {
    return snapshot.copyWith(level: effectiveLevel(snapshot));
  }

  bool _isBenchmark(AiThermalWorkKind workKind) {
    return workKind == AiThermalWorkKind.quickBenchmark ||
        workKind == AiThermalWorkKind.deepBenchmark;
  }

  bool _isOverrideableManualWork(AiThermalWorkKind workKind) {
    return switch (workKind) {
      AiThermalWorkKind.chat => true,
      AiThermalWorkKind.modelSwitch => true,
      AiThermalWorkKind.executorSwitch => true,
      AiThermalWorkKind.compatibilityCheck => true,
      AiThermalWorkKind.quickBenchmark => true,
      AiThermalWorkKind.noteRefine => false,
      AiThermalWorkKind.backgroundNote => false,
      AiThermalWorkKind.deepBenchmark => false,
    };
  }

  DeviceThermalLevel? _batteryLevelForSnapshot(DeviceThermalSnapshot snapshot) {
    final batteryTempC = snapshot.batteryTempC;
    if (batteryTempC == null) {
      return null;
    }
    if (snapshot.supportsNativeThermal) {
      if (batteryTempC >= 43.5) {
        return DeviceThermalLevel.critical;
      }
      if (batteryTempC >= 41.5) {
        return DeviceThermalLevel.hot;
      }
      if (batteryTempC >= 39.0) {
        return DeviceThermalLevel.warm;
      }
      return DeviceThermalLevel.normal;
    }
    if (batteryTempC >= 43.0) {
      return DeviceThermalLevel.critical;
    }
    if (batteryTempC >= 41.0) {
      return DeviceThermalLevel.hot;
    }
    if (batteryTempC >= 38.5) {
      return DeviceThermalLevel.warm;
    }
    return DeviceThermalLevel.normal;
  }
}
