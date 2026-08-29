import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/platform/android_managed_model_download_bridge.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('mindflow/managed_model_downloads');

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('reads the active Android metered-network state', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'isActiveNetworkMetered');
      return true;
    });
    final bridge = AndroidManagedModelDownloadBridge(
      channel: channel,
      supportsPlatformOverride: true,
    );

    expect(await bridge.isActiveNetworkMetered(), isTrue);
  });

  test('passes explicit metered consent to Android for one download', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'enqueueManagedModelDownload');
      expect(call.arguments, containsPair('allowMetered', true));
      return <String, Object?>{
        'downloadId': 41,
        'stagingPath': '/tmp/model.download',
      };
    });
    final bridge = AndroidManagedModelDownloadBridge(
      channel: channel,
      supportsPlatformOverride: true,
    );

    final queued = await bridge.enqueueDownload(
      modelId: 'model',
      displayName: 'QtO Pro AI',
      downloadUrl: 'https://models.example/model.bin',
      fileName: 'model.bin',
      allowMetered: true,
    );

    expect(queued?.downloadId, 41);
  });
}
