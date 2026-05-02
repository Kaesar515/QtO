import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final platformShareServiceProvider = Provider<PlatformShareService>((ref) {
  return const PlatformShareService();
});

class PlatformShareResult {
  const PlatformShareResult({
    required this.shared,
    required this.reason,
    this.detail,
  });

  final bool shared;
  final String reason;
  final String? detail;
}

class PlatformShareService {
  const PlatformShareService();

  static const MethodChannel _channel = MethodChannel('mindflow/platform_share');

  Future<bool> shareFile({
    required String filePath,
    String mimeType = 'application/octet-stream',
    String? subject,
    String? text,
    String chooserTitle = 'Share',
  }) async {
    final result = await shareFileDetailed(
      filePath: filePath,
      mimeType: mimeType,
      subject: subject,
      text: text,
      chooserTitle: chooserTitle,
    );
    return result.shared;
  }

  Future<PlatformShareResult> shareFileDetailed({
    required String filePath,
    String mimeType = 'application/octet-stream',
    String? subject,
    String? text,
    String chooserTitle = 'Share',
  }) async {
    if (!(Platform.isAndroid || Platform.isIOS)) {
      return const PlatformShareResult(
        shared: false,
        reason: 'unsupported_platform',
      );
    }

    try {
      final result = await _channel.invokeMapMethod<String, dynamic>(
        'shareFile',
        {
          'filePath': filePath,
          'mimeType': mimeType,
          'subject': subject,
          'text': text,
          'chooserTitle': chooserTitle,
        },
      );
      return PlatformShareResult(
        shared: result?['shared'] == true,
        reason: (result?['reason'] as String?) ?? 'unknown',
        detail: result?['detail'] as String?,
      );
    } on PlatformException catch (error) {
      return PlatformShareResult(
        shared: false,
        reason: error.code,
        detail: error.message,
      );
    }
  }
}
