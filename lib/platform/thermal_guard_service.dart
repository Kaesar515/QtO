import 'dart:async';

import 'package:flutter/services.dart';

enum DeviceThermalLevel {
  normal,
  warm,
  hot,
  critical,
  shutdown,
  unknown,
}

class DeviceThermalSnapshot {
  const DeviceThermalSnapshot({
    required this.level,
    required this.source,
    required this.supportsNativeThermal,
    this.batteryTempC,
    this.batteryLevel,
    this.charging = false,
    this.thermalStatus,
    this.thermalStatusName = 'unknown',
    this.manufacturer,
    this.brand,
    this.model,
    this.device,
    this.product,
    this.hardware,
    this.supportedAbis = const <String>[],
    this.sdkInt,
    this.fingerprint,
  });

  final DeviceThermalLevel level;
  final double? batteryTempC;
  final int? batteryLevel;
  final bool charging;
  final String source;
  final bool supportsNativeThermal;
  final int? thermalStatus;
  final String thermalStatusName;
  final String? manufacturer;
  final String? brand;
  final String? model;
  final String? device;
  final String? product;
  final String? hardware;
  final List<String> supportedAbis;
  final int? sdkInt;
  final String? fingerprint;

  static const DeviceThermalSnapshot softwareFallback =
      DeviceThermalSnapshot(
        level: DeviceThermalLevel.unknown,
        source: 'software_fallback',
        supportsNativeThermal: false,
      );

  factory DeviceThermalSnapshot.fromMap(Map<dynamic, dynamic> map) {
    return DeviceThermalSnapshot(
      level: _parseLevel(map['level']?.toString()),
      batteryTempC: (map['batteryTempC'] as num?)?.toDouble(),
      batteryLevel: (map['batteryLevel'] as num?)?.toInt(),
      charging: map['charging'] == true,
      source: map['source']?.toString() ?? 'unknown',
      supportsNativeThermal: map['supportsNativeThermal'] == true,
      thermalStatus: (map['thermalStatus'] as num?)?.toInt(),
      thermalStatusName: map['thermalStatusName']?.toString() ?? 'unknown',
      manufacturer: map['manufacturer']?.toString(),
      brand: map['brand']?.toString(),
      model: map['model']?.toString(),
      device: map['device']?.toString(),
      product: map['product']?.toString(),
      hardware: map['hardware']?.toString(),
      supportedAbis: ((map['supportedAbis'] as Iterable?) ?? const <Object?>[])
          .map((item) => item?.toString() ?? '')
          .where((item) => item.isNotEmpty)
          .toList(growable: false),
      sdkInt: (map['sdkInt'] as num?)?.toInt(),
      fingerprint: map['fingerprint']?.toString(),
    );
  }

  DeviceThermalSnapshot copyWith({
    DeviceThermalLevel? level,
    double? batteryTempC,
    int? batteryLevel,
    bool? charging,
    String? source,
    bool? supportsNativeThermal,
    int? thermalStatus,
    String? thermalStatusName,
    String? manufacturer,
    String? brand,
    String? model,
    String? device,
    String? product,
    String? hardware,
    List<String>? supportedAbis,
    int? sdkInt,
    String? fingerprint,
  }) {
    return DeviceThermalSnapshot(
      level: level ?? this.level,
      batteryTempC: batteryTempC ?? this.batteryTempC,
      batteryLevel: batteryLevel ?? this.batteryLevel,
      charging: charging ?? this.charging,
      source: source ?? this.source,
      supportsNativeThermal:
          supportsNativeThermal ?? this.supportsNativeThermal,
      thermalStatus: thermalStatus ?? this.thermalStatus,
      thermalStatusName: thermalStatusName ?? this.thermalStatusName,
      manufacturer: manufacturer ?? this.manufacturer,
      brand: brand ?? this.brand,
      model: model ?? this.model,
      device: device ?? this.device,
      product: product ?? this.product,
      hardware: hardware ?? this.hardware,
      supportedAbis: supportedAbis ?? this.supportedAbis,
      sdkInt: sdkInt ?? this.sdkInt,
      fingerprint: fingerprint ?? this.fingerprint,
    );
  }

  static DeviceThermalLevel _parseLevel(String? value) {
    return switch (value) {
      'normal' => DeviceThermalLevel.normal,
      'warm' => DeviceThermalLevel.warm,
      'hot' => DeviceThermalLevel.hot,
      'critical' => DeviceThermalLevel.critical,
      'shutdown' => DeviceThermalLevel.shutdown,
      _ => DeviceThermalLevel.unknown,
    };
  }
}

class ThermalGuardService {
  ThermalGuardService({
    MethodChannel? methodChannel,
    EventChannel? eventChannel,
  }) : _methodChannel =
           methodChannel ?? const MethodChannel(methodChannelName),
       _eventChannel = eventChannel ?? const EventChannel(eventChannelName);

  static const String methodChannelName = 'mindflow/thermal_guard';
  static const String eventChannelName = 'mindflow/thermal_guard_events';

  final MethodChannel _methodChannel;
  final EventChannel _eventChannel;
  Stream<DeviceThermalSnapshot>? _cachedStream;

  Future<DeviceThermalSnapshot> getSnapshot() async {
    try {
      final result = await _methodChannel.invokeMethod<Map<dynamic, dynamic>>(
        'getThermalSnapshot',
      );
      if (result == null) {
        return DeviceThermalSnapshot.softwareFallback;
      }
      return DeviceThermalSnapshot.fromMap(result);
    } on MissingPluginException {
      return DeviceThermalSnapshot.softwareFallback;
    } on PlatformException {
      return DeviceThermalSnapshot.softwareFallback;
    }
  }

  Stream<DeviceThermalSnapshot> watch() {
    return _cachedStream ??= (() async* {
      try {
        yield* _eventChannel.receiveBroadcastStream().map((event) {
          return DeviceThermalSnapshot.fromMap(
            (event as Map<dynamic, dynamic>?) ?? const <String, Object?>{},
          );
        });
      } on MissingPluginException {
        yield DeviceThermalSnapshot.softwareFallback;
      } on PlatformException {
        yield DeviceThermalSnapshot.softwareFallback;
      }
    })().asBroadcastStream();
  }

  Future<void> dispose() async {}
}
