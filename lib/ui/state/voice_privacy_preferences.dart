import 'package:flutter_riverpod/flutter_riverpod.dart';

typedef PersistVoiceNetworkFallbackConsent = Future<void> Function(bool value);

const voiceNetworkFallbackConsentPreferenceKey =
    'voice.network_fallback_consent';

final initialVoiceNetworkFallbackConsentProvider =
    Provider<bool>((ref) => false);

final persistVoiceNetworkFallbackConsentProvider =
    Provider<PersistVoiceNetworkFallbackConsent>((ref) => (_) async {});

final voiceNetworkFallbackConsentProvider =
    StateNotifierProvider<VoiceNetworkFallbackConsentController, bool>((ref) {
  return VoiceNetworkFallbackConsentController(
    initialValue: ref.watch(initialVoiceNetworkFallbackConsentProvider),
    persistValue: ref.watch(persistVoiceNetworkFallbackConsentProvider),
  );
});

class VoiceNetworkFallbackConsentController extends StateNotifier<bool> {
  VoiceNetworkFallbackConsentController({
    required bool initialValue,
    required PersistVoiceNetworkFallbackConsent persistValue,
  })  : _persistValue = persistValue,
        super(initialValue);

  final PersistVoiceNetworkFallbackConsent _persistValue;

  Future<void> setValue(bool value) async {
    if (state == value) {
      return;
    }
    state = value;
    await _persistValue(value);
  }
}
