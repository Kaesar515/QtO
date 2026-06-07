import 'package:flutter/widgets.dart';

bool shouldEnterBackgroundDrainForLifecycle(
  AppLifecycleState state, {
  required bool alreadyEntered,
  required bool aiWorkAllowed,
}) {
  if (!aiWorkAllowed || alreadyEntered) {
    return false;
  }
  return state == AppLifecycleState.paused ||
      state == AppLifecycleState.hidden;
}

bool shouldResetBackgroundDrainForLifecycle(AppLifecycleState state) {
  return state == AppLifecycleState.resumed;
}
