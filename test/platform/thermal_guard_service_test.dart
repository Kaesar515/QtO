import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/platform/thermal_guard_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('DeviceThermalSnapshot', () {
    test('parses a native payload into the shared snapshot model', () {
      final snapshot = DeviceThermalSnapshot.fromMap(const <String, Object?>{
        'level': 'hot',
        'batteryTempC': 43.7,
        'batteryLevel': 61,
        'charging': true,
        'source': 'android',
        'supportsNativeThermal': true,
        'thermalStatus': 3,
        'thermalStatusName': 'severe',
        'manufacturer': 'samsung',
        'brand': 'Samsung',
        'model': 'SM-S908B',
        'device': 'b0q',
        'product': 'b0qxeea',
        'hardware': 'qcom',
        'supportedAbis': <String>['arm64-v8a', 'armeabi-v7a'],
        'sdkInt': 34,
        'fingerprint': 'samsung/b0q/b0q:14/UP1A/test:user/release-keys',
      });

      expect(snapshot.level, DeviceThermalLevel.hot);
      expect(snapshot.batteryTempC, 43.7);
      expect(snapshot.batteryLevel, 61);
      expect(snapshot.charging, isTrue);
      expect(snapshot.source, 'android');
      expect(snapshot.supportsNativeThermal, isTrue);
      expect(snapshot.thermalStatus, 3);
      expect(snapshot.thermalStatusName, 'severe');
      expect(snapshot.manufacturer, 'samsung');
      expect(snapshot.brand, 'Samsung');
      expect(snapshot.model, 'SM-S908B');
      expect(snapshot.device, 'b0q');
      expect(snapshot.product, 'b0qxeea');
      expect(snapshot.hardware, 'qcom');
      expect(snapshot.supportedAbis, <String>['arm64-v8a', 'armeabi-v7a']);
      expect(snapshot.sdkInt, 34);
      expect(
        snapshot.fingerprint,
        'samsung/b0q/b0q:14/UP1A/test:user/release-keys',
      );
    });
  });

  group('ThermalGuardService', () {
    test('falls back cleanly when no native thermal plugin is registered',
        () async {
      const channel = MethodChannel(ThermalGuardService.methodChannelName);
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);

      final service = ThermalGuardService();
      final snapshot = await service.getSnapshot();

      expect(snapshot.level, DeviceThermalLevel.unknown);
      expect(snapshot.source, 'software_fallback');
      expect(snapshot.supportsNativeThermal, isFalse);
    });
  });
}
