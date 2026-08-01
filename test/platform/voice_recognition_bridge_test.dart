import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/platform/voice_recognition_bridge.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('mindflow/voice_recognition');

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('uses Android on-device recognition availability as source of truth',
      () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'isOnDeviceRecognitionAvailable');
      return true;
    });
    const bridge = VoiceRecognitionBridge(
      channel: channel,
      supportsPlatformOverride: true,
    );

    expect(await bridge.isOnDeviceRecognitionAvailable(), isTrue);
  });

  test('fails closed to disclosure path when availability query fails',
      () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (_) async {
      throw PlatformException(code: 'unavailable');
    });
    const bridge = VoiceRecognitionBridge(
      channel: channel,
      supportsPlatformOverride: true,
    );

    expect(await bridge.isOnDeviceRecognitionAvailable(), isFalse);
  });
}
