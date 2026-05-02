import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/theme/app_theme.dart';
import 'package:mind_flow/ui/components/app_header_metric_badge.dart';

void main() {
  testWidgets('header metric badge shows ratio and handles taps', (
    tester,
  ) async {
    var tapped = false;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: Scaffold(
          body: AppHeaderMetricBadge(
            current: 1,
            total: 3,
            onTap: () {
              tapped = true;
            },
          ),
        ),
      ),
    );

    expect(find.text('1/3'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('header-metric-badge')));
    await tester.pumpAndSettle();

    expect(tapped, isTrue);
  });
}
