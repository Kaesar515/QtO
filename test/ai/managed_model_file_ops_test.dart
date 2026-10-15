import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/ai/managed_model_file_ops.dart';

void main() {
  late Directory tempDir;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('qto_model_file_ops_');
  });
  tearDown(() async => tempDir.delete(recursive: true));

  test('worker hashes exact bytes and reports completed progress', () async {
    final bytes = List<int>.generate(256 * 1024, (index) => index % 251);
    final file = File('${tempDir.path}/model.bin');
    await file.writeAsBytes(bytes);
    final progress = <int>[];
    final digest = await computeManagedModelSha256(
      file.path,
      onProgress: progress.add,
    );
    expect(digest, sha256.convert(bytes).toString());
    expect(progress, isNotEmpty);
    expect(progress.last, bytes.length);
    expect(progress, orderedEquals([...progress]..sort()));
  });

  test('worker propagates a missing artifact without leaving a pending future',
      () async {
    await expectLater(
      computeManagedModelSha256('${tempDir.path}/missing.bin'),
      throwsA(isA<FileSystemException>()),
    );
  });

  test('copy preserves source and replaces an interrupted temporary file',
      () async {
    final bytes = List<int>.generate(128 * 1024, (index) => index % 251);
    final source = File('${tempDir.path}/source.bin');
    final target = File('${tempDir.path}/model.bin.download');
    await source.writeAsBytes(bytes);
    await target.writeAsBytes(List<int>.filled(bytes.length * 2, 0));
    final progress = <int>[];
    await copyManagedModelFile(source.path, target.path,
        onProgress: progress.add);
    expect(await source.readAsBytes(), bytes);
    expect(await target.readAsBytes(), bytes);
    expect(progress.last, bytes.length);
  });

  test('failed copy preserves completed source for another local attempt',
      () async {
    final source = File('${tempDir.path}/source.bin');
    await source.writeAsBytes([1, 2, 3, 4]);
    final targetDirectory = Directory('${tempDir.path}/target')..createSync();
    await expectLater(
      copyManagedModelFile(source.path, targetDirectory.path),
      throwsA(isA<FileSystemException>()),
    );
    expect(await source.readAsBytes(), [1, 2, 3, 4]);
  });
}
