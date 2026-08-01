import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/ai/managed_model_artifact_verifier.dart';

void main() {
  group('ManagedModelArtifactVerifier', () {
    late Directory tempDir;
    late ManagedModelArtifactVerifier verifier;

    setUp(() {
      tempDir = Directory.systemTemp.createTempSync(
        'qto_managed_model_verifier_',
      );
      verifier = const ManagedModelArtifactVerifier();
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('accepts a known-good digest and reuses restart verification',
        () async {
      final file = File('${tempDir.path}${Platform.pathSeparator}model.bin');
      final bytes = List<int>.generate(4096, (index) => index % 251);
      await file.writeAsBytes(bytes, flush: true);
      final spec = _specFor(bytes);

      final first = await verifier.verify(
        spec: spec,
        filePath: file.path,
        trustedRootPaths: <String>[tempDir.path],
      );
      final afterRestart = await const ManagedModelArtifactVerifier().verify(
        spec: spec,
        filePath: file.path,
        trustedRootPaths: <String>[tempDir.path],
      );

      expect(first.usedCachedVerification, isFalse);
      expect(afterRestart.usedCachedVerification, isTrue);
      expect(afterRestart.sha256, sha256.convert(bytes).toString());
    });

    test('rejects and deletes same-size bytes with the wrong digest', () async {
      final file = File('${tempDir.path}${Platform.pathSeparator}model.bin');
      const expectedBytes = <int>[1, 2, 3, 4];
      await file.writeAsBytes(const <int>[4, 3, 2, 1], flush: true);

      await expectLater(
        verifier.verify(
          spec: _specFor(expectedBytes),
          filePath: file.path,
          trustedRootPaths: <String>[tempDir.path],
          deleteInvalidArtifact: true,
        ),
        throwsA(
          isA<ManagedModelIntegrityException>().having(
            (error) => error.code,
            'code',
            'checksum_mismatch',
          ),
        ),
      );
      expect(file.existsSync(), isFalse);
    });

    test('rejects an interrupted artifact with the wrong size', () async {
      final file = File('${tempDir.path}${Platform.pathSeparator}model.bin');
      await file.writeAsBytes(const <int>[1, 2], flush: true);

      await expectLater(
        verifier.verify(
          spec: _specFor(const <int>[1, 2, 3, 4]),
          filePath: file.path,
          trustedRootPaths: <String>[tempDir.path],
        ),
        throwsA(
          isA<ManagedModelIntegrityException>().having(
            (error) => error.code,
            'code',
            'size_mismatch',
          ),
        ),
      );
    });

    test('fails closed when SHA-256 metadata is missing', () async {
      final file = File('${tempDir.path}${Platform.pathSeparator}model.bin');
      await file.writeAsBytes(const <int>[1, 2, 3, 4], flush: true);
      const spec = ManagedModelArtifactSpec(
        modelId: 'test-model',
        fileName: 'model.bin',
        runtimeCompatibilityVersion: 'test-v1',
        expectedSizeBytes: 4,
        checksum: null,
      );

      await expectLater(
        verifier.verify(
          spec: spec,
          filePath: file.path,
          trustedRootPaths: <String>[tempDir.path],
        ),
        throwsA(
          isA<ManagedModelIntegrityException>().having(
            (error) => error.code,
            'code',
            'checksum_metadata_invalid',
          ),
        ),
      );
      expect(file.existsSync(), isTrue);
    });

    test('rejects an artifact outside every app-owned root', () async {
      final trustedDir = Directory(
        '${tempDir.path}${Platform.pathSeparator}trusted',
      )..createSync();
      final file = File('${tempDir.path}${Platform.pathSeparator}model.bin');
      const bytes = <int>[1, 2, 3, 4];
      await file.writeAsBytes(bytes, flush: true);

      await expectLater(
        verifier.verify(
          spec: _specFor(bytes),
          filePath: file.path,
          trustedRootPaths: <String>[trustedDir.path],
          deleteInvalidArtifact: true,
        ),
        throwsA(
          isA<ManagedModelIntegrityException>().having(
            (error) => error.code,
            'code',
            'path_untrusted',
          ),
        ),
      );
      expect(file.existsSync(), isTrue);
    });

    test('invalidates cached proof when file metadata changes', () async {
      final file = File('${tempDir.path}${Platform.pathSeparator}model.bin');
      const bytes = <int>[7, 8, 9, 10];
      await file.writeAsBytes(bytes, flush: true);
      final spec = _specFor(bytes);
      await verifier.verify(
        spec: spec,
        filePath: file.path,
        trustedRootPaths: <String>[tempDir.path],
      );
      final originalModified = file.lastModifiedSync();
      file.setLastModifiedSync(
          originalModified.add(const Duration(seconds: 2)));

      final verifiedAgain = await verifier.verify(
        spec: spec,
        filePath: file.path,
        trustedRootPaths: <String>[tempDir.path],
      );

      expect(verifiedAgain.usedCachedVerification, isFalse);
    });
  });
}

ManagedModelArtifactSpec _specFor(List<int> bytes) {
  return ManagedModelArtifactSpec(
    modelId: 'test-model',
    fileName: 'model.bin',
    runtimeCompatibilityVersion: 'test-v1',
    expectedSizeBytes: bytes.length,
    checksum: 'sha256:${sha256.convert(bytes)}',
  );
}
