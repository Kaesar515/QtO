import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/diagnostics/ui_performance_diagnostics_flag.dart';

void main() {
  test('UI performance diagnostics are off by default', () {
    expect(kUiPerformanceDiagnosticsEnabled, isFalse);

    final container = ProviderContainer();
    addTearDown(container.dispose);

    expect(
      container.read(uiPerformanceDiagnosticsEnabledProvider),
      isFalse,
    );
  });
}
