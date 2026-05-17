import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

final appDiagnosticsServiceProvider = Provider<AppDiagnosticsService>((ref) {
  return AppDiagnosticsService.instance;
});

class AppDiagnosticEventRecord {
  const AppDiagnosticEventRecord({
    required this.timestamp,
    required this.scope,
    required this.event,
    required this.data,
  });

  final DateTime timestamp;
  final String scope;
  final String event;
  final Map<String, Object?> data;
}

class AppDiagnosticsService {
  AppDiagnosticsService._();

  static final AppDiagnosticsService instance = AppDiagnosticsService._();

  static const String _diagnosticsDirectoryName = 'diagnostics';
  static const String _appLogFileName = 'mindflow_diagnostics.md';
  static const String _nativeAiLogFileName = 'ai_diagnostics.log';
  static const String _dangerousOperationMarkerFileName =
      'runtime_operation_marker.json';
  static const String _appSessionSnapshotFileName = 'app_session_snapshot.json';
  static const int _maxStringLength = 24000;
  static const int _forceFlushEveryEntries = 20;
  static const int _maxRecentEvents = 400;

  Future<File>? _logFileFuture;
  Future<void> _writeQueue = Future<void>.value();
  bool _headerWritten = false;
  int _pendingUnflushedWrites = 0;
  final List<AppDiagnosticEventRecord> _recentEvents =
      <AppDiagnosticEventRecord>[];
  Map<String, Object?>? _lastRecoveredDangerousOperation;
  Map<String, Object?>? _lastRecoveredAppSessionSnapshot;

  Map<String, Object?>? get lastRecoveredDangerousOperation =>
      _lastRecoveredDangerousOperation == null
          ? null
          : Map<String, Object?>.unmodifiable(_lastRecoveredDangerousOperation!);

  Map<String, Object?>? get lastRecoveredAppSessionSnapshot =>
      _lastRecoveredAppSessionSnapshot == null
          ? null
          : Map<String, Object?>.unmodifiable(_lastRecoveredAppSessionSnapshot!);

  Future<void> initialize() async {
    await _ensureLogFile();
    await logEvent(
      scope: 'diagnostics',
      event: 'initialized',
      data: <String, Object?>{'temporary_feature': true, 'remove_later': true},
    );
  }

  Future<String> getCurrentLogPath() async {
    return (await _ensureLogFile()).path;
  }

  Future<void> logEvent({
    required String scope,
    required String event,
    String? message,
    Map<String, Object?>? data,
  }) async {
    final now = DateTime.now();
    final entry = StringBuffer()
      ..writeln('## ${now.toIso8601String()} [$scope/$event]');

    final resolvedMessage = message?.trim();
    if (resolvedMessage != null && resolvedMessage.isNotEmpty) {
      entry
        ..writeln()
        ..writeln(resolvedMessage);
    }

    final sanitized = _sanitizeMap(data);
    _storeRecentEvent(
      AppDiagnosticEventRecord(
        timestamp: now,
        scope: scope,
        event: event,
        data: sanitized,
      ),
    );
    if (sanitized.isNotEmpty) {
      entry
        ..writeln()
        ..writeln('```json')
        ..writeln(const JsonEncoder.withIndent('  ').convert(sanitized))
        ..writeln('```');
    }

    entry.writeln();
    await _append(entry.toString());
  }

  List<AppDiagnosticEventRecord> recentEvents({
    String? scope,
    String? event,
  }) {
    return _recentEvents.where((record) {
      if (scope != null && record.scope != scope) {
        return false;
      }
      if (event != null && record.event != event) {
        return false;
      }
      return true;
    }).toList(growable: false);
  }

  Future<void> logError({
    required String scope,
    required String event,
    required Object error,
    StackTrace? stackTrace,
    Map<String, Object?>? data,
  }) async {
    final payload = <String, Object?>{
      ...?data,
      'error': '$error',
      if (stackTrace != null) 'stackTrace': _truncate('$stackTrace'),
    };
    await logEvent(
      scope: scope,
      event: event,
      message: 'Temporary diagnostics captured an error.',
      data: payload,
    );
  }

  Future<String> exportCombinedLog() async {
    try {
      await _writeQueue;
    } catch (_) {
      // Export should still continue if a best-effort diagnostics append failed.
    }

    final supportDir = await _resolveSupportDirectory();
    final diagnosticsDir = Directory(
      p.join(supportDir.path, _diagnosticsDirectoryName),
    );
    await diagnosticsDir.create(recursive: true);

    final appLogFile = await _ensureLogFile();
    final nativeAiLogFile = File(
      p.join(supportDir.path, 'models', _nativeAiLogFileName),
    );
    final appLogExists = await appLogFile.exists();
    final nativeAiLogExists = await nativeAiLogFile.exists();
    final appLogBytes = appLogExists ? await appLogFile.length() : 0;
    final nativeAiLogBytes =
        nativeAiLogExists ? await nativeAiLogFile.length() : 0;
    final deviceContext = deviceContextSnapshot();

    final timestamp = DateTime.now()
        .toIso8601String()
        .replaceAll(':', '-')
        .replaceAll('.', '-');
    final exportFile = File(
      p.join(diagnosticsDir.path, 'mindflow_diagnostics_export_$timestamp.md'),
    );

    final exportBuffer = StringBuffer()
      ..writeln('# QtO Temporary Diagnostics Export')
      ..writeln()
      ..writeln(
        '> Temporary debugging feature. Remove after the current AI/UI regression investigation is finished.',
      )
      ..writeln()
      ..writeln('- Generated: ${DateTime.now().toIso8601String()}')
      ..writeln('- App log path: ${appLogFile.path}')
      ..writeln('- Native AI log path: ${nativeAiLogFile.path}')
      ..writeln()
      ..writeln('## Export Snapshot')
      ..writeln()
      ..writeln('- Device manufacturer: ${deviceContext['manufacturer'] ?? 'unknown'}')
      ..writeln('- Device brand: ${deviceContext['brand'] ?? 'unknown'}')
      ..writeln('- Device model: ${deviceContext['model'] ?? 'unknown'}')
      ..writeln('- Device codename: ${deviceContext['device'] ?? 'unknown'}')
      ..writeln('- Device product: ${deviceContext['product'] ?? 'unknown'}')
      ..writeln('- Device hardware: ${deviceContext['hardware'] ?? 'unknown'}')
      ..writeln('- Android SDK: ${deviceContext['sdkInt'] ?? 'unknown'}')
      ..writeln('- Supported ABIs: ${((deviceContext['supportedAbis'] as List?) ?? const <Object>[]).join(', ')}')
      ..writeln('- Build fingerprint: ${deviceContext['fingerprint'] ?? 'unknown'}')
      ..writeln('- Process session: ${deviceContext['processSessionId'] ?? 'unknown'}')
      ..writeln('- Process ID: ${deviceContext['processId'] ?? 'unknown'}')
      ..writeln('- App log exists: ${appLogExists ? 'yes' : 'no'}')
      ..writeln('- App log bytes: $appLogBytes')
      ..writeln('- Native AI log exists: ${nativeAiLogExists ? 'yes' : 'no'}')
      ..writeln('- Native AI log bytes: $nativeAiLogBytes')
      ..writeln()
      ..writeln('## App Diagnostics Log')
      ..writeln();

    if (appLogExists) {
      exportBuffer.writeln(await appLogFile.readAsString());
    } else {
      exportBuffer.writeln('_App diagnostics log file was not found._');
    }

    exportBuffer
      ..writeln()
      ..writeln('## Native AI Diagnostics Log')
      ..writeln();

    if (nativeAiLogExists) {
      exportBuffer.writeln('```text');
      exportBuffer.writeln(await nativeAiLogFile.readAsString());
      exportBuffer.writeln('```');
    } else {
      exportBuffer.writeln('_Native AI diagnostics log file was not found._');
    }

    await exportFile.writeAsString(exportBuffer.toString(), flush: true);
    await logEvent(
      scope: 'diagnostics',
      event: 'export_created',
      data: <String, Object?>{
        'exportPath': exportFile.path,
        'appLogPath': appLogFile.path,
        'appLogExists': appLogExists,
        'appLogBytes': appLogBytes,
        'nativeAiLogPath': nativeAiLogFile.path,
        'nativeAiLogExists': nativeAiLogExists,
        'nativeAiLogBytes': nativeAiLogBytes,
      },
    );
    return exportFile.path;
  }

  Future<void> clearTemporaryDiagnostics() async {
    try {
      await _writeQueue;
    } catch (_) {
      // A previous best-effort diagnostics write failed; clearing should still
      // continue so user data removal is not blocked by logging.
    }

    final supportDir = await _resolveSupportDirectory();
    final diagnosticsDir = Directory(
      p.join(supportDir.path, _diagnosticsDirectoryName),
    );
    final nativeAiLogFile = File(
      p.join(supportDir.path, 'models', _nativeAiLogFileName),
    );

    if (await diagnosticsDir.exists()) {
      await diagnosticsDir.delete(recursive: true);
    }
    if (await nativeAiLogFile.exists()) {
      await nativeAiLogFile.delete();
    }

    _logFileFuture = null;
    _writeQueue = Future<void>.value();
    _headerWritten = false;
    _pendingUnflushedWrites = 0;
    await _ensureLogFile();
    await logEvent(
      scope: 'diagnostics',
      event: 'cleared',
      data: const <String, Object?>{
        'appLogCleared': true,
        'nativeAiLogCleared': true,
      },
    );
  }

  Future<void> beginDangerousOperation({
    required String operation,
    required String scope,
    Map<String, Object?>? data,
  }) async {
    setAppSessionContext(<String, Object?>{
      'activeDangerousOperation': operation,
      'activeDangerousOperationScope': scope,
      if (data != null && data.isNotEmpty)
        'activeDangerousOperationData': _sanitizeMap(data),
    });
    final marker = <String, Object?>{
      'operation': operation,
      'scope': scope,
      'startedAt': DateTime.now().toIso8601String(),
      'processContext': deviceContextSnapshot(
        fallbackData: <String, Object?>{
          'processId': pid,
        },
      ),
      if (data != null && data.isNotEmpty) 'data': _sanitizeMap(data),
    };
    final file = await _dangerousOperationMarkerFile();
    await file.writeAsString(jsonEncode(marker), flush: true);
  }

  Future<void> endDangerousOperation() async {
    clearAppSessionContextKeys(const <String>[
      'activeDangerousOperation',
      'activeDangerousOperationScope',
      'activeDangerousOperationData',
    ]);
    final file = await _dangerousOperationMarkerFile();
    if (await file.exists()) {
      await file.delete();
    }
  }

  Future<Map<String, Object?>?> recoverUnfinishedDangerousOperation() async {
    final file = await _dangerousOperationMarkerFile();
    if (!await file.exists()) {
      _lastRecoveredDangerousOperation = null;
      return null;
    }
    try {
      final raw = await file.readAsString();
      if (raw.trim().isEmpty) {
        await file.delete();
        _lastRecoveredDangerousOperation = null;
        return null;
      }
      final decoded = jsonDecode(raw);
      if (decoded is! Map) {
        await file.delete();
        _lastRecoveredDangerousOperation = null;
        return null;
      }
      final marker = <String, Object?>{
        for (final entry in decoded.entries)
          '${entry.key}': _sanitizeValue(entry.value),
      };
      _lastRecoveredDangerousOperation = marker;
      await file.delete();
      await logEvent(
        scope: 'diagnostics',
        event: 'recovered_unfinished_runtime_operation',
        data: marker,
      );
      return Map<String, Object?>.unmodifiable(marker);
    } catch (error, stackTrace) {
      await logError(
        scope: 'diagnostics',
        event: 'recover_unfinished_runtime_operation_failed',
        error: error,
        stackTrace: stackTrace,
      );
      try {
        await file.delete();
      } catch (_) {}
      _lastRecoveredDangerousOperation = null;
      return null;
    }
  }

  Future<void> recordAppSessionSnapshot({
    required String phase,
    Map<String, Object?>? data,
  }) async {
    final marker = <String, Object?>{
      ...deviceContextSnapshot(fallbackData: <String, Object?>{'processId': pid}),
      ...appSessionContextSnapshot(),
      'phase': phase,
      'capturedAt': DateTime.now().toIso8601String(),
      ..._sanitizeMap(data),
    };
    final file = await _appSessionSnapshotFile();
    await file.writeAsString(jsonEncode(marker), flush: true);
  }

  Future<Map<String, Object?>?> recoverPreviousAppSessionSnapshot() async {
    final file = await _appSessionSnapshotFile();
    if (!await file.exists()) {
      _lastRecoveredAppSessionSnapshot = null;
      return null;
    }
    try {
      final raw = await file.readAsString();
      if (raw.trim().isEmpty) {
        await file.delete();
        _lastRecoveredAppSessionSnapshot = null;
        return null;
      }
      final decoded = jsonDecode(raw);
      if (decoded is! Map) {
        await file.delete();
        _lastRecoveredAppSessionSnapshot = null;
        return null;
      }
      final previousSnapshot = <String, Object?>{
        for (final entry in decoded.entries)
          '${entry.key}': _sanitizeValue(entry.value),
      };
      final currentContext = deviceContextSnapshot(
        fallbackData: <String, Object?>{'processId': pid},
      );
      final recovered = <String, Object?>{
        'recoveryKind': _classifyAppSessionRecovery(
          previousSnapshot: previousSnapshot,
          currentContext: currentContext,
        ),
        'currentProcessId': currentContext['processId'],
        'currentProcessSessionId': currentContext['processSessionId'],
        'previousSnapshot': previousSnapshot,
      };
      _lastRecoveredAppSessionSnapshot = recovered;
      await file.delete();
      await logEvent(
        scope: 'diagnostics',
        event: 'recovered_previous_app_session',
        data: recovered,
      );
      return Map<String, Object?>.unmodifiable(recovered);
    } catch (error, stackTrace) {
      await logError(
        scope: 'diagnostics',
        event: 'recover_previous_app_session_failed',
        error: error,
        stackTrace: stackTrace,
      );
      try {
        await file.delete();
      } catch (_) {}
      _lastRecoveredAppSessionSnapshot = null;
      return null;
    }
  }

  Future<File> _ensureLogFile() async {
    final existingFuture = _logFileFuture;
    if (existingFuture != null) {
      final existingFile = await existingFuture;
      if (await _ensureWritableLogFile(existingFile)) {
        return existingFile;
      }
      _resetLogFileState();
    }

    final createdFile = await (_logFileFuture ??= _createLogFile());
    if (await _ensureWritableLogFile(createdFile)) {
      return createdFile;
    }

    _resetLogFileState();
    return _logFileFuture ??= _createLogFile();
  }

  Future<File> _createLogFile() async {
    final supportDir = await _resolveSupportDirectory();
    final diagnosticsDir = Directory(
      p.join(supportDir.path, _diagnosticsDirectoryName),
    );
    await diagnosticsDir.create(recursive: true);
    final logFile = File(p.join(diagnosticsDir.path, _appLogFileName));
    if (!await logFile.exists()) {
      await logFile.create(recursive: true);
    }
    if (!_headerWritten) {
      final currentContent = await logFile.readAsString();
      if (currentContent.trim().isEmpty) {
        await logFile.writeAsString(
          [
            '# QtO Temporary Diagnostics Log',
            '',
            '> Temporary debugging feature. Remove after the current AI/UI regression investigation is finished.',
            '',
          ].join('\n'),
          flush: true,
        );
      }
      _headerWritten = true;
    }
    return logFile;
  }

  Future<bool> _ensureWritableLogFile(File file) async {
    try {
      if (!await file.parent.exists()) {
        return false;
      }
      if (!await file.exists()) {
        await file.create(recursive: true);
        _headerWritten = false;
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<Directory> _resolveSupportDirectory() async {
    try {
      return await getApplicationSupportDirectory();
    } catch (_) {
      final fallback = Directory(
        p.join(Directory.systemTemp.path, 'mindflow_diagnostics_fallback'),
      );
      await fallback.create(recursive: true);
      return fallback;
    }
  }

  Future<File> _dangerousOperationMarkerFile() async {
    final supportDir = await _resolveSupportDirectory();
    final diagnosticsDir = Directory(
      p.join(supportDir.path, _diagnosticsDirectoryName),
    );
    await diagnosticsDir.create(recursive: true);
    return File(
      p.join(diagnosticsDir.path, _dangerousOperationMarkerFileName),
    );
  }

  Future<File> _appSessionSnapshotFile() async {
    final supportDir = await _resolveSupportDirectory();
    final diagnosticsDir = Directory(
      p.join(supportDir.path, _diagnosticsDirectoryName),
    );
    await diagnosticsDir.create(recursive: true);
    return File(
      p.join(diagnosticsDir.path, _appSessionSnapshotFileName),
    );
  }

  Future<void> _append(String content) async {
    _writeQueue = _writeQueue.then((_) async {
      var file = await _ensureLogFile();
      _pendingUnflushedWrites += 1;
      final shouldFlush = _pendingUnflushedWrites >= _forceFlushEveryEntries;
      try {
        await file.writeAsString(
          content,
          mode: FileMode.append,
          flush: shouldFlush,
        );
      } on FileSystemException {
        _resetLogFileState();
        file = await _ensureLogFile();
        await file.writeAsString(
          content,
          mode: FileMode.append,
          flush: shouldFlush,
        );
      }
      if (shouldFlush) {
        _pendingUnflushedWrites = 0;
      }
    }).catchError((Object error, StackTrace stackTrace) {
      debugPrint('Diagnostics log append failed: $error');
      debugPrint('$stackTrace');
    });
    return _writeQueue;
  }

  void _resetLogFileState() {
    _logFileFuture = null;
    _headerWritten = false;
    _pendingUnflushedWrites = 0;
  }

  void _storeRecentEvent(AppDiagnosticEventRecord record) {
    _recentEvents.add(record);
    if (_recentEvents.length > _maxRecentEvents) {
      _recentEvents.removeRange(0, _recentEvents.length - _maxRecentEvents);
    }
  }

  Map<String, Object?> _sanitizeMap(Map<String, Object?>? data) {
    if (data == null || data.isEmpty) {
      return const <String, Object?>{};
    }
    return <String, Object?>{
      for (final entry in data.entries) entry.key: _sanitizeValue(entry.value),
    };
  }

  Object? _sanitizeValue(Object? value) {
    if (value == null || value is num || value is bool) {
      return value;
    }
    if (value is String) {
      return _truncate(value);
    }
    if (value is DateTime) {
      return value.toIso8601String();
    }
    if (value is Enum) {
      return value.name;
    }
    if (value is Map) {
      return <String, Object?>{
        for (final entry in value.entries)
          '${entry.key}': _sanitizeValue(entry.value),
      };
    }
    if (value is Iterable) {
      return value.map(_sanitizeValue).toList(growable: false);
    }
    return _truncate('$value');
  }

  String _truncate(String value) {
    if (value.length <= _maxStringLength) {
      return value;
    }
    return '${value.substring(0, _maxStringLength)}\n...[truncated ${value.length - _maxStringLength} chars]';
  }

  String _classifyAppSessionRecovery({
    required Map<String, Object?> previousSnapshot,
    required Map<String, Object?> currentContext,
  }) {
    final previousProcessId = _intValue(previousSnapshot['processId']);
    final currentProcessId = _intValue(currentContext['processId']);
    final previousProcessSessionId =
        previousSnapshot['processSessionId']?.toString();
    final currentProcessSessionId =
        currentContext['processSessionId']?.toString();
    if (previousProcessId == null ||
        currentProcessId == null ||
        previousProcessId != currentProcessId) {
      return 'process_restart';
    }
    if (previousProcessSessionId == currentProcessSessionId) {
      return 'same_session_reentry';
    }
    final previousLifecycleState =
        previousSnapshot['lastLifecycleState']?.toString();
    if (previousLifecycleState == 'inactive' ||
        previousLifecycleState == 'hidden' ||
        previousLifecycleState == 'paused') {
      return 'activity_recreation_same_process';
    }
    return 'flutter_rebootstrap_same_process';
  }

  int? _intValue(Object? value) {
    if (value is int) {
      return value;
    }
    if (value is num) {
      return value.toInt();
    }
    return int.tryParse('$value');
  }
}

final Expando<Map<String, Object?>> _uiContextExpando =
    Expando<Map<String, Object?>>('app_diagnostics_ui_context');
final Expando<Map<String, Object?>> _deviceContextExpando =
    Expando<Map<String, Object?>>('app_diagnostics_device_context');
final Expando<Map<String, Object?>> _appSessionContextExpando =
    Expando<Map<String, Object?>>('app_diagnostics_app_session_context');

extension AppDiagnosticsUiContextSnapshot on AppDiagnosticsService {
  void setUiContext(Map<String, Object?> data) {
    _uiContextExpando[this] = Map<String, Object?>.unmodifiable(
      _sanitizeMap(data),
    );
  }

  Map<String, Object?> uiContextSnapshot({
    Map<String, Object?>? fallbackData,
  }) {
    final stored = _uiContextExpando[this] ?? const <String, Object?>{};
    final fallback = fallbackData == null
        ? const <String, Object?>{}
        : _sanitizeMap(fallbackData);
    return Map<String, Object?>.unmodifiable(<String, Object?>{
      ...fallback,
      ...stored,
    });
  }

  void setDeviceContext(Map<String, Object?> data) {
    _deviceContextExpando[this] = Map<String, Object?>.unmodifiable(
      _sanitizeMap(data),
    );
  }

  Map<String, Object?> deviceContextSnapshot({
    Map<String, Object?>? fallbackData,
  }) {
    final stored = _deviceContextExpando[this] ?? const <String, Object?>{};
    final fallback = fallbackData == null
        ? const <String, Object?>{}
        : _sanitizeMap(fallbackData);
    return Map<String, Object?>.unmodifiable(<String, Object?>{
      ...fallback,
      ...stored,
    });
  }

  void setAppSessionContext(Map<String, Object?> data) {
    final previous = _appSessionContextExpando[this] ?? const <String, Object?>{};
    _appSessionContextExpando[this] = Map<String, Object?>.unmodifiable(
      <String, Object?>{
        ...previous,
        ..._sanitizeMap(data),
      },
    );
  }

  void clearAppSessionContextKeys(Iterable<String> keys) {
    final previous = _appSessionContextExpando[this];
    if (previous == null || previous.isEmpty) {
      return;
    }
    final next = Map<String, Object?>.from(previous);
    for (final key in keys) {
      next.remove(key);
    }
    _appSessionContextExpando[this] = Map<String, Object?>.unmodifiable(next);
  }

  Map<String, Object?> appSessionContextSnapshot({
    Map<String, Object?>? fallbackData,
  }) {
    final stored = _appSessionContextExpando[this] ?? const <String, Object?>{};
    final fallback = fallbackData == null
        ? const <String, Object?>{}
        : _sanitizeMap(fallbackData);
    return Map<String, Object?>.unmodifiable(<String, Object?>{
      ...fallback,
      ...stored,
    });
  }
}
