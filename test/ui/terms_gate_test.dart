import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/app/terms_gate.dart';
import 'package:mind_flow/app/legal_copy.dart';
import 'package:mind_flow/ui/state/locale_preferences.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('Offline model documents open without accepting terms',
      (tester) async {
    SharedPreferences.setMockInitialValues({appLocalePreferenceKey: 'en'});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(TermsGate(
        preferences: prefs,
        onAccepted: () async => fail('Unexpected startup')));
    await tester.pumpAndSettle();
    for (final entry in const {
      'Base · Gemma 3 · Notice': 'Gemma is provided under',
      'Base · Gemma Terms of Use': '3.2 Use Restrictions',
      'Base · Gemma Prohibited Use Policy': 'Google reserves the right',
      'Pro · Apache License 2.0': 'TERMS AND CONDITIONS',
    }.entries) {
      final tile = find.text(entry.key);
      await tester.ensureVisible(tile);
      await tester.pumpAndSettle();
      await tester.tap(tile);
      await tester.pumpAndSettle();
      expect(find.textContaining(entry.value), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(hasCurrentTerms(prefs), false);
    }
  });

  for (final code in legalCopy.keys) {
    testWidgets('Terms before startup in $code', (tester) async {
      SharedPreferences.setMockInitialValues(
          {appLocalePreferenceKey: code, termsKey: '2026-12-24-r2'});
      final prefs = await SharedPreferences.getInstance();
      expect(hasCurrentTerms(prefs), false);
      var calls = 0;
      await tester.pumpWidget(TermsGate(
          preferences: prefs,
          onAccepted: () async {
            calls++;
          }));
      await tester.pumpAndSettle();
      expect(find.text(legalCopy[code]!.terms), findsOneWidget);
      final button = find.byKey(const ValueKey('accept'));
      expect(find.text(legalCopy[code]!.hint), findsOneWidget);
      expect(tester.widget<FilledButton>(button).enabled, false);
      expect(button.hitTestable(), findsOneWidget);
      expect(legalCopy[code]!.body, contains('Gemma 3'));
      expect(legalCopy[code]!.body, contains('2.0'));
      expect(find.text('Base · Gemma Prohibited Use Policy'), findsOneWidget);
      final privacy = find.byKey(const ValueKey('privacy'));
      await tester.ensureVisible(privacy);
      await tester.pumpAndSettle();
      await tester.tap(privacy);
      await tester.pumpAndSettle();
      expect(find.text(legalCopy[code]!.notice), findsOneWidget);
      expect(calls, 0);
      await tester.drag(
          find.byType(SingleChildScrollView).first, const Offset(0, -20000));
      await tester.pumpAndSettle();
      expect(tester.widget<FilledButton>(button).enabled, true);
      await tester.tap(button);
      await tester.pump();
      expect(calls, 1);
      await prefs.reload();
      expect(hasCurrentTerms(prefs), true);
    });
  }
  testWidgets('Decline never starts QtO or accepts terms', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(TermsGate(
        preferences: prefs,
        onAccepted: () async => fail('unexpected startup')));
    await tester.pumpAndSettle();
    final button = find.byKey(const ValueKey('decline'));
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    await tester.tap(button);
    await tester.pump();
    expect(hasCurrentTerms(prefs), false);
  });

  testWidgets('Terms that fit can be accepted without scrolling',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(900, 6000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await tester
        .pumpWidget(TermsGate(preferences: prefs, onAccepted: () async {}));
    await tester.pumpAndSettle();
    expect(
        tester
            .widget<FilledButton>(find.byKey(const ValueKey('accept')))
            .enabled,
        true);
    expect(hasCurrentTerms(prefs), false);
  });

  testWidgets('Review resets when switching language on a phone',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    SharedPreferences.setMockInitialValues({appLocalePreferenceKey: 'en'});
    final prefs = await SharedPreferences.getInstance();
    await tester
        .pumpWidget(TermsGate(preferences: prefs, onAccepted: () async {}));
    await tester.pumpAndSettle();
    final button = find.byKey(const ValueKey('accept'));
    await tester.drag(
        find.byType(SingleChildScrollView).first, const Offset(0, -20000));
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(button).enabled, true);
    await tester.tap(find.byIcon(Icons.language));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Deutsch'));
    await tester.pumpAndSettle();
    expect(find.text(legalCopy['de']!.hint), findsOneWidget);
    expect(tester.widget<FilledButton>(button).enabled, false);
    expect(button.hitTestable(), findsOneWidget);
  });
}
