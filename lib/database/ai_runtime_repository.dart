import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mind_flow/ai/domain/entities/ai_backend_type.dart';
import 'package:mind_flow/ai/model_install_source.dart';
import 'package:mind_flow/ai/domain/entities/ai_calibration_state.dart';
import 'package:mind_flow/ai/domain/entities/ai_litert_executor_preference.dart';
import 'package:mind_flow/ai/domain/entities/ai_performance_mode.dart';
import 'package:mind_flow/ai/model_install_state.dart';
import 'package:mind_flow/ai/model_library_catalog.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/notes_repository.dart';

final aiRuntimeRepositoryProvider = Provider<AiRuntimeRepository>((ref) {
  final db = ref.watch(databaseProvider);
  return AiRuntimeRepository(db);
});

class AiNoteRoutePolicyRecord {
  const AiNoteRoutePolicyRecord({
    required this.overrideBackend,
    required this.sourceBackend,
    required this.reason,
    required this.updatedAt,
  });

  final AiBackendType overrideBackend;
  final AiBackendType sourceBackend;
  final String reason;
  final DateTime updatedAt;
}

class AiVisionProbeRecord {
  const AiVisionProbeRecord({
    required this.passed,
    required this.runtimeCompatibilityVersion,
    required this.selectedBackend,
    required this.selectedRuntimeExecutor,
    required this.runtimeProfile,
    required this.checkedAt,
    this.failureClass,
    this.failureReason,
    this.responsePreview,
  });

  final bool passed;
  final String runtimeCompatibilityVersion;
  final AiBackendType selectedBackend;
  final String? selectedRuntimeExecutor;
  final String runtimeProfile;
  final DateTime checkedAt;
  final String? failureClass;
  final String? failureReason;
  final String? responsePreview;
}

class AiRuntimeRepository {
  AiRuntimeRepository(this.db);

  final AppDatabase db;

  Stream<List<AiManagedModel>> watchModels() {
    return (db.select(db.aiModelLibrary)
          ..orderBy([
            (t) => OrderingTerm.desc(t.isActive),
            (t) => OrderingTerm.desc(t.isPreinstalled),
            (t) => OrderingTerm.asc(t.displayName),
          ]))
        .watch();
  }

  Stream<AiManagedModel?> watchActiveModel() {
    return (db.select(db.aiModelLibrary)
          ..where((t) => t.isActive.equals(true))
          ..limit(1))
        .watchSingleOrNull();
  }

  Future<List<AiManagedModel>> getModels() {
    return (db.select(db.aiModelLibrary)
          ..orderBy([
            (t) => OrderingTerm.desc(t.isActive),
            (t) => OrderingTerm.desc(t.isPreinstalled),
            (t) => OrderingTerm.asc(t.displayName),
          ]))
        .get();
  }

  Future<AiManagedModel?> getActiveModel() {
    return (db.select(db.aiModelLibrary)
          ..where((t) => t.isActive.equals(true))
          ..limit(1))
        .getSingleOrNull();
  }

  Future<AiManagedModel?> getModelById(String modelId) {
    return (db.select(db.aiModelLibrary)
          ..where((t) => t.modelId.equals(modelId))
          ..limit(1))
        .getSingleOrNull();
  }

  Future<void> ensureBundledModelsSeeded() async {
    final existing = await getModels();
    final existingById = {
      for (final item in existing) item.modelId: item,
    };
    final definedIds = aiAllManagedModelDefinitions
        .map((definition) => definition.modelId)
        .toSet();
    final staleIds = existingById.keys
        .where((modelId) => !definedIds.contains(modelId))
        .toList(growable: false);
    if (staleIds.isNotEmpty) {
      await (db.delete(db.aiModelLibrary)
            ..where((t) => t.modelId.isIn(staleIds)))
          .go();
    }
    final existingIds = existingById.keys.toSet();
    final now = DateTime.now();

    for (final definition in aiAllManagedModelDefinitions) {
      if (existingIds.contains(definition.modelId)) {
        final current = existingById[definition.modelId]!;
        await (db.update(db.aiModelLibrary)
              ..where((t) => t.modelId.equals(definition.modelId)))
            .write(
          AiModelLibraryCompanion(
            displayName: Value(definition.displayName),
            modelFileName: Value(definition.fileName),
            quantization: Value(definition.quantization),
            runtimeCompatibilityVersion:
                Value(definition.runtimeCompatibilityVersion),
            installSource: Value(definition.installSource),
            bundledAssetPath: Value(
              definition.installSource == AiModelInstallSource.bundledAsset
                  ? definition.bundleAssetPath
                  : null,
            ),
            artifactManifestJson:
                Value(definition.encodeArtifactManifestJson()),
            checksum: Value(definition.checksum),
            expectedSizeBytes: Value(definition.expectedSizeBytes),
            installState: Value(
              definition.preinstalled
                  ? AiModelInstallState.ready
                  : current.installState,
            ),
            isUserPreferred: Value(current.isUserPreferred),
            isPreinstalled: Value(definition.preinstalled),
            downloadRetryCount: Value(current.downloadRetryCount),
            installedAt: Value(
              definition.preinstalled
                  ? (current.installedAt ?? now)
                  : current.installedAt,
            ),
            updatedAt: Value(now),
          ),
        );
        continue;
      }

      await db.into(db.aiModelLibrary).insert(
            AiModelLibraryCompanion.insert(
              modelId: definition.modelId,
              displayName: definition.displayName,
              modelFileName: definition.fileName,
              quantization: definition.quantization,
              runtimeCompatibilityVersion:
                  definition.runtimeCompatibilityVersion,
              installSource: definition.installSource,
              bundledAssetPath: Value(
                definition.installSource == AiModelInstallSource.bundledAsset
                    ? definition.bundleAssetPath
                    : null,
              ),
              artifactManifestJson: definition.encodeArtifactManifestJson(),
              checksum: Value(definition.checksum),
              expectedSizeBytes: definition.expectedSizeBytes,
              installState: Value(
                defaultInstallStateForManagedModel(definition),
              ),
              isActive: Value(definition.defaultActive),
              isUserPreferred: const Value(false),
              isPreinstalled: Value(definition.preinstalled),
              downloadRetryCount: const Value(0),
              installedAt: Value(definition.preinstalled ? now : null),
            ),
            mode: InsertMode.insertOrReplace,
          );
    }

    final activeModel = await getActiveModel();
    if (activeModel != null) {
      return;
    }

    final defaultModel = aiAllManagedModelDefinitions.firstWhere(
      (item) => item.defaultActive,
      orElse: () => aiDefaultManagedModelDefinition,
    );
    final activationCandidate = await getModelById(defaultModel.modelId) ??
        await (db.select(db.aiModelLibrary)..limit(1)).getSingleOrNull();
    if (activationCandidate != null) {
      await setActiveModel(activationCandidate.modelId);
    }
  }

  Future<void> setModelInstalled({
    required String modelId,
    required String installState,
    String? installedPath,
    DateTime? installedAt,
    Value<int?> downloadedBytes = const Value.absent(),
    Value<int?> downloadTotalBytes = const Value.absent(),
    Value<int?> downloadTaskId = const Value.absent(),
    Value<String?> downloadStagingPath = const Value.absent(),
    Value<String?> downloadStatusDetail = const Value.absent(),
    Value<int> downloadRetryCount = const Value.absent(),
  }) {
    return (db.update(db.aiModelLibrary)
          ..where((t) => t.modelId.equals(modelId)))
        .write(
      AiModelLibraryCompanion(
        installState: Value(installState),
        installedPath: Value(installedPath),
        downloadedBytes: downloadedBytes,
        downloadTotalBytes: downloadTotalBytes,
        downloadTaskId: downloadTaskId,
        downloadStagingPath: downloadStagingPath,
        downloadStatusDetail: downloadStatusDetail,
        downloadRetryCount: downloadRetryCount,
        installedAt: Value(installedAt),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<void> setModelDownloadProgress({
    required String modelId,
    required int downloadedBytes,
    int? downloadTotalBytes,
    String? downloadStatusDetail,
  }) {
    return (db.update(db.aiModelLibrary)
          ..where((t) => t.modelId.equals(modelId)))
        .write(
      AiModelLibraryCompanion(
        installState: const Value(AiModelInstallState.downloading),
        downloadedBytes: Value(downloadedBytes),
        downloadTotalBytes: Value(downloadTotalBytes),
        downloadStatusDetail: Value(downloadStatusDetail),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<void> setModelDownloadQueued({
    required String modelId,
    required int downloadTaskId,
    required String stagingPath,
    String? downloadStatusDetail,
    int? downloadRetryCount,
  }) {
    return (db.update(db.aiModelLibrary)
          ..where((t) => t.modelId.equals(modelId)))
        .write(
      AiModelLibraryCompanion(
        installState: const Value(AiModelInstallState.downloading),
        downloadedBytes: const Value(0),
        downloadTotalBytes: const Value(null),
        downloadTaskId: Value(downloadTaskId),
        downloadStagingPath: Value(stagingPath),
        downloadStatusDetail: Value(downloadStatusDetail),
        downloadRetryCount: downloadRetryCount == null
            ? const Value.absent()
            : Value(downloadRetryCount),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<AiManagedModel?> getUserPreferredModel() {
    return (db.select(db.aiModelLibrary)
          ..where((t) => t.isUserPreferred.equals(true))
          ..limit(1))
        .getSingleOrNull();
  }

  Future<void> setUserPreferredModel(String modelId) async {
    final targetModel = await getModelById(modelId);
    if (targetModel == null) {
      throw StateError('Cannot mark missing AI model as preferred: $modelId');
    }
    await db.transaction(() async {
      await db.update(db.aiModelLibrary).write(
            const AiModelLibraryCompanion(
              isUserPreferred: Value(false),
            ),
          );
      await (db.update(db.aiModelLibrary)
            ..where((t) => t.modelId.equals(modelId)))
          .write(
        AiModelLibraryCompanion(
          isUserPreferred: const Value(true),
          updatedAt: Value(DateTime.now()),
        ),
      );
    });
  }

  Future<void> clearUserPreferredModel({String? modelId}) async {
    final update = db.update(db.aiModelLibrary);
    if (modelId != null) {
      update.where((t) => t.modelId.equals(modelId));
    }
    await update.write(
      AiModelLibraryCompanion(
        isUserPreferred: const Value(false),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<void> setActiveModel(String modelId) async {
    final targetModel = await getModelById(modelId);
    if (targetModel == null) {
      throw StateError('Cannot activate missing AI model: $modelId');
    }

    await db.transaction(() async {
      await db.update(db.aiModelLibrary).write(
            const AiModelLibraryCompanion(
              isActive: Value(false),
            ),
          );
      await (db.update(db.aiModelLibrary)
            ..where((t) => t.modelId.equals(modelId)))
          .write(
        AiModelLibraryCompanion(
          isActive: const Value(true),
          updatedAt: Value(DateTime.now()),
        ),
      );
    });
  }

  Future<void> clearActiveModel() async {
    await db.update(db.aiModelLibrary).write(
          const AiModelLibraryCompanion(
            isActive: Value(false),
          ),
        );
  }

  Future<void> upsertProfile(AiRuntimeProfilesCompanion companion) async {
    final record = await (db.select(db.aiRuntimeProfiles)
          ..where(
            (t) =>
                t.deviceKey.equals(companion.deviceKey.value) &
                t.modelId.equals(companion.modelId.value) &
                t.appRuntimeVersion.equals(companion.appRuntimeVersion.value) &
                t.osVersion.equals(companion.osVersion.value) &
                t.backendType.equals(companion.backendType.value) &
                t.runtimeExecutor.equalsNullable(
                  companion.runtimeExecutor.present
                      ? companion.runtimeExecutor.value
                      : null,
                ) &
                t.runtimeProfile.equalsNullable(
                  companion.runtimeProfile.present
                      ? companion.runtimeProfile.value
                      : null,
                ),
          ))
        .getSingleOrNull();

    if (record == null) {
      await db.into(db.aiRuntimeProfiles).insert(companion);
      return;
    }

    await (db.update(db.aiRuntimeProfiles)
          ..where((t) => t.id.equals(record.id)))
        .write(companion);
  }

  Stream<List<AiRuntimeProfileRecord>> watchProfiles({
    required String deviceKey,
    required String modelId,
  }) {
    return (db.select(db.aiRuntimeProfiles)
          ..where(
            (t) => t.deviceKey.equals(deviceKey) & t.modelId.equals(modelId),
          )
          ..orderBy([
            (t) => OrderingTerm.asc(t.score),
            (t) => OrderingTerm.asc(t.backendType),
            (t) => OrderingTerm.asc(t.runtimeExecutor),
          ]))
        .watch();
  }

  Future<List<AiRuntimeProfileRecord>> getProfiles({
    required String deviceKey,
    required String modelId,
  }) {
    return (db.select(db.aiRuntimeProfiles)
          ..where(
            (t) => t.deviceKey.equals(deviceKey) & t.modelId.equals(modelId),
          )
          ..orderBy([
            (t) => OrderingTerm.asc(t.score),
            (t) => OrderingTerm.asc(t.backendType),
            (t) => OrderingTerm.asc(t.runtimeExecutor),
          ]))
        .get();
  }

  Future<void> deleteProfilesForModel({
    required String deviceKey,
    required String modelId,
  }) {
    return (db.delete(db.aiRuntimeProfiles)
          ..where(
            (t) => t.deviceKey.equals(deviceKey) & t.modelId.equals(modelId),
          ))
        .go();
  }

  Future<void> deleteSelectionForModel({
    required String deviceKey,
    required String modelId,
  }) {
    return (db.delete(db.aiRuntimeSelections)
          ..where(
            (t) => t.deviceKey.equals(deviceKey) & t.modelId.equals(modelId),
          ))
        .go();
  }

  Future<AiRuntimeSelectionRecord?> getSelection({
    required String deviceKey,
    required String modelId,
  }) {
    return (db.select(db.aiRuntimeSelections)
          ..where(
            (t) => t.deviceKey.equals(deviceKey) & t.modelId.equals(modelId),
          )
          ..limit(1))
        .getSingleOrNull();
  }

  Stream<AiRuntimeSelectionRecord?> watchSelection({
    required String deviceKey,
    required String modelId,
  }) {
    return (db.select(db.aiRuntimeSelections)
          ..where(
            (t) => t.deviceKey.equals(deviceKey) & t.modelId.equals(modelId),
          )
          ..limit(1))
        .watchSingleOrNull();
  }

  Future<void> upsertSelection({
    required String deviceKey,
    required String modelId,
    required AiBackendType selectedBackend,
    required List<AiBackendType> rankedBackends,
    required String selectionReason,
    required AiCalibrationState calibrationState,
    required String calibrationVersion,
    required AiPerformanceMode performanceMode,
    AiLiteRtExecutorPreference? selectedRuntimeExecutor,
    AiBackendType? manualOverrideBackend,
    String? lastFallbackReason,
    DateTime? lastBenchAt,
    DateTime? lastWarmAt,
  }) async {
    final existing = await getSelection(deviceKey: deviceKey, modelId: modelId);
    final rankedJson = jsonEncode(
      rankedBackends.map((item) => item.value).toList(growable: false),
    );
    final companion = AiRuntimeSelectionsCompanion(
      deviceKey: Value(deviceKey),
      modelId: Value(modelId),
      selectedBackend: Value(selectedBackend.value),
      selectedRuntimeExecutor: Value(selectedRuntimeExecutor?.value),
      rankedBackendsJson: Value(rankedJson),
      selectionReason: Value(selectionReason),
      calibrationState: Value(calibrationState.value),
      calibrationVersion: Value(calibrationVersion),
      performanceMode: Value(performanceMode.value),
      manualOverrideBackend: Value(manualOverrideBackend?.value),
      lastFallbackReason: Value(lastFallbackReason),
      lastBenchAt: Value(lastBenchAt),
      lastWarmAt: Value(lastWarmAt),
      updatedAt: Value(DateTime.now()),
    );

    if (existing == null) {
      await db.into(db.aiRuntimeSelections).insert(companion);
      return;
    }

    await (db.update(db.aiRuntimeSelections)
          ..where((t) => t.id.equals(existing.id)))
        .write(companion);
  }

  Future<void> recordEvent({
    required String deviceKey,
    required String modelId,
    AiBackendType? backendType,
    required String eventType,
    required String details,
    String? failureReason,
  }) {
    return db.into(db.aiRuntimeEvents).insert(
          AiRuntimeEventsCompanion.insert(
            deviceKey: deviceKey,
            modelId: modelId,
            backendType: Value(backendType?.value),
            eventType: eventType,
            details: details,
            failureReason: Value(failureReason),
          ),
        );
  }

  Future<AiVisionProbeRecord?> getLatestVisionProbe({
    required String deviceKey,
    required String modelId,
    required String runtimeCompatibilityVersion,
    required AiBackendType selectedBackend,
    required String runtimeProfile,
  }) async {
    return _getLatestProbe(
      deviceKey: deviceKey,
      modelId: modelId,
      runtimeCompatibilityVersion: runtimeCompatibilityVersion,
      selectedBackend: selectedBackend,
      runtimeProfile: runtimeProfile,
      successEventType: 'vision_probe_passed',
      failureEventType: 'vision_probe_failed',
    );
  }

  Future<AiVisionProbeRecord?> getLatestNoteVisionProbe({
    required String deviceKey,
    required String modelId,
    required String runtimeCompatibilityVersion,
    required AiBackendType selectedBackend,
    required String runtimeProfile,
  }) async {
    return _getLatestProbe(
      deviceKey: deviceKey,
      modelId: modelId,
      runtimeCompatibilityVersion: runtimeCompatibilityVersion,
      selectedBackend: selectedBackend,
      runtimeProfile: runtimeProfile,
      successEventType: 'note_vision_probe_passed',
      failureEventType: 'note_vision_probe_failed',
    );
  }

  Stream<AiVisionProbeRecord?> watchLatestVisionProbe({
    required String deviceKey,
    required String modelId,
    required String runtimeCompatibilityVersion,
    required AiBackendType selectedBackend,
    required String runtimeProfile,
  }) {
    return _watchLatestProbe(
      deviceKey: deviceKey,
      modelId: modelId,
      runtimeCompatibilityVersion: runtimeCompatibilityVersion,
      selectedBackend: selectedBackend,
      runtimeProfile: runtimeProfile,
      successEventType: 'vision_probe_passed',
      failureEventType: 'vision_probe_failed',
    );
  }

  Stream<AiVisionProbeRecord?> watchLatestNoteVisionProbe({
    required String deviceKey,
    required String modelId,
    required String runtimeCompatibilityVersion,
    required AiBackendType selectedBackend,
    required String runtimeProfile,
  }) {
    return _watchLatestProbe(
      deviceKey: deviceKey,
      modelId: modelId,
      runtimeCompatibilityVersion: runtimeCompatibilityVersion,
      selectedBackend: selectedBackend,
      runtimeProfile: runtimeProfile,
      successEventType: 'note_vision_probe_passed',
      failureEventType: 'note_vision_probe_failed',
    );
  }

  Future<AiVisionProbeRecord?> _getLatestProbe({
    required String deviceKey,
    required String modelId,
    required String runtimeCompatibilityVersion,
    required AiBackendType selectedBackend,
    required String runtimeProfile,
    required String successEventType,
    required String failureEventType,
  }) async {
    final events = await (db.select(db.aiRuntimeEvents)
          ..where(
            (t) =>
                t.deviceKey.equals(deviceKey) &
                t.modelId.equals(modelId) &
                t.eventType.isIn(<String>[
                  successEventType,
                  failureEventType,
                ]),
          )
          ..orderBy([
            (t) => OrderingTerm.desc(t.createdAt),
            (t) => OrderingTerm.desc(t.id),
          ]))
        .get();
    for (final event in events) {
      final decoded = _decodeVisionProbeEvent(
        event,
        runtimeCompatibilityVersion: runtimeCompatibilityVersion,
        selectedBackend: selectedBackend,
        runtimeProfile: runtimeProfile,
      );
      if (decoded != null) {
        return decoded;
      }
    }
    return null;
  }

  Stream<AiVisionProbeRecord?> _watchLatestProbe({
    required String deviceKey,
    required String modelId,
    required String runtimeCompatibilityVersion,
    required AiBackendType selectedBackend,
    required String runtimeProfile,
    required String successEventType,
    required String failureEventType,
  }) {
    return (db.select(db.aiRuntimeEvents)
          ..where(
            (t) =>
                t.deviceKey.equals(deviceKey) &
                t.modelId.equals(modelId) &
                t.eventType.isIn(<String>[
                  successEventType,
                  failureEventType,
                ]),
          )
          ..orderBy([
            (t) => OrderingTerm.desc(t.createdAt),
            (t) => OrderingTerm.desc(t.id),
          ]))
        .watch()
        .map(
          (events) {
            for (final event in events) {
              final decoded = _decodeVisionProbeEvent(
                event,
                runtimeCompatibilityVersion: runtimeCompatibilityVersion,
                selectedBackend: selectedBackend,
                runtimeProfile: runtimeProfile,
              );
              if (decoded != null) {
                return decoded;
              }
            }
            return null;
          },
        );
  }

  Future<AiNoteRoutePolicyRecord?> getLatestNoteRoutePolicy({
    required String deviceKey,
    required String modelId,
  }) async {
    final event = await (db.select(db.aiRuntimeEvents)
          ..where(
            (t) =>
                t.deviceKey.equals(deviceKey) &
                t.modelId.equals(modelId) &
                t.eventType.isIn(const <String>[
                  'note_route_policy_set',
                  'note_route_policy_cleared',
                ]),
          )
          ..orderBy([
            (t) => OrderingTerm.desc(t.createdAt),
            (t) => OrderingTerm.desc(t.id),
          ])
          ..limit(1))
        .getSingleOrNull();
    if (event == null || event.eventType == 'note_route_policy_cleared') {
      return null;
    }
    final payload = _decodeNoteRoutePolicyPayload(event.details);
    if (payload == null) {
      return null;
    }
    final overrideBackend = AiBackendType.tryFromValue(
      payload['overrideBackend'],
    );
    final sourceBackend = AiBackendType.tryFromValue(payload['sourceBackend']);
    if (overrideBackend == null || sourceBackend == null) {
      return null;
    }
    return AiNoteRoutePolicyRecord(
      overrideBackend: overrideBackend,
      sourceBackend: sourceBackend,
      reason: payload['reason']!,
      updatedAt: event.createdAt,
    );
  }

  Stream<AiNoteRoutePolicyRecord?> watchLatestNoteRoutePolicy({
    required String deviceKey,
    required String modelId,
  }) {
    return (db.select(db.aiRuntimeEvents)
          ..where(
            (t) =>
                t.deviceKey.equals(deviceKey) &
                t.modelId.equals(modelId) &
                t.eventType.isIn(const <String>[
                  'note_route_policy_set',
                  'note_route_policy_cleared',
                ]),
          )
          ..orderBy([
            (t) => OrderingTerm.desc(t.createdAt),
            (t) => OrderingTerm.desc(t.id),
          ])
          ..limit(1))
        .watchSingleOrNull()
        .map(_decodeLatestNoteRoutePolicyEvent);
  }

  Future<bool> setNoteRoutePolicy({
    required String deviceKey,
    required String modelId,
    required AiBackendType sourceBackend,
    required AiBackendType overrideBackend,
    required String reason,
  }) async {
    final existing = await getLatestNoteRoutePolicy(
      deviceKey: deviceKey,
      modelId: modelId,
    );
    if (existing != null &&
        existing.sourceBackend == sourceBackend &&
        existing.overrideBackend == overrideBackend &&
        existing.reason == reason) {
      return false;
    }
    await recordEvent(
      deviceKey: deviceKey,
      modelId: modelId,
      backendType: overrideBackend,
      eventType: 'note_route_policy_set',
      details: jsonEncode(<String, Object?>{
        'policy': 'note_route_override',
        'sourceBackend': sourceBackend.value,
        'overrideBackend': overrideBackend.value,
        'reason': reason,
      }),
    );
    return true;
  }

  Future<bool> clearNoteRoutePolicy({
    required String deviceKey,
    required String modelId,
    required String reason,
  }) async {
    final existing = await getLatestNoteRoutePolicy(
      deviceKey: deviceKey,
      modelId: modelId,
    );
    if (existing == null) {
      return false;
    }
    await recordEvent(
      deviceKey: deviceKey,
      modelId: modelId,
      eventType: 'note_route_policy_cleared',
      details: jsonEncode(<String, Object?>{
        'policy': 'note_route_override',
        'reason': reason,
      }),
    );
    return true;
  }

  Stream<List<AiRuntimeEventRecord>> watchEvents({
    required String deviceKey,
    required String modelId,
    int limit = 20,
  }) {
    return (db.select(db.aiRuntimeEvents)
          ..where(
            (t) => t.deviceKey.equals(deviceKey) & t.modelId.equals(modelId),
          )
          ..orderBy([(t) => OrderingTerm.desc(t.createdAt)])
          ..limit(limit))
        .watch();
  }

  Future<void> deleteEventsForModel({
    required String deviceKey,
    required String modelId,
  }) {
    return (db.delete(db.aiRuntimeEvents)
          ..where(
            (t) => t.deviceKey.equals(deviceKey) & t.modelId.equals(modelId),
          ))
        .go();
  }

  Map<AiBackendType, String?> decodeArtifactManifest(AiManagedModel model) {
    final decoded = jsonDecode(model.artifactManifestJson);
    if (decoded is! Map<String, dynamic>) {
      return const <AiBackendType, String?>{};
    }
    final manifest = <AiBackendType, String?>{};
    for (final entry in decoded.entries) {
      final backendType = AiBackendType.tryFromValue(entry.key);
      if (backendType == null) {
        continue;
      }
      manifest[backendType] = entry.value?.toString();
    }
    return manifest;
  }

  Map<String, String>? _decodeNoteRoutePolicyPayload(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        return null;
      }
      final overrideBackend = decoded['overrideBackend']?.toString().trim();
      final sourceBackend = decoded['sourceBackend']?.toString().trim();
      final reason = decoded['reason']?.toString().trim();
      if (overrideBackend == null ||
          overrideBackend.isEmpty ||
          sourceBackend == null ||
          sourceBackend.isEmpty ||
          reason == null ||
          reason.isEmpty) {
        return null;
      }
      return <String, String>{
        'overrideBackend': overrideBackend,
        'sourceBackend': sourceBackend,
        'reason': reason,
      };
    } catch (_) {
      return null;
    }
  }

  AiNoteRoutePolicyRecord? _decodeLatestNoteRoutePolicyEvent(
    AiRuntimeEventRecord? event,
  ) {
    if (event == null || event.eventType == 'note_route_policy_cleared') {
      return null;
    }
    final payload = _decodeNoteRoutePolicyPayload(event.details);
    if (payload == null) {
      return null;
    }
    final overrideBackend = AiBackendType.tryFromValue(
      payload['overrideBackend'],
    );
    final sourceBackend = AiBackendType.tryFromValue(payload['sourceBackend']);
    if (overrideBackend == null || sourceBackend == null) {
      return null;
    }
    return AiNoteRoutePolicyRecord(
      overrideBackend: overrideBackend,
      sourceBackend: sourceBackend,
      reason: payload['reason']!,
      updatedAt: event.createdAt,
    );
  }

  AiVisionProbeRecord? _decodeVisionProbeEvent(
    AiRuntimeEventRecord event, {
    required String runtimeCompatibilityVersion,
    required AiBackendType selectedBackend,
    required String runtimeProfile,
  }) {
    try {
      final decoded = jsonDecode(event.details);
      if (decoded is! Map<String, dynamic>) {
        return null;
      }
      final payloadRuntimeCompatibilityVersion =
          decoded['runtimeCompatibilityVersion']?.toString().trim();
      final payloadSelectedBackend = AiBackendType.tryFromValue(
        decoded['selectedBackend'],
      );
      final payloadRuntimeProfile =
          decoded['runtimeProfile']?.toString().trim() ?? '';
      if (payloadRuntimeCompatibilityVersion == null ||
          payloadRuntimeCompatibilityVersion.isEmpty ||
          payloadRuntimeCompatibilityVersion != runtimeCompatibilityVersion ||
          payloadSelectedBackend != selectedBackend ||
          payloadRuntimeProfile.isEmpty ||
          payloadRuntimeProfile != runtimeProfile) {
        return null;
      }
      final passed = decoded['passed'] == true;
      final selectedRuntimeExecutor =
          decoded['selectedRuntimeExecutor']?.toString().trim();
      final failureClass = decoded['failureClass']?.toString().trim();
      final responsePreview = decoded['responsePreview']?.toString().trim();
      return AiVisionProbeRecord(
        passed: passed,
        runtimeCompatibilityVersion: payloadRuntimeCompatibilityVersion,
        selectedBackend: payloadSelectedBackend!,
        selectedRuntimeExecutor: selectedRuntimeExecutor == null ||
                selectedRuntimeExecutor.isEmpty
            ? null
            : selectedRuntimeExecutor,
        runtimeProfile: payloadRuntimeProfile,
        checkedAt: event.createdAt,
        failureClass:
            failureClass == null || failureClass.isEmpty ? null : failureClass,
        failureReason: event.failureReason?.trim().isEmpty == true
            ? null
            : event.failureReason?.trim(),
        responsePreview:
            responsePreview == null || responsePreview.isEmpty
                ? null
                : responsePreview,
      );
    } catch (_) {
      return null;
    }
  }
}
