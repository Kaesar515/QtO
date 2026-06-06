import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/ui/components/app_top_notification.dart';

void main() {
  testWidgets('AppTopNotification can show an undo action', (tester) async {
    var actionCalls = 0;

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SizedBox.shrink(),
        ),
      ),
    );

    final context = tester.element(find.byType(SizedBox));
    AppTopNotification.show(
      context,
      message: 'Moved to Trash',
      actionLabel: 'Undo',
      onActionPressed: () {
        actionCalls += 1;
      },
    );
    await tester.pump();

    expect(find.text('Moved to Trash'), findsOneWidget);
    expect(find.widgetWithText(TextButton, 'Undo'), findsOneWidget);

    await tester.tap(find.widgetWithText(TextButton, 'Undo'));
    await tester.pump();

    expect(actionCalls, 1);
    expect(find.text('Moved to Trash'), findsNothing);
  });
}
