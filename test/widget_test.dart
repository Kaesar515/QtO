// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mind_flow/main.dart';
import 'package:mind_flow/database/notes_repository.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:drift/native.dart';

void main() {
  testWidgets('App smoke test loads notes shell', (WidgetTester tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
      ],
    );

    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      container.dispose();
      await db.close();
    });
    
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MindFlowApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Search MindFlow'), findsOneWidget);
    expect(find.text('No notes yet'), findsOneWidget);
  });
}
