import 'package:flutter_riverpod/flutter_riverpod.dart';

typedef PersistBetaFeaturesEnabled = Future<void> Function(bool value);

const betaFeaturesEnabledPreferenceKey = 'app.beta_features_enabled';

final initialBetaFeaturesEnabledProvider = Provider<bool>((ref) => false);

final persistBetaFeaturesEnabledProvider =
    Provider<PersistBetaFeaturesEnabled>((ref) => (_) async {});

final betaFeaturesEnabledProvider =
    StateNotifierProvider<BetaFeaturesController, bool>((ref) {
      return BetaFeaturesController(
        initialValue: ref.watch(initialBetaFeaturesEnabledProvider),
        persistValue: ref.watch(persistBetaFeaturesEnabledProvider),
      );
    });

class BetaFeaturesController extends StateNotifier<bool> {
  BetaFeaturesController({
    required bool initialValue,
    required PersistBetaFeaturesEnabled persistValue,
  })  : _persistValue = persistValue,
        super(initialValue);

  final PersistBetaFeaturesEnabled _persistValue;

  Future<void> setValue(bool value) async {
    if (state == value) {
      return;
    }
    state = value;
    await _persistValue(value);
  }
}
