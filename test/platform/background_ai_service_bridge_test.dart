import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/platform/background_ai_service_bridge.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('mindflow/background_ai_service');

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('initializes and consumes the initial background drain action',
      () async {
    final calls = <String>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      calls.add(call.method);
      if (call.method == 'consumeInitialBackgroundDrainAction') {
        return <String, Object?>{'action': 'pause'};
      }
      return null;
    });

    final bridge = BackgroundAiServiceBridge(
      channel: channel,
      supportsPlatformOverride: true,
    );
    addTearDown(bridge.dispose);

    await bridge.initialize();

    await expectLater(
      bridge.actionStream,
      emits(BackgroundAiServiceAction.pause),
    );
    expect(
      calls,
      containsAll(<String>[
        'initializeBackgroundDrainService',
        'consumeInitialBackgroundDrainAction',
      ]),
    );
  });

  test('starts, updates, and stops the native drain notification', () async {
    final calls = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      if (call.method == 'startBackgroundDrainNotification' ||
          call.method == 'updateBackgroundDrainNotification') {
        return <String, Object?>{
          'confirmed': true,
          'code': call.method.startsWith('start') ? 'started' : 'updated',
        };
      }
      return null;
    });

    final bridge = BackgroundAiServiceBridge(
      channel: channel,
      supportsPlatformOverride: true,
    );
    addTearDown(bridge.dispose);

    const request = BackgroundAiServiceRequest(
      reason: 'app_hidden',
      maxTotalNotes: 3,
      remainingAdditionalStarts: 2,
      queuedCount: 1,
      activeCount: 1,
      queuePaused: false,
      deadlineEpochMillis: 123456,
      activeNoteId: 77,
    );

    await bridge.syncBackgroundDrainNotification(request);
    await bridge.syncBackgroundDrainNotification(
      const BackgroundAiServiceRequest(
        reason: 'app_hidden',
        maxTotalNotes: 3,
        remainingAdditionalStarts: 1,
        queuedCount: 0,
        activeCount: 1,
        queuePaused: true,
        deadlineEpochMillis: 123456,
        activeNoteId: 77,
        stopReason: 'thermal_pause',
      ),
    );
    await bridge.stopBackgroundDrainNotification(stopReason: 'app_resumed');

    expect(
      calls.map((call) => call.method),
      <String>[
        'startBackgroundDrainNotification',
        'updateBackgroundDrainNotification',
        'stopBackgroundDrainNotification',
      ],
    );
    expect(
      (calls.first.arguments as Map)['activeNoteId'],
      77,
    );
    expect(
      (calls[1].arguments as Map)['stopReason'],
      'thermal_pause',
    );
  });

  test('service start failure is returned and never marked visible', () async {
    var startCalls = 0;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'startBackgroundDrainNotification') {
        startCalls += 1;
        throw PlatformException(
          code: 'foreground_service_start_not_allowed',
        );
      }
      return null;
    });

    final bridge = BackgroundAiServiceBridge(
      channel: channel,
      supportsPlatformOverride: true,
    );
    addTearDown(bridge.dispose);
    const request = BackgroundAiServiceRequest(
      reason: 'app_hidden',
      maxTotalNotes: 3,
      remainingAdditionalStarts: 2,
      queuedCount: 1,
      activeCount: 1,
      queuePaused: false,
      deadlineEpochMillis: 123456,
      activeNoteId: 77,
    );

    final first = await bridge.syncBackgroundDrainNotification(request);
    final second = await bridge.syncBackgroundDrainNotification(request);

    expect(first.confirmed, isFalse);
    expect(first.code, 'foreground_service_start_not_allowed');
    expect(second.confirmed, isFalse);
    expect(startCalls, 2);
  });

  test('disabled startup clears notification without initializing service',
      () async {
    final calls = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return null;
    });

    final bridge = BackgroundAiServiceBridge(
      channel: channel,
      supportsPlatformOverride: true,
    );
    addTearDown(bridge.dispose);

    await bridge.clearDisabledStartupNotification();

    expect(
      calls.map((call) => call.method).toList(growable: false),
      <String>['stopBackgroundDrainNotification'],
    );
    expect(
      (calls.single.arguments as Map)['stopReason'],
      'ai_disabled_startup',
    );
  });

  test('native timeout is surfaced as a fail-closed action', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (_) async => null);
    final bridge = BackgroundAiServiceBridge(
      channel: channel,
      supportsPlatformOverride: true,
    );
    addTearDown(bridge.dispose);
    await bridge.initialize();

    final timeoutAction = expectLater(
      bridge.actionStream,
      emits(BackgroundAiServiceAction.timeout),
    );
    await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .handlePlatformMessage(
      channel.name,
      const StandardMethodCodec().encodeMethodCall(
        const MethodCall(
          'onBackgroundDrainAction',
          <String, Object?>{'action': 'timeout'},
        ),
      ),
      (_) {},
    );
    await timeoutAction;
  });
}
