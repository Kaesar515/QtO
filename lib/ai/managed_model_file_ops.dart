import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:crypto/crypto.dart';

Future<String> computeManagedModelSha256(
  String filePath, {
  void Function(int bytes)? onProgress,
}) async {
  final updates = ReceivePort();
  var reportedBytes = 0;
  final subscription = updates.listen((bytes) {
    if (bytes is int) {
      reportedBytes = bytes;
      onProgress?.call(bytes);
    }
  });
  final sendPort = updates.sendPort;
  try {
    final result = await _startFileHash(filePath, sendPort);
    if (reportedBytes != result.$2) onProgress?.call(result.$2);
    return result.$1;
  } finally {
    await subscription.cancel();
    updates.close();
  }
}

Future<(String, int)> _startFileHash(String filePath, SendPort updates) =>
    Isolate.run(() => _hashFile(filePath, updates));

Future<(String, int)> _hashFile(String filePath, SendPort updates) async {
  final progress = _FileProgress(updates.send);
  final chunks = File(filePath).openRead().map((chunk) {
    progress.add(chunk.length);
    return chunk;
  });
  final digest = await sha256.bind(chunks).first;
  progress.finish();
  return (digest.toString().toLowerCase(), progress._bytes);
}

Future<void> copyManagedModelFile(
  String sourcePath,
  String targetPath, {
  void Function(int bytes)? onProgress,
}) async {
  final progress = _FileProgress(onProgress);
  final sink = File(targetPath).openWrite();
  try {
    await sink.addStream(File(sourcePath).openRead().map((chunk) {
      progress.add(chunk.length);
      return chunk;
    }));
    await sink.flush();
    progress.finish();
  } finally {
    await sink.close();
  }
}

class _FileProgress {
  _FileProgress(this.onProgress);

  final void Function(int bytes)? onProgress;
  final Stopwatch _sinceReport = Stopwatch()..start();
  int _bytes = 0;
  int _reportedBytes = 0;

  void add(int count) {
    _bytes += count;
    if (_bytes - _reportedBytes >= 16 * 1024 * 1024 ||
        _sinceReport.elapsed >= const Duration(seconds: 1)) {
      _report();
    }
  }

  void finish() {
    if (_bytes != _reportedBytes) _report();
  }

  void _report() {
    _reportedBytes = _bytes;
    _sinceReport.reset();
    onProgress?.call(_bytes);
  }
}
