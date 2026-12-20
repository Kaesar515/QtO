import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mind_flow/ai/application/ai_content_report_contract.dart';

export 'package:mind_flow/ai/application/ai_content_report_contract.dart';

const qtoAiContentReportEndpoint = String.fromEnvironment(
  'QTO_AI_CONTENT_REPORT_ENDPOINT',
  defaultValue: '',
);

const int aiContentReportMaxResponseBytes = 8 * 1024;

final aiContentReportServiceProvider = Provider<AiContentReportService>((ref) {
  return HttpsAiContentReportService.fromEnvironment();
});

abstract class AiContentReportService {
  bool get isConfigured;

  Future<AiContentReportReceipt> submit(AiContentReportDraft draft);

  Future<void> delete(AiContentReportReceipt receipt);
}

class HttpsAiContentReportService implements AiContentReportService {
  HttpsAiContentReportService({
    required Uri? endpoint,
    HttpClient Function()? clientFactory,
    Duration requestTimeout = const Duration(seconds: 15),
  })  : _endpoint = _validateEndpoint(endpoint),
        _clientFactory = clientFactory ?? HttpClient.new,
        _requestTimeout = requestTimeout;

  factory HttpsAiContentReportService.fromEnvironment() {
    final rawEndpoint = qtoAiContentReportEndpoint.trim();
    return HttpsAiContentReportService(
      endpoint: rawEndpoint.isEmpty ? null : Uri.tryParse(rawEndpoint),
    );
  }

  final Uri? _endpoint;
  final HttpClient Function() _clientFactory;
  final Duration _requestTimeout;

  @override
  bool get isConfigured => _endpoint != null;

  @override
  Future<AiContentReportReceipt> submit(AiContentReportDraft draft) async {
    final endpoint = _requiredEndpoint();
    draft.validateRequestSize();
    final bodyBytes = utf8.encode(draft.toJsonString());
    final client = _clientFactory();
    try {
      final request = await client.postUrl(endpoint).timeout(_requestTimeout);
      request
        ..followRedirects = false
        ..headers.contentType = ContentType.json
        ..headers.set('Accept', 'application/json')
        ..headers.set('Idempotency-Key', draft.reportId)
        ..contentLength = bodyBytes.length
        ..add(bodyBytes);
      final response = await request.close().timeout(_requestTimeout);
      final responseBody =
          await _readBoundedResponse(response).timeout(_requestTimeout);
      if (response.statusCode != HttpStatus.created &&
          response.statusCode != HttpStatus.ok) {
        throw AiContentReportTransportException(
          'The report receiver returned HTTP ${response.statusCode}.',
        );
      }
      if (response.headers.contentType?.mimeType != ContentType.json.mimeType) {
        throw const AiContentReportTransportException(
          'The report receiver returned an invalid content type.',
        );
      }
      final decoded = _decodeObject(responseBody);
      return AiContentReportReceipt.fromJson(
        decoded,
        expectedReportId: draft.reportId,
      );
    } on TimeoutException catch (_) {
      throw const AiContentReportTransportException(
        'The report request timed out. Nothing will be retried automatically.',
      );
    } on SocketException catch (_) {
      throw const AiContentReportTransportException(
        'The secure report receiver could not be reached. Nothing will be retried automatically.',
      );
    } on TlsException catch (_) {
      throw const AiContentReportTransportException(
        'The secure connection to the report receiver failed. Nothing was retried automatically.',
      );
    } on HttpException catch (_) {
      throw const AiContentReportTransportException(
        'The report request failed. Nothing will be retried automatically.',
      );
    } finally {
      client.close(force: true);
    }
  }

  @override
  Future<void> delete(AiContentReportReceipt receipt) async {
    final endpoint = _requiredEndpoint();
    final deleteEndpoint = endpoint.replace(
      path: '${endpoint.path}/${Uri.encodeComponent(receipt.reportId)}',
      query: null,
      fragment: null,
    );
    final client = _clientFactory();
    try {
      final request =
          await client.deleteUrl(deleteEndpoint).timeout(_requestTimeout);
      request
        ..followRedirects = false
        ..headers.set('Accept', 'application/json')
        ..headers.set('Authorization', 'Bearer ${receipt.deletionToken}');
      final response = await request.close().timeout(_requestTimeout);
      await _readBoundedResponse(response).timeout(_requestTimeout);
      if (response.statusCode != HttpStatus.noContent) {
        throw AiContentReportTransportException(
          'The report receiver returned HTTP ${response.statusCode}.',
        );
      }
    } on TimeoutException catch (_) {
      throw const AiContentReportTransportException(
        'The delete request timed out. Nothing will be retried automatically.',
      );
    } on SocketException catch (_) {
      throw const AiContentReportTransportException(
        'The secure report receiver could not be reached. Nothing will be retried automatically.',
      );
    } on TlsException catch (_) {
      throw const AiContentReportTransportException(
        'The secure connection to the report receiver failed. Nothing was retried automatically.',
      );
    } on HttpException catch (_) {
      throw const AiContentReportTransportException(
        'The delete request failed. Nothing will be retried automatically.',
      );
    } finally {
      client.close(force: true);
    }
  }

  Uri _requiredEndpoint() {
    final endpoint = _endpoint;
    if (endpoint == null) {
      throw const AiContentReportNotConfiguredException();
    }
    return endpoint;
  }

  static Uri? _validateEndpoint(Uri? endpoint) {
    if (endpoint == null) return null;
    if (endpoint.scheme != 'https' ||
        endpoint.host.isEmpty ||
        endpoint.userInfo.isNotEmpty ||
        endpoint.path != '/v1/ai-content-reports' ||
        endpoint.hasQuery ||
        endpoint.hasFragment) {
      throw const AiContentReportNotConfiguredException();
    }
    return endpoint;
  }

  static Future<String> _readBoundedResponse(
      HttpClientResponse response) async {
    final bytes = <int>[];
    await for (final chunk in response) {
      bytes.addAll(chunk);
      if (bytes.length > aiContentReportMaxResponseBytes) {
        throw const AiContentReportTransportException(
          'The report receiver returned an oversized response.',
        );
      }
    }
    try {
      return utf8.decode(bytes, allowMalformed: false);
    } on FormatException {
      throw const AiContentReportTransportException(
        'The report receiver returned invalid UTF-8.',
      );
    }
  }

  static Map<String, Object?> _decodeObject(String source) {
    try {
      final decoded = jsonDecode(source);
      if (decoded is Map<String, dynamic>) {
        return decoded.cast<String, Object?>();
      }
    } on FormatException {
      // The caller receives one non-sensitive, stable transport error below.
    }
    throw const AiContentReportTransportException(
      'The report receiver returned invalid JSON.',
    );
  }
}
