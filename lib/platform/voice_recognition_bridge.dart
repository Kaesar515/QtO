import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final voiceRecognitionBridgeProvider = Provider<VoiceRecognitionBridge>((ref) {
  return const VoiceRecognitionBridge();
});

class VoiceRecognitionBridge {
  const VoiceRecognitionBridge({
    MethodChannel channel = const MethodChannel(_channelName),
    bool? supportsPlatformOverride,
  })  : _channel = channel,
        _supportsPlatformOverride = supportsPlatformOverride;

  static const String _channelName = 'mindflow/voice_recognition';

  final MethodChannel _channel;
  final bool? _supportsPlatformOverride;

  Future<bool> isOnDeviceRecognitionAvailable() async {
    if (!_supportsPlatform) {
      return false;
    }
    try {
      return await _channel.invokeMethod<bool>(
            'isOnDeviceRecognitionAvailable',
          ) ??
          false;
    } on PlatformException {
      return false;
    }
  }

  bool get _supportsPlatform =>
      _supportsPlatformOverride ?? (!kIsWeb && Platform.isAndroid);
}
