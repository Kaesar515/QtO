import 'dart:convert';
import 'dart:math';

const int aiContentReportMaxRequestBytes = 64 * 1024;
const int aiContentReportMaxOutputCharacters = 32 * 1024;
const int aiContentReportMaxCommentCharacters = 1000;
const int aiContentReportMaxLocaleCharacters = 35;
const int aiContentReportMaxAppVersionCharacters = 64;
const int aiContentReportMaxBuildStampCharacters = 128;
const int aiContentReportMaxModelNameCharacters = 255;

final RegExp _reportIdPattern = RegExp(r'^[a-f0-9]{32}$');
final RegExp _deletionTokenPattern = RegExp(r'^[A-Za-z0-9_-]{43}$');
final RegExp _localePattern =
    RegExp(r'^(?:und|[A-Za-z]{2,8}(?:-[A-Za-z0-9]{1,8})*)$');
final RegExp _controlCharacterPattern = RegExp(r'[\u0000-\u001f\u007f]');

enum AiContentReportCategory {
  offensive('offensive'),
  hateful('hateful'),
  dangerous('dangerous'),
  sexual('sexual'),
  inaccurate('inaccurate'),
  other('other');

  const AiContentReportCategory(this.apiValue);

  final String apiValue;
}

class AiContentReportDraft {
  AiContentReportDraft({
    required this.reportId,
    required this.category,
    required this.aiOutput,
    required this.locale,
    required this.appVersion,
    required this.appBuildStamp,
    required this.modelName,
    required this.createdAtUtc,
    this.comment,
  });

  factory AiContentReportDraft.create({
    required AiContentReportCategory category,
    required String aiOutput,
    required String locale,
    required String appVersion,
    required String appBuildStamp,
    required String modelName,
    String? comment,
    DateTime? now,
    Random? secureRandom,
  }) {
    final normalizedOutput = aiOutput.trim();
    final normalizedComment = comment?.trim();
    if (normalizedOutput.isEmpty) {
      throw const AiContentReportValidationException(
        'The selected AI output is empty.',
      );
    }
    if (normalizedOutput.runes.length > aiContentReportMaxOutputCharacters) {
      throw const AiContentReportValidationException(
        'The selected AI output is too long to report safely.',
      );
    }
    if ((normalizedComment?.runes.length ?? 0) >
        aiContentReportMaxCommentCharacters) {
      throw const AiContentReportValidationException(
        'The optional comment is too long.',
      );
    }

    final normalizedLocale = locale.trim().isEmpty ? 'und' : locale.trim();
    final normalizedAppVersion = appVersion.trim();
    final normalizedBuildStamp = appBuildStamp.trim();
    final normalizedModelName = modelName.trim();
    if (normalizedLocale.length > aiContentReportMaxLocaleCharacters ||
        !_localePattern.hasMatch(normalizedLocale)) {
      throw const AiContentReportValidationException(
        'The report locale is invalid.',
      );
    }
    _validateMetadataField(
      normalizedAppVersion,
      maxCharacters: aiContentReportMaxAppVersionCharacters,
      errorMessage: 'The report app version is invalid.',
    );
    _validateMetadataField(
      normalizedBuildStamp,
      maxCharacters: aiContentReportMaxBuildStampCharacters,
      errorMessage: 'The report build stamp is invalid.',
    );
    _validateMetadataField(
      normalizedModelName,
      maxCharacters: aiContentReportMaxModelNameCharacters,
      errorMessage: 'The report model name is invalid.',
    );

    final draft = AiContentReportDraft(
      reportId: createAiContentReportId(secureRandom: secureRandom),
      category: category,
      aiOutput: normalizedOutput,
      locale: normalizedLocale,
      appVersion: normalizedAppVersion,
      appBuildStamp: normalizedBuildStamp,
      modelName: normalizedModelName,
      createdAtUtc: (now ?? DateTime.now()).toUtc(),
      comment: normalizedComment?.isEmpty == true ? null : normalizedComment,
    );
    draft.validateRequestSize();
    return draft;
  }

  final String reportId;
  final AiContentReportCategory category;
  final String aiOutput;
  final String locale;
  final String appVersion;
  final String appBuildStamp;
  final String modelName;
  final DateTime createdAtUtc;
  final String? comment;

  Map<String, Object?> toJson() {
    return <String, Object?>{
      'reportId': reportId,
      'category': category.apiValue,
      'comment': comment,
      'aiOutput': aiOutput,
      'locale': locale,
      'app': <String, Object?>{
        'version': appVersion,
        'buildStamp': appBuildStamp,
      },
      'model': <String, Object?>{
        'name': modelName,
      },
      'createdAt': createdAtUtc.toIso8601String(),
    };
  }

  String toJsonString({bool pretty = false}) {
    if (pretty) {
      return const JsonEncoder.withIndent('  ').convert(toJson());
    }
    return jsonEncode(toJson());
  }

  int get requestSizeBytes => utf8.encode(toJsonString()).length;

  void validateRequestSize() {
    if (requestSizeBytes > aiContentReportMaxRequestBytes) {
      throw const AiContentReportValidationException(
        'The report exceeds the 64 KB privacy and safety limit.',
      );
    }
  }
}

void _validateMetadataField(
  String value, {
  required int maxCharacters,
  required String errorMessage,
}) {
  if (value.isEmpty ||
      value.runes.length > maxCharacters ||
      _controlCharacterPattern.hasMatch(value)) {
    throw AiContentReportValidationException(errorMessage);
  }
}

String createAiContentReportId({Random? secureRandom}) {
  final random = secureRandom ?? Random.secure();
  final bytes = List<int>.generate(16, (_) => random.nextInt(256));
  final hex = bytes.map((value) => value.toRadixString(16).padLeft(2, '0'));
  return hex.join();
}

class AiContentReportReceipt {
  AiContentReportReceipt({
    required this.reportId,
    required this.receivedAtUtc,
    required this.deleteAfterUtc,
    required this.deletionToken,
  }) {
    _validate();
  }

  factory AiContentReportReceipt.fromJson(
    Map<String, Object?> json, {
    required String expectedReportId,
  }) {
    const expectedKeys = <String>{
      'reportId',
      'receivedAt',
      'deleteAfter',
      'deletionToken',
    };
    if (json.keys.toSet().difference(expectedKeys).isNotEmpty ||
        expectedKeys.difference(json.keys.toSet()).isNotEmpty) {
      throw const AiContentReportTransportException(
        'The report receiver returned an invalid receipt.',
      );
    }

    final reportId = json['reportId'];
    final receivedAt = json['receivedAt'];
    final deleteAfter = json['deleteAfter'];
    final deletionToken = json['deletionToken'];
    if (reportId is! String ||
        receivedAt is! String ||
        deleteAfter is! String ||
        deletionToken is! String ||
        reportId != expectedReportId) {
      throw const AiContentReportTransportException(
        'The report receiver returned an invalid receipt.',
      );
    }

    try {
      return AiContentReportReceipt(
        reportId: reportId,
        receivedAtUtc: _parseUtcReceiptTime(receivedAt),
        deleteAfterUtc: _parseUtcReceiptTime(deleteAfter),
        deletionToken: deletionToken,
      );
    } on AiContentReportValidationException {
      throw const AiContentReportTransportException(
        'The report receiver returned an invalid receipt.',
      );
    }
  }

  final String reportId;
  final DateTime receivedAtUtc;
  final DateTime deleteAfterUtc;
  final String deletionToken;

  void _validate() {
    final retention = deleteAfterUtc.difference(receivedAtUtc);
    if (!_reportIdPattern.hasMatch(reportId) ||
        !_deletionTokenPattern.hasMatch(deletionToken) ||
        !receivedAtUtc.isUtc ||
        !deleteAfterUtc.isUtc ||
        retention != const Duration(days: 30)) {
      throw const AiContentReportValidationException(
        'The report receipt is invalid.',
      );
    }
  }
}

DateTime _parseUtcReceiptTime(String source) {
  if (!source.endsWith('Z')) {
    throw const AiContentReportValidationException(
      'The report receipt time is invalid.',
    );
  }
  final value = DateTime.tryParse(source);
  if (value == null || !value.isUtc) {
    throw const AiContentReportValidationException(
      'The report receipt time is invalid.',
    );
  }
  return value;
}

class AiContentReportValidationException implements Exception {
  const AiContentReportValidationException(this.message);

  final String message;

  @override
  String toString() => message;
}

class AiContentReportNotConfiguredException implements Exception {
  const AiContentReportNotConfiguredException();

  @override
  String toString() =>
      'The secure AI report receiver has not been configured for this build.';
}

class AiContentReportTransportException implements Exception {
  const AiContentReportTransportException(this.message);

  final String message;

  @override
  String toString() => message;
}
