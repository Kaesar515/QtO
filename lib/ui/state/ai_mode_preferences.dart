import 'package:flutter_riverpod/flutter_riverpod.dart';

typedef PersistAiEnabled = Future<void> Function(bool value);

const aiEnabledPreferenceKey = 'ai.enabled';

final initialAiEnabledProvider = Provider<bool>((ref) => true);

final persistAiEnabledProvider =
    Provider<PersistAiEnabled>((ref) => (_) async {});

final aiEnabledProvider =
    StateNotifierProvider<AiEnabledController, bool>((ref) {
      return AiEnabledController(
        initialValue: ref.watch(initialAiEnabledProvider),
        persistValue: ref.watch(persistAiEnabledProvider),
      );
    });

enum AiModePhase {
  disabled,
  disabling,
  enabling,
  enabled,
}

final initialAiModePhaseProvider = Provider<AiModePhase>((ref) {
  return ref.watch(initialAiEnabledProvider)
      ? AiModePhase.enabled
      : AiModePhase.disabled;
});

final aiModePhaseProvider = StateProvider<AiModePhase>(
  (ref) => ref.watch(initialAiModePhaseProvider),
);

final aiWorkAllowedProvider = Provider<bool>((ref) {
  return ref.watch(aiEnabledProvider) &&
      ref.watch(aiModePhaseProvider) == AiModePhase.enabled;
});

class AiEnabledController extends StateNotifier<bool> {
  AiEnabledController({
    required bool initialValue,
    required PersistAiEnabled persistValue,
  }) : _persistValue = persistValue,
       super(initialValue);

  final PersistAiEnabled _persistValue;

  Future<void> setValue(bool value) async {
    if (state == value) {
      return;
    }
    await _persistValue(value);
    state = value;
  }
}
