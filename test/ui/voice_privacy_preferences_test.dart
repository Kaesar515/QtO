import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/ui/state/voice_privacy_preferences.dart';

void main() {
  test('voice network fallback consent persists explicit changes', () async {
    final persisted = <bool>[];
    final container = ProviderContainer(
      overrides: [
        persistVoiceNetworkFallbackConsentProvider.overrideWithValue(
          (value) async => persisted.add(value),
        ),
      ],
    );
    addTearDown(container.dispose);

    expect(container.read(voiceNetworkFallbackConsentProvider), isFalse);
    await container
        .read(voiceNetworkFallbackConsentProvider.notifier)
        .setValue(true);
    await container
        .read(voiceNetworkFallbackConsentProvider.notifier)
        .setValue(false);

    expect(persisted, <bool>[true, false]);
  });
}
