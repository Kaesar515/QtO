import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/ai/ai_orchestrator.dart';
import 'package:mind_flow/ai/domain/ai_multimodal_request.dart';
import 'package:mind_flow/ai/model_catalog.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('encode/decode isolate image payload preserves multimodal inputs', () {
    final image = AiImageInput(
      path: '/tmp/sample.jpg',
      bytes: Uint8List.fromList(<int>[1, 2, 3, 4]),
      mimeType: 'image/jpeg',
      width: 64,
      height: 32,
    );

    final encoded = encodeImagesForIsolateForTesting(<AiImageInput>[image]);
    final decoded = decodeImagesFromIsolateForTesting(encoded);

    expect(decoded, hasLength(1));
    expect(decoded.single.path, image.path);
    expect(decoded.single.mimeType, image.mimeType);
    expect(decoded.single.width, image.width);
    expect(decoded.single.height, image.height);
    expect(decoded.single.bytes, orderedEquals(image.bytes));
  });

  test(
      'ensureModelIsLocal accepts the previous official Gemma 4 LiteRT artifact',
      () async {
    final tempDir = Directory.systemTemp.createTempSync(
      'mindflow_orchestrator_legacy_litert_model_',
    );
    _mockPathProvider(tempDir.path);
    addTearDown(() async {
      _clearMockPathProvider();
      await tempDir.delete(recursive: true);
    });

    final localModelFile = File(
      p.join(tempDir.path, 'models', aiGemma4LiteRtModelName),
    );
    await localModelFile.parent.create(recursive: true);
    final sink = await localModelFile.open(mode: FileMode.writeOnly);
    try {
      await sink.truncate(2583085056);
      await sink.flush();
    } finally {
      await sink.close();
    }

    final orchestrator = AiOrchestrator.detached(debugLabel: 'test');
    final resolvedPath = await orchestrator.ensureModelIsLocal(
      aiGemma4LiteRtModelName,
    );

    expect(resolvedPath, localModelFile.path);
    expect(await localModelFile.exists(), isTrue);
  });
}

void _mockPathProvider(String path) {
  _pathProviderPlatformOverride ??= PathProviderPlatform.instance;
  PathProviderPlatform.instance = _FakePathProviderPlatform(path);
  const pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(pathProviderChannel, (call) async {
    if (call.method == 'getApplicationDocumentsDirectory' ||
        call.method == 'getApplicationSupportDirectory' ||
        call.method == 'getApplicationDocumentsPath' ||
        call.method == 'getApplicationSupportPath') {
      return path;
    }
    return null;
  });
}

void _clearMockPathProvider() {
  final original = _pathProviderPlatformOverride;
  if (original != null) {
    PathProviderPlatform.instance = original;
  }
  const pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(pathProviderChannel, null);
}

PathProviderPlatform? _pathProviderPlatformOverride;

class _FakePathProviderPlatform extends PathProviderPlatform {
  _FakePathProviderPlatform(this.path);

  final String path;

  @override
  Future<String?> getApplicationDocumentsPath() async => path;

  @override
  Future<String?> getApplicationSupportPath() async => path;
}
