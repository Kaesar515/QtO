import 'package:flutter_riverpod/flutter_riverpod.dart';

const bool kUiPerformanceDiagnosticsEnabled = bool.fromEnvironment(
  'UI_PERF_DIAGNOSTICS',
  defaultValue: false,
);

final uiPerformanceDiagnosticsEnabledProvider = Provider<bool>((ref) {
  return kUiPerformanceDiagnosticsEnabled;
});
