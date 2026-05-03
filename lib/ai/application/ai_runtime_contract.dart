class AiNativeRuntimeContractReport {
  const AiNativeRuntimeContractReport({
    required this.nativeInfoAvailable,
    required this.expectedAppRuntimeVersion,
    required this.expectedModelRuntimeVersion,
    required this.nativeRuntimeVersion,
    required this.summary,
    required this.hasMismatch,
  });

  final bool nativeInfoAvailable;
  final String expectedAppRuntimeVersion;
  final String? expectedModelRuntimeVersion;
  final String? nativeRuntimeVersion;
  final String summary;
  final bool hasMismatch;

  bool get isAligned =>
      nativeInfoAvailable &&
      !hasMismatch &&
      nativeRuntimeVersion != null &&
      nativeRuntimeVersion!.isNotEmpty;
}

AiNativeRuntimeContractReport evaluateAiNativeRuntimeContract({
  required String expectedAppRuntimeVersion,
  String? expectedModelRuntimeVersion,
  required Map<String, Object?> nativeRuntimeInfo,
}) {
  final normalizedAppVersion = expectedAppRuntimeVersion.trim();
  final normalizedModelVersion = expectedModelRuntimeVersion?.trim();
  final nativeInfoAvailable = nativeRuntimeInfo['available'] == true;
  final nativeRuntimeVersion =
      nativeRuntimeInfo['runtimeCompatibilityVersion']?.toString().trim();

  final expectedVersions = <String>{
    normalizedAppVersion,
    if (normalizedModelVersion != null && normalizedModelVersion.isNotEmpty)
      normalizedModelVersion,
  };

  if (!nativeInfoAvailable ||
      nativeRuntimeVersion == null ||
      nativeRuntimeVersion.isEmpty) {
    return AiNativeRuntimeContractReport(
      nativeInfoAvailable: nativeInfoAvailable,
      expectedAppRuntimeVersion: normalizedAppVersion,
      expectedModelRuntimeVersion: normalizedModelVersion,
      nativeRuntimeVersion: nativeRuntimeVersion,
      hasMismatch: false,
      summary:
          'Native runtime contract is unavailable, so this build cannot prove the shipped native layer matches the app contract yet.',
    );
  }

  final issues = <String>[];
  if (expectedVersions.length > 1) {
    issues.add(
      'App expects $normalizedAppVersion while the active model expects $normalizedModelVersion.',
    );
  }
  if (!expectedVersions.contains(nativeRuntimeVersion)) {
    final expectationText = expectedVersions.length == 1
        ? expectedVersions.single
        : expectedVersions.join(' / ');
    issues.add(
      'Native runtime reports $nativeRuntimeVersion while Dart expects $expectationText.',
    );
  }

  if (issues.isEmpty) {
    return AiNativeRuntimeContractReport(
      nativeInfoAvailable: true,
      expectedAppRuntimeVersion: normalizedAppVersion,
      expectedModelRuntimeVersion: normalizedModelVersion,
      nativeRuntimeVersion: nativeRuntimeVersion,
      hasMismatch: false,
      summary:
          'Runtime contract is aligned across the app, active model, and native build.',
    );
  }

  return AiNativeRuntimeContractReport(
    nativeInfoAvailable: true,
    expectedAppRuntimeVersion: normalizedAppVersion,
    expectedModelRuntimeVersion: normalizedModelVersion,
    nativeRuntimeVersion: nativeRuntimeVersion,
    hasMismatch: true,
    summary: 'Runtime contract mismatch. ${issues.join(' ')}',
  );
}
