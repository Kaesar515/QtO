import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/app/terms_gate.dart';
import 'package:mind_flow/app/legal_copy.dart';
import 'package:mind_flow/ui/state/locale_preferences.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  for (final code in legalCopy.keys) {
    testWidgets('Terms before startup in $code', (tester) async {
      SharedPreferences.setMockInitialValues(
          {appLocalePreferenceKey: code, termsKey: 'old'});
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
      final privacy = find.byKey(const ValueKey('privacy'));
      await tester.ensureVisible(privacy);
      await tester.pumpAndSettle();
      await tester.tap(privacy);
      await tester.pumpAndSettle();
      expect(find.text(legalCopy[code]!.notice), findsOneWidget);
      expect(calls, 0);
      final button = find.byKey(const ValueKey('accept'));
      await tester.ensureVisible(button);
      await tester.pumpAndSettle();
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
}
