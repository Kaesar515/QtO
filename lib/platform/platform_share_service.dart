import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final platformShareServiceProvider = Provider<PlatformShareService>((ref) {
  return const PlatformShareService();
});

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
    if (!(Platform.isAndroid || Platform.isIOS)) {
      return false;
    }

    try {
      return await _channel.invokeMethod<bool>(
            'shareFile',
            {
              'filePath': filePath,
              'mimeType': mimeType,
              'subject': subject,
              'text': text,
              'chooserTitle': chooserTitle,
            },
          ) ??
          false;
    } on PlatformException {
      return false;
    }
  }
}
