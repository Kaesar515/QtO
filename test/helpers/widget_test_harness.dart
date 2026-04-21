import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const testFrameSettleDuration = Duration(milliseconds: 300);

Future<void> pumpTestFrames(
  WidgetTester tester, [
  Duration duration = testFrameSettleDuration,
]) async {
  await tester.pump();
  await tester.pump(duration);
}

Future<void> unmountWidgetTree(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
}

Future<void> cleanupWidgetTest(
  WidgetTester tester, {
  FutureOr<void> Function()? dispose,
}) async {
  await unmountWidgetTree(tester);
  final pendingDispose = dispose?.call();
  await tester.pump();
  if (pendingDispose is Future<void>) {
    await pendingDispose;
  }
  await tester.pump();
}

Future<void> tapVisible(
  WidgetTester tester,
  Finder finder,
) async {
  await tester.ensureVisible(finder);
  await pumpTestFrames(tester, const Duration(milliseconds: 100));
  await tester.tap(finder);
}
