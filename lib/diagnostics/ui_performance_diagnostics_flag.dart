import 'package:flutter_riverpod/flutter_riverpod.dart';

const bool kUiPerformanceDiagnosticsEnabled = bool.fromEnvironment(
  'UI_PERF_DIAGNOSTICS',
  defaultValue: true,
);

final uiPerformanceDiagnosticsEnabledProvider = Provider<bool>((ref) {
  return kUiPerformanceDiagnosticsEnabled;
});
