// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mind_flow/main.dart';
import 'package:mind_flow/database/notes_repository.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:drift/native.dart';

void main() {
  testWidgets('App smoke test - verifies MindFlow title', (WidgetTester tester) async {
    // Build our app and trigger a frame.
    // Use an in-memory database for testing
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
        ],
        child: const MindFlowApp(),
      ),
    );

    // Verify that the title is present.
    expect(find.text('MindFlow'), findsOneWidget);
  });
}
