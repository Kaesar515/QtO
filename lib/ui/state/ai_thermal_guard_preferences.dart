import 'package:flutter_riverpod/flutter_riverpod.dart';

typedef PersistAiThermalOverrideEnabled = Future<void> Function(bool value);
typedef PersistAiThermalMessagesEnabled = Future<void> Function(bool value);

const aiThermalOverrideEnabledPreferenceKey =
    'ai.thermal_override_enabled';
const aiThermalMessagesEnabledPreferenceKey =
    'ai.thermal_messages_enabled';

final initialAiThermalOverrideEnabledProvider = Provider<bool>(
  (ref) => false,
);
final initialAiThermalMessagesEnabledProvider = Provider<bool>(
  (ref) => true,
);

final persistAiThermalOverrideEnabledProvider =
    Provider<PersistAiThermalOverrideEnabled>((ref) => (_) async {});
final persistAiThermalMessagesEnabledProvider =
    Provider<PersistAiThermalMessagesEnabled>((ref) => (_) async {});

final aiThermalOverrideEnabledProvider =
    StateNotifierProvider<AiThermalOverrideEnabledController, bool>((ref) {
      return AiThermalOverrideEnabledController(
        initialValue: ref.watch(initialAiThermalOverrideEnabledProvider),
        persistValue: ref.watch(persistAiThermalOverrideEnabledProvider),
      );
    });

final aiThermalMessagesEnabledProvider =
    StateNotifierProvider<AiThermalMessagesEnabledController, bool>((ref) {
      return AiThermalMessagesEnabledController(
        initialValue: ref.watch(initialAiThermalMessagesEnabledProvider),
        persistValue: ref.watch(persistAiThermalMessagesEnabledProvider),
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

class AiThermalMessagesEnabledController extends StateNotifier<bool> {
  AiThermalMessagesEnabledController({
    required bool initialValue,
    required PersistAiThermalMessagesEnabled persistValue,
  }) : _persistValue = persistValue,
       super(initialValue);

  final PersistAiThermalMessagesEnabled _persistValue;

  Future<void> setValue(bool value) async {
    if (state == value) {
      return;
    }
    state = value;
    await _persistValue(value);
  }
}
