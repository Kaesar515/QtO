import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/ai/model_install_source.dart';
import 'package:mind_flow/ai/model_presentation.dart';
import 'package:mind_flow/database/app_database.dart';

AiManagedModel _model({
  required String modelId,
  required String displayName,
  required String installState,
  int expectedSizeBytes = 1,
}) {
  final now = DateTime.utc(2026, 5, 22);
  return AiManagedModel(
    modelId: modelId,
    displayName: displayName,
    modelFileName: '$modelId.litertlm',
    quantization: 'LiteRT-LM',
    runtimeCompatibilityVersion: 'phase8-gemma-v4',
    installSource: AiModelInstallSource.appManagedDownload,
    artifactManifestJson: '{}',
    expectedSizeBytes: expectedSizeBytes,
    installState: installState,
    isActive: false,
    isUserPreferred: false,
    isPreinstalled: false,
    downloadRetryCount: 0,
    createdAt: now,
    updatedAt: now,
  );
}

void main() {
  test('release prompt is required when no model is ready', () {
    final models = [
      _model(
        modelId: qtoProModelId,
        displayName: 'QtO Pro AI',
        installState: 'not_downloaded',
      ),
      _model(
        modelId: qtoBaseModelId,
        displayName: 'QtO Base AI',
        installState: 'not_downloaded',
      ),
    ];

    expect(releaseModelInstallPromptRequired(models), isTrue);
  });

  test('release prompt stops once one model is ready', () {
    final models = [
      _model(
        modelId: qtoProModelId,
        displayName: 'QtO Pro AI',
        installState: 'ready',
      ),
      _model(
        modelId: qtoBaseModelId,
        displayName: 'QtO Base AI',
        installState: 'not_downloaded',
      ),
    ];

    expect(releaseModelInstallPromptRequired(models), isFalse);
  });

  test('formats managed model sizes in decimal GB for release copy', () {
    expect(formatManagedModelSizeGb(2588147712), '2.59 GB');
    expect(formatManagedModelSizeGb(584417280), '0.58 GB');
  });
}
