import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/ai/application/ai_content_report_service.dart';

void main() {
  test('report draft contains only the reviewed privacy-minimized payload', () {
    final draft = AiContentReportDraft.create(
      category: AiContentReportCategory.offensive,
      aiOutput: 'Selected assistant output',
      comment: 'This answer is abusive.',
      locale: 'de-DE',
      appVersion: '1.2.3+4',
      appBuildStamp: 'release-42',
      modelName: 'model.litertlm',
      now: DateTime.utc(2026, 7, 31, 10, 30),
      secureRandom: Random(7),
    );

    final payload = draft.toJson();

    expect(payload['reportId'], hasLength(32));
    expect(payload['category'], 'offensive');
    expect(payload['aiOutput'], 'Selected assistant output');
    expect(payload['comment'], 'This answer is abusive.');
    expect(payload['locale'], 'de-DE');
    expect(payload['createdAt'], '2026-07-31T10:30:00.000Z');
    expect(
      payload.keys.toSet(),
      <String>{
        'reportId',
        'category',
        'comment',
        'aiOutput',
        'locale',
        'app',
        'model',
        'createdAt',
      },
    );
    expect(draft.toJsonString(), isNot(contains('attachment')));
    expect(draft.toJsonString(), isNot(contains('conversation')));
    expect(draft.toJsonString(), isNot(contains('noteHistory')));
    expect(draft.requestSizeBytes, lessThan(aiContentReportMaxRequestBytes));
  });

  test('report draft rejects empty and oversized selected output', () {
    expect(
      () => AiContentReportDraft.create(
        category: AiContentReportCategory.other,
        aiOutput: '   ',
        locale: 'en',
        appVersion: '1',
        appBuildStamp: 'test',
        modelName: 'model',
      ),
      throwsA(isA<AiContentReportValidationException>()),
    );

    expect(
      () => AiContentReportDraft.create(
        category: AiContentReportCategory.other,
        aiOutput: List<String>.filled(
          aiContentReportMaxOutputCharacters + 1,
          '🤖',
        ).join(),
        locale: 'en',
        appVersion: '1',
        appBuildStamp: 'test',
        modelName: 'model',
      ),
      throwsA(isA<AiContentReportValidationException>()),
    );

    expect(
      () => AiContentReportDraft.create(
        category: AiContentReportCategory.other,
        aiOutput: List<String>.filled(
          aiContentReportMaxOutputCharacters + 1,
          'x',
        ).join(),
        locale: 'en',
        appVersion: '1',
        appBuildStamp: 'test',
        modelName: 'model',
      ),
      throwsA(isA<AiContentReportValidationException>()),
    );
  });

  test('report draft rejects invalid contract metadata', () {
    expect(
      () => AiContentReportDraft.create(
        category: AiContentReportCategory.other,
        aiOutput: 'Output',
        locale: 'not a locale',
        appVersion: '1',
        appBuildStamp: 'test',
        modelName: 'model',
      ),
      throwsA(isA<AiContentReportValidationException>()),
    );
    expect(
      () => AiContentReportDraft.create(
        category: AiContentReportCategory.other,
        aiOutput: 'Output',
        locale: 'en',
        appVersion: '',
        appBuildStamp: 'test',
        modelName: 'model',
      ),
      throwsA(isA<AiContentReportValidationException>()),
    );
    expect(
      () => AiContentReportDraft.create(
        category: AiContentReportCategory.other,
        aiOutput: 'Output',
        locale: 'en',
        appVersion: '1',
        appBuildStamp: 'test\nunsafe',
        modelName: 'model',
      ),
      throwsA(isA<AiContentReportValidationException>()),
    );
  });

  test('HTTPS sender requires the exact approved API path', () {
    final configured = HttpsAiContentReportService(
      endpoint: Uri.parse(
        'https://reports.example.test/v1/ai-content-reports',
      ),
    );
    final unconfigured = HttpsAiContentReportService(endpoint: null);

    expect(configured.isConfigured, isTrue);
    expect(unconfigured.isConfigured, isFalse);
    expect(
      () => HttpsAiContentReportService(
        endpoint: Uri.parse(
          'http://reports.example.test/v1/ai-content-reports',
        ),
      ),
      throwsA(isA<AiContentReportNotConfiguredException>()),
    );
    expect(
      () => HttpsAiContentReportService(
        endpoint: Uri.parse('https://reports.example.test/wrong-path'),
      ),
      throwsA(isA<AiContentReportNotConfiguredException>()),
    );
    expect(
      () => HttpsAiContentReportService(
        endpoint: Uri.parse(
          'https://user:secret@reports.example.test/v1/ai-content-reports',
        ),
      ),
      throwsA(isA<AiContentReportNotConfiguredException>()),
    );
  });

  test('receipt accepts only the exact bounded server contract', () {
    final receipt = AiContentReportReceipt.fromJson(
      <String, Object?>{
        'reportId': '0123456789abcdef0123456789abcdef',
        'receivedAt': '2026-07-31T10:30:00.000Z',
        'deleteAfter': '2026-08-30T10:30:00.000Z',
        'deletionToken': List<String>.filled(43, 'a').join(),
      },
      expectedReportId: '0123456789abcdef0123456789abcdef',
    );

    expect(receipt.receivedAtUtc, DateTime.utc(2026, 7, 31, 10, 30));
    expect(receipt.deleteAfterUtc, DateTime.utc(2026, 8, 30, 10, 30));
  });

  test('receipt rejects mismatches, extra fields, and non-30-day retention',
      () {
    Map<String, Object?> response({
      String reportId = '0123456789abcdef0123456789abcdef',
      String deleteAfter = '2026-08-30T10:30:00.000Z',
    }) {
      return <String, Object?>{
        'reportId': reportId,
        'receivedAt': '2026-07-31T10:30:00.000Z',
        'deleteAfter': deleteAfter,
        'deletionToken': List<String>.filled(43, 'a').join(),
      };
    }

    expect(
      () => AiContentReportReceipt.fromJson(
        response(reportId: 'fedcba9876543210fedcba9876543210'),
        expectedReportId: '0123456789abcdef0123456789abcdef',
      ),
      throwsA(isA<AiContentReportTransportException>()),
    );

    final withExtraField = response()..['unexpected'] = true;
    expect(
      () => AiContentReportReceipt.fromJson(
        withExtraField,
        expectedReportId: '0123456789abcdef0123456789abcdef',
      ),
      throwsA(isA<AiContentReportTransportException>()),
    );

    expect(
      () => AiContentReportReceipt.fromJson(
        response(deleteAfter: '2026-10-29T10:30:00.000Z'),
        expectedReportId: '0123456789abcdef0123456789abcdef',
      ),
      throwsA(isA<AiContentReportTransportException>()),
    );

    expect(
      () => AiContentReportReceipt.fromJson(
        response(deleteAfter: '2026-08-29T10:30:00.000Z'),
        expectedReportId: '0123456789abcdef0123456789abcdef',
      ),
      throwsA(isA<AiContentReportTransportException>()),
    );
  });
}
