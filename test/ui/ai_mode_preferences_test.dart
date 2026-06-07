import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/ui/state/ai_mode_preferences.dart';

void main() {
  test('Local AI preference defaults to enabled', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    expect(container.read(aiEnabledProvider), isTrue);
    expect(container.read(aiModePhaseProvider), AiModePhase.enabled);
    expect(container.read(aiWorkAllowedProvider), isTrue);
  });

  test('setValue(false) persists before publishing the disabled state', () async {
    final persistedValues = <bool>[];
    late ProviderContainer container;
    final events = <String>[];

    container = ProviderContainer(
      overrides: [
        persistAiEnabledProvider.overrideWithValue((value) async {
          events.add('persist-start');
          persistedValues.add(value);
          expect(container.read(aiEnabledProvider), isTrue);
          events.add('persist-end');
        }),
      ],
    );
    addTearDown(container.dispose);

    await container.read(aiEnabledProvider.notifier).setValue(false);

    expect(persistedValues, <bool>[false]);
    expect(events, <String>['persist-start', 'persist-end']);
    expect(container.read(aiEnabledProvider), isFalse);
  });

  test('setting the same Local AI value twice does not persist twice', () async {
    final persistedValues = <bool>[];
    final container = ProviderContainer(
      overrides: [
        persistAiEnabledProvider.overrideWithValue((value) async {
          persistedValues.add(value);
        }),
      ],
    );
    addTearDown(container.dispose);

    await container.read(aiEnabledProvider.notifier).setValue(true);
    await container.read(aiEnabledProvider.notifier).setValue(false);
    await container.read(aiEnabledProvider.notifier).setValue(false);

    expect(persistedValues, <bool>[false]);
    expect(container.read(aiEnabledProvider), isFalse);
  });

  test('Local AI state stays unchanged when persistence fails', () async {
    final container = ProviderContainer(
      overrides: [
        persistAiEnabledProvider.overrideWithValue((value) async {
          throw StateError('persist failed');
        }),
      ],
    );
    addTearDown(container.dispose);

    await expectLater(
      container.read(aiEnabledProvider.notifier).setValue(false),
      throwsA(isA<StateError>()),
    );

    expect(container.read(aiEnabledProvider), isTrue);
  });

  test('Local AI work is allowed only in the enabled phase', () {
    final container = ProviderContainer(
      overrides: [
        initialAiEnabledProvider.overrideWithValue(true),
        initialAiModePhaseProvider.overrideWithValue(AiModePhase.enabled),
      ],
    );
    addTearDown(container.dispose);

    expect(container.read(aiWorkAllowedProvider), isTrue);

    container.read(aiModePhaseProvider.notifier).state = AiModePhase.disabling;
    expect(container.read(aiWorkAllowedProvider), isFalse);

    container.read(aiModePhaseProvider.notifier).state = AiModePhase.enabling;
    expect(container.read(aiWorkAllowedProvider), isFalse);

    container.read(aiModePhaseProvider.notifier).state = AiModePhase.disabled;
    expect(container.read(aiWorkAllowedProvider), isFalse);

    container.read(aiModePhaseProvider.notifier).state = AiModePhase.enabled;
    expect(container.read(aiWorkAllowedProvider), isTrue);
  });

  test('Local AI work is blocked when the persisted preference is disabled', () {
    final container = ProviderContainer(
      overrides: [
        initialAiEnabledProvider.overrideWithValue(false),
        initialAiModePhaseProvider.overrideWithValue(AiModePhase.disabled),
      ],
    );
    addTearDown(container.dispose);

    expect(container.read(aiEnabledProvider), isFalse);
    expect(container.read(aiWorkAllowedProvider), isFalse);
  });
}
