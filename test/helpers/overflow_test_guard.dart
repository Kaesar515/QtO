import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

class FlutterErrorCollector {
  final List<FlutterErrorDetails> errors = <FlutterErrorDetails>[];
  FlutterExceptionHandler? _oldHandler;

  void start() {
    _oldHandler = FlutterError.onError;
    FlutterError.onError = (details) {
      errors.add(details);
      _oldHandler?.call(details);
    };
  }

  void stop() {
    FlutterError.onError = _oldHandler;
  }

  void expectNoOverflow() {
    final overflowErrors = errors.where((details) {
      final text = details.exceptionAsString();
      return text.contains('A RenderFlex overflowed') ||
          text.contains('overflowed by');
    }).toList(growable: false);

    expect(
      overflowErrors,
      isEmpty,
      reason: overflowErrors.map((e) => e.exceptionAsString()).join('\n\n'),
    );
  }
}
