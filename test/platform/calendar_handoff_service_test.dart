import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/platform/calendar_handoff_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('mindflow/calendar_handoff_test');

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('reports editor opened separately from external save verification',
      () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'openCreateEvent');
      return <String, Object?>{
        'editorOpened': true,
        'saveVerified': false,
        'reason': 'editor_opened_save_unverified',
      };
    });
    const service = CalendarHandoffService(
      channel: channel,
      supportsPlatformOverride: true,
    );

    final result = await service.openCreateEvent(title: 'Dentist');

    expect(result.editorOpened, isTrue);
    expect(result.saveVerified, isFalse);
    expect(result.reason, 'editor_opened_save_unverified');
  });

  test('calendar launch failure is not reported as an opened editor', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (_) async {
      throw PlatformException(code: 'calendar_unavailable');
    });
    const service = CalendarHandoffService(
      channel: channel,
      supportsPlatformOverride: true,
    );

    final result = await service.openCreateEvent(title: 'Dentist');

    expect(result.editorOpened, isFalse);
    expect(result.saveVerified, isFalse);
    expect(result.reason, 'calendar_unavailable');
  });
}
