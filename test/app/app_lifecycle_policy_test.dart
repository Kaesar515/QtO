import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/app/app_lifecycle_policy.dart';

void main() {
  test('background drain ignores inactive and enters only once on paused/hidden',
      () {
    expect(
      shouldEnterBackgroundDrainForLifecycle(
        AppLifecycleState.inactive,
        alreadyEntered: false,
      ),
      isFalse,
    );
    expect(
      shouldEnterBackgroundDrainForLifecycle(
        AppLifecycleState.paused,
        alreadyEntered: false,
      ),
      isTrue,
    );
    expect(
      shouldEnterBackgroundDrainForLifecycle(
        AppLifecycleState.hidden,
        alreadyEntered: true,
      ),
      isFalse,
    );
    expect(
      shouldResetBackgroundDrainForLifecycle(AppLifecycleState.resumed),
      isTrue,
    );
  });
}
