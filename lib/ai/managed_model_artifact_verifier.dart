import 'dart:convert';
import 'dart:io';

import 'package:mind_flow/ai/managed_model_file_ops.dart';
import 'package:path/path.dart' as p;

const _verificationStampVersion = 1;
final _sha256Pattern = RegExp(r'^sha256:([0-9a-f]{64})$');

class ManagedModelIntegrityException implements Exception {
  const ManagedModelIntegrityException(this.code, this.message);

  final String code;
  final String message;

  @override
  String toString() => 'ManagedModelIntegrityException($code): $message';
}

String requireManagedModelSha256(String? checksum) {
  final normalized = checksum?.trim().toLowerCase() ?? '';
  final match = _sha256Pattern.firstMatch(normalized);
  if (match == null) {
    throw const ManagedModelIntegrityException(
      'checksum_metadata_invalid',
      'This managed AI model is missing a valid SHA-256 identity.',
    );
  }
  return match.group(1)!;
}

class ManagedModelArtifactSpec {
  const ManagedModelArtifactSpec({
    required this.modelId,
    required this.fileName,
    required this.runtimeCompatibilityVersion,
    required this.expectedSizeBytes,
    required this.checksum,
  });

  final String modelId;
  final String fileName;
  final String runtimeCompatibilityVersion;
  final int expectedSizeBytes;
  final String? checksum;
}

class VerifiedManagedModelArtifact {
  const VerifiedManagedModelArtifact({
    required this.sha256,
    required this.sizeBytes,
    required this.modifiedMilliseconds,
    required this.usedCachedVerification,
  });

  final String sha256;
  final int sizeBytes;
  final int modifiedMilliseconds;
  final bool usedCachedVerification;
}

class ManagedModelArtifactVerifier {
  const ManagedModelArtifactVerifier({this.onProgress});

  final void Function(String modelId, int bytes, int totalBytes)? onProgress;

  Future<VerifiedManagedModelArtifact> verify({
    required ManagedModelArtifactSpec spec,
    required String filePath,
    required List<String> trustedRootPaths,
    bool reuseCachedVerification = true,
    bool deleteInvalidArtifact = false,
  }) async {
    final expectedSha256 = requireManagedModelSha256(spec.checksum);
    if (spec.expectedSizeBytes <= 0) {
      throw const ManagedModelIntegrityException(
        'size_metadata_invalid',
        'This managed AI model is missing a valid expected size.',
      );
    }

    final file = File(filePath);
    if (!await file.exists()) {
      throw const ManagedModelIntegrityException(
        'artifact_missing',
        'The managed AI model artifact is missing.',
      );
    }
    final canonicalPath = await file.resolveSymbolicLinks();
    if (!await _isInsideTrustedRoot(canonicalPath, trustedRootPaths)) {
      throw const ManagedModelIntegrityException(
        'path_untrusted',
        'The managed AI model artifact is outside app-owned storage.',
      );
    }

    final before = await file.stat();
    if (before.size != spec.expectedSizeBytes) {
      await _cleanInvalidArtifact(
        file,
        deleteInvalidArtifact: deleteInvalidArtifact,
      );
      throw const ManagedModelIntegrityException(
        'size_mismatch',
        'The managed AI model artifact has an unexpected size.',
      );
    }

    if (reuseCachedVerification) {
      final cached = await _readVerificationStamp(
        spec: spec,
        filePath: canonicalPath,
        expectedSha256: expectedSha256,
        stat: before,
      );
      if (cached != null) {
        return cached;
      }
    }

    final actualSha256 = await computeManagedModelSha256(
      canonicalPath,
      onProgress: (bytes) => onProgress?.call(spec.modelId, bytes, before.size),
    );
    final after = await file.stat();
    if (after.size != before.size || after.modified != before.modified) {
      await _cleanInvalidArtifact(
        file,
        deleteInvalidArtifact: deleteInvalidArtifact,
      );
      throw const ManagedModelIntegrityException(
        'artifact_changed_during_verification',
        'The managed AI model artifact changed while it was being verified.',
      );
    }
    if (actualSha256 != expectedSha256) {
      await _cleanInvalidArtifact(
        file,
        deleteInvalidArtifact: deleteInvalidArtifact,
      );
      throw const ManagedModelIntegrityException(
        'checksum_mismatch',
        'The managed AI model artifact failed SHA-256 verification.',
      );
    }

    final verified = VerifiedManagedModelArtifact(
      sha256: actualSha256,
      sizeBytes: after.size,
      modifiedMilliseconds: after.modified.millisecondsSinceEpoch,
      usedCachedVerification: false,
    );
    await _writeVerificationStamp(
      spec: spec,
      filePath: canonicalPath,
      verified: verified,
    );
    return verified;
  }

  Future<void> persistVerifiedDigest({
    required ManagedModelArtifactSpec spec,
    required String filePath,
    required List<String> trustedRootPaths,
    required String verifiedSha256,
  }) async {
    final expectedSha256 = requireManagedModelSha256(spec.checksum);
    if (verifiedSha256.toLowerCase() != expectedSha256) {
      throw const ManagedModelIntegrityException(
        'checksum_mismatch',
        'The managed AI model artifact failed SHA-256 verification.',
      );
    }
    final file = File(filePath);
    if (!await file.exists()) {
      throw const ManagedModelIntegrityException(
        'artifact_missing',
        'The managed AI model artifact is missing.',
      );
    }
    final canonicalPath = await file.resolveSymbolicLinks();
    if (!await _isInsideTrustedRoot(canonicalPath, trustedRootPaths)) {
      throw const ManagedModelIntegrityException(
        'path_untrusted',
        'The managed AI model artifact is outside app-owned storage.',
      );
    }
    final stat = await file.stat();
    if (stat.size != spec.expectedSizeBytes) {
      throw const ManagedModelIntegrityException(
        'size_mismatch',
        'The managed AI model artifact has an unexpected size.',
      );
    }
    await _writeVerificationStamp(
      spec: spec,
      filePath: canonicalPath,
      verified: VerifiedManagedModelArtifact(
        sha256: expectedSha256,
        sizeBytes: stat.size,
        modifiedMilliseconds: stat.modified.millisecondsSinceEpoch,
        usedCachedVerification: false,
      ),
    );
  }

  Future<bool> _isInsideTrustedRoot(
    String canonicalPath,
    List<String> trustedRootPaths,
  ) async {
    final comparablePath = _comparablePath(canonicalPath);
    for (final rootPath in trustedRootPaths) {
      if (rootPath.trim().isEmpty) {
        continue;
      }
      final root = Directory(rootPath);
      final canonicalRoot = await root.exists()
          ? await root.resolveSymbolicLinks()
          : p.absolute(rootPath);
      final comparableRoot = _comparablePath(canonicalRoot);
      if (comparablePath.startsWith('$comparableRoot${p.separator}')) {
        return true;
      }
    }
    return false;
  }

  String _comparablePath(String value) {
    final normalized = p.normalize(p.absolute(value));
    return Platform.isWindows ? normalized.toLowerCase() : normalized;
  }

  Future<VerifiedManagedModelArtifact?> _readVerificationStamp({
    required ManagedModelArtifactSpec spec,
    required String filePath,
    required String expectedSha256,
    required FileStat stat,
  }) async {
    final stamp = File(_stampPath(filePath));
    if (!await stamp.exists()) {
      return null;
    }
    try {
      final decoded = jsonDecode(await stamp.readAsString());
      if (decoded is! Map<String, Object?> ||
          decoded['version'] != _verificationStampVersion ||
          decoded['modelId'] != spec.modelId ||
          decoded['fileName'] != spec.fileName ||
          decoded['runtimeCompatibilityVersion'] !=
              spec.runtimeCompatibilityVersion ||
          decoded['filePath'] != filePath ||
          decoded['sha256'] != expectedSha256 ||
          decoded['sizeBytes'] != stat.size ||
          decoded['modifiedMilliseconds'] !=
              stat.modified.millisecondsSinceEpoch) {
        return null;
      }
      return VerifiedManagedModelArtifact(
        sha256: expectedSha256,
        sizeBytes: stat.size,
        modifiedMilliseconds: stat.modified.millisecondsSinceEpoch,
        usedCachedVerification: true,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> _writeVerificationStamp({
    required ManagedModelArtifactSpec spec,
    required String filePath,
    required VerifiedManagedModelArtifact verified,
  }) async {
    final stamp = File(_stampPath(filePath));
    final tempStamp = File(
      '${stamp.path}.${DateTime.now().microsecondsSinceEpoch}.tmp',
    );
    await tempStamp.writeAsString(
      jsonEncode(<String, Object?>{
        'version': _verificationStampVersion,
        'modelId': spec.modelId,
        'fileName': spec.fileName,
        'runtimeCompatibilityVersion': spec.runtimeCompatibilityVersion,
        'filePath': filePath,
        'sha256': verified.sha256,
        'sizeBytes': verified.sizeBytes,
        'modifiedMilliseconds': verified.modifiedMilliseconds,
      }),
      flush: true,
    );
    if (await stamp.exists()) {
      await stamp.delete();
    }
    await tempStamp.rename(stamp.path);
  }

  Future<void> _cleanInvalidArtifact(
    File file, {
    required bool deleteInvalidArtifact,
  }) async {
    final stamp = File(_stampPath(file.path));
    if (await stamp.exists()) {
      await stamp.delete();
    }
    if (deleteInvalidArtifact && await file.exists()) {
      await file.delete();
    }
  }

  String _stampPath(String filePath) => '$filePath.qto-integrity-v1.json';
}
