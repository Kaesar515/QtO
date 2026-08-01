import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/ai/application/ai_content_report_service.dart';
import 'package:mind_flow/ui/widgets/ai_content_report_dialog.dart';

class _FakeReportService implements AiContentReportService {
  _FakeReportService({this.isConfigured = true});

  @override
  final bool isConfigured;

  int submitCalls = 0;
  int deleteCalls = 0;
  AiContentReportDraft? submittedDraft;

  @override
  Future<AiContentReportReceipt> submit(AiContentReportDraft draft) async {
    submitCalls += 1;
    submittedDraft = draft;
    return AiContentReportReceipt(
      reportId: draft.reportId,
      receivedAtUtc: DateTime.utc(2026, 7, 31, 10, 30),
      deleteAfterUtc: DateTime.utc(2026, 8, 30, 10, 30),
      deletionToken: List<String>.filled(43, 'a').join(),
    );
  }

  @override
  Future<void> delete(AiContentReportReceipt receipt) async {
    deleteCalls += 1;
  }
}

void main() {
  testWidgets('report requires exact preview and explicit send confirmation',
      (tester) async {
    final service = _FakeReportService();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          aiContentReportServiceProvider.overrideWithValue(service),
        ],
        child: const MaterialApp(
          home: Scaffold(
            body: AiContentReportDialog(
              aiOutput: 'Assistant output selected by the user.',
              modelName: 'test-model.litertlm',
            ),
          ),
        ),
      ),
    );

    expect(service.submitCalls, 0);
    expect(find.byKey(const ValueKey('ai-report-send')), findsNothing);

    await tester.enterText(
      find.byKey(const ValueKey('ai-report-comment')),
      'This is offensive.',
    );
    await tester.tap(find.byKey(const ValueKey('ai-report-review')));
    await tester.pump();

    expect(service.submitCalls, 0);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('ai-report-payload-preview')),
        matching: find.textContaining(
          'Assistant output selected by the user.',
        ),
      ),
      findsOneWidget,
    );
    expect(find.textContaining('chat history'), findsOneWidget);
    expect(find.byKey(const ValueKey('ai-report-send')), findsOneWidget);

    await tester.ensureVisible(find.byKey(const ValueKey('ai-report-send')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('ai-report-send')));
    await tester.pumpAndSettle();

    expect(service.submitCalls, 1);
    expect(service.submittedDraft?.comment, 'This is offensive.');
    expect(find.text('Report sent'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const ValueKey('ai-report-delete')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('ai-report-delete')));
    await tester.pumpAndSettle();

    expect(service.deleteCalls, 1);
    expect(find.text('Submitted report deleted'), findsOneWidget);
  });

  testWidgets('send stays disabled when secure endpoint is not configured',
      (tester) async {
    final service = _FakeReportService(isConfigured: false);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          aiContentReportServiceProvider.overrideWithValue(service),
        ],
        child: const MaterialApp(
          home: Scaffold(
            body: AiContentReportDialog(
              aiOutput: 'Assistant output',
              modelName: 'test-model.litertlm',
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.byKey(const ValueKey('ai-report-review')));
    await tester.pump();

    final sendButton = tester.widget<FilledButton>(
      find.byKey(const ValueKey('ai-report-send')),
    );
    expect(sendButton.onPressed, isNull);
    expect(find.textContaining('not configured'), findsOneWidget);
    expect(service.submitCalls, 0);
  });
}
