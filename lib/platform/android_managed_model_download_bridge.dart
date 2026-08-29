import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final androidManagedModelDownloadBridgeProvider =
    Provider<AndroidManagedModelDownloadBridge>((ref) {
  return AndroidManagedModelDownloadBridge();
});

enum AndroidManagedModelDownloadState {
  pending,
  running,
  paused,
  successful,
  failed,
  canceled,
  notFound,
}

@immutable
class AndroidManagedModelDownloadEnqueueResult {
  const AndroidManagedModelDownloadEnqueueResult({
    required this.downloadId,
    required this.stagingPath,
  });

  final int downloadId;
  final String stagingPath;
}

@immutable
class AndroidManagedModelDownloadStatus {
  const AndroidManagedModelDownloadStatus({
    required this.state,
    required this.downloadedBytes,
    required this.totalBytes,
    this.localPath,
    this.statusDetail,
    this.failureReason,
  });

  final AndroidManagedModelDownloadState state;
  final int downloadedBytes;
  final int totalBytes;
  final String? localPath;
  final String? statusDetail;
  final String? failureReason;
}

class AndroidManagedModelDownloadBridge {
  AndroidManagedModelDownloadBridge({
    MethodChannel? channel,
    bool? supportsPlatformOverride,
  })  : _channel = channel ?? const MethodChannel(_channelName),
        _supportsPlatformOverride = supportsPlatformOverride;

  static const String _channelName = 'mindflow/managed_model_downloads';

  final MethodChannel _channel;
  final bool? _supportsPlatformOverride;

  bool get supportsPlatform =>
      _supportsPlatformOverride ?? (!kIsWeb && Platform.isAndroid);

  Future<bool> isActiveNetworkMetered() async {
    if (!supportsPlatform) {
      return false;
    }
    return await _channel.invokeMethod<bool>('isActiveNetworkMetered') ?? true;
  }

  Future<AndroidManagedModelDownloadEnqueueResult?> enqueueDownload({
    required String modelId,
    required String displayName,
    required String downloadUrl,
    required String fileName,
    required bool allowMetered,
  }) async {
    if (!supportsPlatform) {
      return null;
    }
    final map = await _channel.invokeMapMethod<dynamic, dynamic>(
      'enqueueManagedModelDownload',
      <String, Object?>{
        'modelId': modelId,
        'displayName': displayName,
        'downloadUrl': downloadUrl,
        'fileName': fileName,
        'allowMetered': allowMetered,
      },
    );
    if (map == null) {
      return null;
    }
    return AndroidManagedModelDownloadEnqueueResult(
      downloadId: (map['downloadId'] as num).toInt(),
      stagingPath: map['stagingPath'] as String,
    );
  }

  Future<AndroidManagedModelDownloadStatus?> queryDownload(
      int downloadId) async {
    if (!supportsPlatform) {
      return null;
    }
    final map = await _channel.invokeMapMethod<dynamic, dynamic>(
      'queryManagedModelDownload',
      <String, Object?>{
        'downloadId': downloadId,
      },
    );
    if (map == null) {
      return null;
    }
    final rawState =
        (map['state'] as String?)?.trim().toLowerCase() ?? 'not_found';
    final state = switch (rawState) {
      'pending' => AndroidManagedModelDownloadState.pending,
      'running' => AndroidManagedModelDownloadState.running,
      'paused' => AndroidManagedModelDownloadState.paused,
      'successful' => AndroidManagedModelDownloadState.successful,
      'failed' => AndroidManagedModelDownloadState.failed,
      'canceled' => AndroidManagedModelDownloadState.canceled,
      _ => AndroidManagedModelDownloadState.notFound,
    };
    return AndroidManagedModelDownloadStatus(
      state: state,
      downloadedBytes: ((map['downloadedBytes'] as num?) ?? 0).toInt(),
      totalBytes: ((map['totalBytes'] as num?) ?? 0).toInt(),
      localPath: map['localPath'] as String?,
      statusDetail: map['statusDetail'] as String?,
      failureReason: map['failureReason'] as String?,
    );
  }

  Future<void> cancelDownload({
    required int downloadId,
    String? stagingPath,
  }) async {
    if (!supportsPlatform) {
      return;
    }
    await _channel.invokeMethod<void>(
      'cancelManagedModelDownload',
      <String, Object?>{
        'downloadId': downloadId,
        'stagingPath': stagingPath,
      },
    );
  }

  Future<void> deleteStagingArtifact(String stagingPath) async {
    if (!supportsPlatform) {
      return;
    }
    await _channel.invokeMethod<void>(
      'deleteManagedModelDownloadArtifact',
      <String, Object?>{
        'stagingPath': stagingPath,
      },
    );
  }
}
