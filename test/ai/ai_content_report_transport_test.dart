import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/ai/application/ai_content_report_service.dart';

class _Headers extends Fake implements HttpHeaders {
  @override
  ContentType? contentType = ContentType.json;

  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {}
}

class _Response extends Stream<List<int>> implements HttpClientResponse {
  _Response(this.body, this.statusCode);

  final Stream<List<int>> body;
  @override
  final int statusCode;
  @override
  final HttpHeaders headers = _Headers();

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int>)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) =>
      body.listen(onData,
          onError: onError, onDone: onDone, cancelOnError: cancelOnError);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Request extends Fake implements HttpClientRequest {
  _Request(this.response);
  final HttpClientResponse response;
  @override
  final HttpHeaders headers = _Headers();
  @override
  bool followRedirects = true;
  @override
  int contentLength = -1;
  @override
  void add(List<int> data) {}
  @override
  Future<HttpClientResponse> close() async => response;
}

class _Client extends Fake implements HttpClient {
  _Client(this.response);
  final HttpClientResponse response;
  bool forcedClosed = false;
  int requestCount = 0;

  @override
  Future<HttpClientRequest> postUrl(Uri url) async {
    requestCount++;
    return _Request(response);
  }

  @override
  Future<HttpClientRequest> deleteUrl(Uri url) async {
    requestCount++;
    return _Request(response);
  }

  @override
  void close({bool force = false}) => forcedClosed = force;
}

AiContentReportDraft _draft() => AiContentReportDraft.create(
      category: AiContentReportCategory.other,
      aiOutput: 'Synthetic test output',
      locale: 'en',
      appVersion: '1.0.1+2',
      appBuildStamp: 'test',
      modelName: 'test-model',
    );

AiContentReportReceipt _receipt() => AiContentReportReceipt(
      reportId: '0123456789abcdef0123456789abcdef',
      receivedAtUtc: DateTime.utc(2026, 10, 20),
      deleteAfterUtc: DateTime.utc(2026, 11, 19),
      deletionToken: 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
    );

HttpsAiContentReportService _service(_Client client) =>
    HttpsAiContentReportService(
      endpoint:
          Uri.parse('https://reports.example.invalid/v1/ai-content-reports'),
      clientFactory: () => client,
      requestTimeout: const Duration(milliseconds: 30),
    );

void main() {
  for (final delete in <bool>[false, true]) {
    final operation = delete ? 'delete' : 'submit';
    test('$operation times out when response body never completes', () async {
      final body = StreamController<List<int>>();
      addTearDown(() {
        unawaited(body.close());
      });
      final client = _Client(_Response(
          body.stream, delete ? HttpStatus.noContent : HttpStatus.created));
      body.add(utf8.encode('{'));
      final service = _service(client);
      final request =
          delete ? service.delete(_receipt()) : service.submit(_draft());

      await expectLater(
        request.timeout(const Duration(milliseconds: 500)),
        throwsA(isA<AiContentReportTransportException>().having(
            (error) => error.message, 'message', contains('timed out'))),
      );
      expect(client.forcedClosed, isTrue);
      expect(client.requestCount, 1);
    });
  }

  test('submit still rejects oversized response bodies', () async {
    final client = _Client(_Response(
      Stream<List<int>>.value(
          List<int>.filled(aiContentReportMaxResponseBytes + 1, 65)),
      HttpStatus.created,
    ));
    await expectLater(_service(client).submit(_draft()),
        throwsA(isA<AiContentReportTransportException>()));
    expect(client.forcedClosed, isTrue);
  });

  test('submit still rejects malformed UTF-8 response bodies', () async {
    final client = _Client(
        _Response(Stream<List<int>>.value(<int>[0xff]), HttpStatus.created));
    await expectLater(_service(client).submit(_draft()),
        throwsA(isA<AiContentReportTransportException>()));
    expect(client.forcedClosed, isTrue);
  });

  test('submit accepts a complete valid receipt within the deadline', () async {
    final draft = _draft();
    final receipt = _receipt();
    final body = utf8.encode(jsonEncode(<String, Object?>{
      'reportId': draft.reportId,
      'receivedAt': receipt.receivedAtUtc.toIso8601String(),
      'deleteAfter': receipt.deleteAfterUtc.toIso8601String(),
      'deletionToken': receipt.deletionToken,
    }));
    final client =
        _Client(_Response(Stream<List<int>>.value(body), HttpStatus.created));
    final actual = await _service(client).submit(draft);
    expect(actual.reportId, draft.reportId);
    expect(client.forcedClosed, isTrue);
  });

  test('delete accepts a complete empty successful response', () async {
    final client = _Client(
        _Response(const Stream<List<int>>.empty(), HttpStatus.noContent));
    await _service(client).delete(_receipt());
    expect(client.forcedClosed, isTrue);
  });
}
