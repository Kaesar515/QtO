import 'dart:convert';

class AiProcessResult {
  final String stage;
  final String? title;
  final String? cleaned;
  final String? error;

  const AiProcessResult._({
    required this.stage,
    this.title,
    this.cleaned,
    this.error,
  });

  bool get isSuccess => error == null && cleaned != null && cleaned!.isNotEmpty;

  factory AiProcessResult.success({
    required String cleaned,
    String? title,
  }) {
    return AiProcessResult._(
      stage: 'completed',
      title: title,
      cleaned: cleaned,
    );
  }

  factory AiProcessResult.failure({
    required String stage,
    required String error,
  }) {
    return AiProcessResult._(
      stage: stage,
      error: error,
    );
  }

  factory AiProcessResult.fromRawResponse(String rawResponse) {
    final trimmed = rawResponse.trim();
    if (trimmed.isEmpty) {
      return AiProcessResult.failure(
        stage: 'parse',
        error: 'AI returned an empty response.',
      );
    }

    Map<String, dynamic>? decoded = _decodeJson(trimmed);
    decoded ??= _decodeJson(
      trimmed.replaceAll('\r', '\\r').replaceAll('\n', '\\n'),
    );

    if (decoded == null) {
      return AiProcessResult.failure(
        stage: 'parse',
        error: 'AI returned invalid JSON.',
      );
    }

    final error = decoded['error']?.toString();
    final stage = decoded['stage']?.toString() ?? 'native';
    if (error != null && error.isNotEmpty) {
      return AiProcessResult.failure(
        stage: stage,
        error: error,
      );
    }

    final cleaned = decoded['cleaned']?.toString().trim();
    if (cleaned == null || cleaned.isEmpty) {
      return AiProcessResult.failure(
        stage: 'parse',
        error: 'AI output did not include cleaned text.',
      );
    }

    final title = decoded['title']?.toString().trim();
    return AiProcessResult.success(
      cleaned: cleaned,
      title: title == null || title.isEmpty ? null : title,
    );
  }

  static Map<String, dynamic>? _decodeJson(String raw) {
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }
}
