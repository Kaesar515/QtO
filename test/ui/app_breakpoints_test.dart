import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/ui/layout/app_breakpoints.dart';

void main() {
  test('appLayoutSizeForWidth uses the shared width buckets', () {
    expect(appLayoutSizeForWidth(320), AppLayoutSize.compactPhone);
    expect(appLayoutSizeForWidth(400), AppLayoutSize.regularPhone);
    expect(appLayoutSizeForWidth(800), AppLayoutSize.tablet);
    expect(appLayoutSizeForWidth(1280), AppLayoutSize.desktop);
  });

  test('shared compact helpers stay aligned with the planned thresholds', () {
    expect(useCompactHeaderLayout(619), isTrue);
    expect(useCompactHeaderLayout(620), isFalse);
    expect(useSingleColumnCards(559), isTrue);
    expect(useSingleColumnCards(560), isFalse);
  });

  test('responsiveDialogInsetPadding narrows on compact phones', () {
    expect(
      responsiveDialogInsetPadding(320),
      const EdgeInsets.all(12),
    );
    expect(
      responsiveDialogInsetPadding(600),
      const EdgeInsets.all(16),
    );
    expect(
      responsiveDialogInsetPadding(900),
      const EdgeInsets.all(20),
    );
  });

  test('responsiveHorizontalInset follows the shared screen padding', () {
    expect(responsiveHorizontalInset(320), 16);
    expect(responsiveHorizontalInset(600), 20);
    expect(responsiveHorizontalInset(900), 24);
  });

  test('responsive screen padding centers bounded content on large screens', () {
    final padding = responsiveScreenPadding(1366);

    expect(padding.left, greaterThanOrEqualTo(23));
    expect(padding.left, lessThan(40));
    expect(padding.left, padding.right);
    expect(responsiveHorizontalInset(1366), padding.left);
  });
}
