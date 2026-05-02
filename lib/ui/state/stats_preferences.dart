import 'package:flutter_riverpod/flutter_riverpod.dart';

typedef PersistShowPersonalScore = Future<void> Function(bool value);

const showPersonalScorePreferenceKey = 'stats.show_personal_score';

final initialShowPersonalScoreProvider = Provider<bool>((ref) => false);

final persistShowPersonalScoreProvider = Provider<PersistShowPersonalScore>(
  (ref) => (_) async {},
);

final showPersonalScoreProvider =
    StateNotifierProvider<ShowPersonalScoreController, bool>((ref) {
  return ShowPersonalScoreController(
    initialValue: ref.watch(initialShowPersonalScoreProvider),
    persistValue: ref.watch(persistShowPersonalScoreProvider),
  );
});

class ShowPersonalScoreController extends StateNotifier<bool> {
  ShowPersonalScoreController({
    required bool initialValue,
    required PersistShowPersonalScore persistValue,
  })  : _persistValue = persistValue,
        super(initialValue);

  final PersistShowPersonalScore _persistValue;

  Future<void> setValue(bool value) async {
    if (state == value) {
      return;
    }
    state = value;
    await _persistValue(value);
  }
}
