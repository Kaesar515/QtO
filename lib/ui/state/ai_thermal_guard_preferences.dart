import 'package:flutter_riverpod/flutter_riverpod.dart';

typedef PersistAiThermalOverrideEnabled = Future<void> Function(bool value);

const aiThermalOverrideEnabledPreferenceKey =
    'ai.thermal_override_enabled';

final initialAiThermalOverrideEnabledProvider = Provider<bool>(
  (ref) => false,
);

final persistAiThermalOverrideEnabledProvider =
    Provider<PersistAiThermalOverrideEnabled>((ref) => (_) async {});

final aiThermalOverrideEnabledProvider =
    StateNotifierProvider<AiThermalOverrideEnabledController, bool>((ref) {
      return AiThermalOverrideEnabledController(
        initialValue: ref.watch(initialAiThermalOverrideEnabledProvider),
        persistValue: ref.watch(persistAiThermalOverrideEnabledProvider),
      );
    });

class AiThermalOverrideEnabledController extends StateNotifier<bool> {
  AiThermalOverrideEnabledController({
    required bool initialValue,
    required PersistAiThermalOverrideEnabled persistValue,
  }) : _persistValue = persistValue,
       super(initialValue);

  final PersistAiThermalOverrideEnabled _persistValue;

  Future<void> setValue(bool value) async {
    if (state == value) {
      return;
    }
    state = value;
    await _persistValue(value);
  }
}
