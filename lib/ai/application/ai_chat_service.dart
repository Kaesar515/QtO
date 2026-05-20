import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mind_flow/ai/ai_orchestrator.dart';
import 'package:mind_flow/ai/application/ai_chat_action_service.dart';
import 'package:mind_flow/ai/application/ai_image_input_preprocessor.dart';
import 'package:mind_flow/ai/application/ai_runtime_manager.dart';
import 'package:mind_flow/ai/domain/ai_multimodal_request.dart';
import 'package:mind_flow/ai/domain/ai_runtime_capabilities.dart';
import 'package:mind_flow/ai/domain/entities/ai_chat_message_role.dart';
import 'package:mind_flow/ai/domain/entities/ai_chat_message_status.dart';
import 'package:mind_flow/ai/model_catalog.dart';
import 'package:mind_flow/database/ai_chat_repository.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/diagnostics/app_diagnostics.dart';
import 'package:mind_flow/platform/note_photo_text_extractor.dart';

typedef ChatPromptLoader = Future<String> Function();
typedef ChatAttachmentTextLoader = Future<String?> Function(
    String attachmentPath);

const aiChatPromptVersion = 'mindflow-chat-v4-gemma';
const _chatPromptAsset = 'assets/prompts/ai_chat_system_prompt.txt';
const _chatContextWindow = 6;
const _maxPromptImageTextChars = 1200;
final _thinkBlockPattern =
    RegExp(r'<think>[\s\S]*?(</think>|$)', caseSensitive: false);
final _gemmaThoughtBlockPattern = RegExp(
  r'<\|channel>thought\s*[\s\S]*?<channel\|>\s*',
  caseSensitive: false,
);
final _gemmaOpenThoughtPattern = RegExp(
  r'<\|channel>thought[\s\S]*$',
  caseSensitive: false,
);
final _gemmaControlTokenPattern = RegExp(
  r'<\|channel>(thought|final|analysis|commentary)?|<channel\|>|<channel>',
  caseSensitive: false,
);
const _assistantIdentityReply =
    "I'm QtO AI, running locally on $aiActiveModelLabel on your device.";
const _chatProgressMinWriteInterval = Duration(milliseconds: 120);
const _chatProgressMinNewChars = 32;

final chatConversationsProvider =
    StreamProvider.autoDispose<List<AiChatConversation>>((ref) {
  return ref.watch(aiChatRepositoryProvider).watchConversations();
});

final chatMessagesProvider = StreamProvider.autoDispose
    .family<List<AiChatMessage>, int>((ref, conversationId) {
  return ref.watch(aiChatRepositoryProvider).watchMessages(conversationId);
});

final aiChatServiceProvider = Provider<AiChatService>((ref) {
  final repository = ref.watch(aiChatRepositoryProvider);
  final orchestrator = ref.watch(chatInferenceProvider);
  final actionHandler = ref.watch(aiChatActionHandlerProvider);
  final photoTextExtractor = ref.watch(notePhotoTextExtractorProvider);
  final runtimeCapabilities = ref.watch(aiRuntimeCapabilitiesProvider);
  final imageInputPreprocessor = ref.watch(aiImageInputPreprocessorProvider);
  return AiChatService(
    repository: repository,
    orchestrator: orchestrator,
    actionHandler: actionHandler,
    promptLoader: () => rootBundle.loadString(_chatPromptAsset),
    diagnostics: AppDiagnosticsService.instance,
    runtimeCapabilities: runtimeCapabilities,
    imageInputPreprocessor: imageInputPreprocessor,
    attachmentTextLoader: (attachmentPath) async {
      final extracted = await photoTextExtractor.extractTextFromImages(
        <String>[attachmentPath],
      );
      if (extracted.isEmpty) {
        return null;
      }
      final combined = extracted
          .map((item) => item.text.trim())
          .where((item) => item.isNotEmpty)
          .join('\n')
          .trim();
      return combined.isEmpty ? null : combined;
    },
  );
});

final chatInferenceProvider = Provider<ChatInference>((ref) {
  return ref.watch(aiRuntimeManagerProvider);
});

final aiChatSheetOpenProvider = StateProvider<bool>((ref) => false);
final lastActiveChatConversationIdProvider = StateProvider<int?>((ref) => null);

class AiChatService {
  AiChatService({
    required this.repository,
    required this.orchestrator,
    required this.actionHandler,
    required this.promptLoader,
    required this.diagnostics,
    AiRuntimeCapabilities? runtimeCapabilities,
    this.imageInputPreprocessor,
    this.attachmentTextLoader,
  })  : runtimeCapabilities = runtimeCapabilities ??
            const AiRuntimeCapabilities(
              supportsTextChat: true,
              supportsTextNoteRefine: true,
              supportsImageChat: false,
              supportsImageNoteRefine: false,
            ),
        _attachmentTextCache = <String, Future<String?>>{};

  final AiChatRepository repository;
  final ChatInference orchestrator;
  final ChatActionHandler actionHandler;
  final ChatPromptLoader promptLoader;
  final AppDiagnosticsService diagnostics;
  final AiRuntimeCapabilities runtimeCapabilities;
  final AiImageInputPreprocessor? imageInputPreprocessor;
  final ChatAttachmentTextLoader? attachmentTextLoader;
  final Map<String, Future<String?>> _attachmentTextCache;

  Future<int> createConversation() {
    return repository.createConversation();
  }

  Future<void> sendMessage({
    required int conversationId,
    required String text,
    String? attachmentPath,
  }) async {
    final totalWatch = Stopwatch()..start();
    final trimmedText = text.trim();
    final normalizedAttachmentPath = attachmentPath?.trim();
    final hasAttachment = normalizedAttachmentPath?.isNotEmpty == true;
    if (trimmedText.isEmpty &&
        (normalizedAttachmentPath == null ||
            normalizedAttachmentPath.isEmpty)) {
      return;
    }

    int assistantMessageId;
    try {
      assistantMessageId = await repository.startUserTurn(
        conversationId: conversationId,
        userText: trimmedText,
        attachmentPath: normalizedAttachmentPath,
      );
    } on AiChatTurnConflictException {
      unawaited(
        diagnostics.logEvent(
          scope: 'ai.chat',
          event: 'message_blocked_busy',
          data: <String, Object?>{
            'conversationId': conversationId,
            'userTextChars': trimmedText.length,
            'hasAttachment': hasAttachment,
          },
        ),
      );
      throw const AiChatBusyException();
    }
    unawaited(
      diagnostics.logEvent(
        scope: 'ai.chat',
        event: 'message_started',
        data: <String, Object?>{
          'conversationId': conversationId,
          'assistantMessageId': assistantMessageId,
          'userTextChars': trimmedText.length,
          'hasAttachment': hasAttachment,
        },
      ),
    );

    try {
      final identityReply = _identityReplyFor(trimmedText);
      if (identityReply != null) {
        await repository.updateAssistantMessage(
          messageId: assistantMessageId,
          text: identityReply,
        );
        unawaited(
          diagnostics.logEvent(
            scope: 'ai.chat',
            event: 'message_done',
            data: <String, Object?>{
              'conversationId': conversationId,
              'assistantMessageId': assistantMessageId,
              'elapsedMs': totalWatch.elapsedMilliseconds,
              'chatOutcome': 'identity_reply',
              'visibleResponseChars': identityReply.length,
            },
          ),
        );
        return;
      }

      if (!hasAttachment) {
        final actionResult =
            await actionHandler.tryHandleActionRequest(trimmedText);
        if (actionResult != null) {
          await repository.updateAssistantMessage(
            messageId: assistantMessageId,
            text: actionResult.message,
          );
          unawaited(
            diagnostics.logEvent(
              scope: 'ai.chat',
              event: 'message_done',
              data: <String, Object?>{
                'conversationId': conversationId,
                'assistantMessageId': assistantMessageId,
                'elapsedMs': totalWatch.elapsedMilliseconds,
                'handledByActionService': true,
                'chatOutcome': _chatOutcomeForActionStatus(actionResult.status),
                'actionKind': actionResult.actionKind,
                'actionStatus': actionResult.status.name,
                'appliedCount': actionResult.appliedCount,
                'visibleResponseChars': actionResult.message.length,
              },
            ),
          );
          return;
        }
      }

      final attachmentText = hasAttachment
          ? await _loadAttachmentText(normalizedAttachmentPath)
          : null;
      final imageInput = hasAttachment && runtimeCapabilities.supportsImageChat
          ? await imageInputPreprocessor?.prepare(normalizedAttachmentPath!)
          : null;
      final usedVision = imageInput != null;
      final systemPrompt = (await promptLoader()).trim();
      final prompt = await _buildPrompt(
        conversationId: conversationId,
        systemPrompt: systemPrompt,
      );
      final multimodalTextPayload = imageInput == null
          ? null
          : _buildMultimodalChatTextPayload(
              systemPrompt: systemPrompt,
              userText: trimmedText,
              attachmentText: attachmentText,
              attachmentPath: normalizedAttachmentPath,
              attachmentMimeType: imageInput.mimeType,
            );
      final effectivePrompt = multimodalTextPayload ?? prompt;
      if (hasAttachment) {
        final fallbackReason = usedVision
            ? null
            : runtimeCapabilities.supportsImageChat
                ? 'image_prepare_failed_or_empty'
                : 'runtime_ocr_only';
        unawaited(
          diagnostics.logEvent(
            scope: 'ai.chat',
            event: 'attachment_context_built',
            data: <String, Object?>{
              'conversationId': conversationId,
              'assistantMessageId': assistantMessageId,
              'hasAttachment': true,
              'attachmentPathPresent': true,
              'ocrChars': attachmentText?.length ?? 0,
              'ocrAvailable': attachmentText != null,
              'usedVision': usedVision,
              'fallbackReason': fallbackReason,
              'imageInputCount': usedVision ? 1 : 0,
              'imageBytes': imageInput?.bytes.length ?? 0,
              'promptChars': effectivePrompt.length,
            },
          ),
        );
      }
      final multimodalRequest = imageInput == null
          ? null
          : AiMultimodalRequest(
              textPayload: multimodalTextPayload!,
              images: <AiImageInput>[imageInput],
            );
      final streamResult = await _streamAssistantReply(
        assistantMessageId: assistantMessageId,
        responseStream: multimodalRequest != null &&
                orchestrator is MultimodalChatInference
            ? (orchestrator as MultimodalChatInference)
                .processMultimodalChatStream(multimodalRequest)
            : orchestrator.processChatStream(prompt),
      );
      var response = streamResult.rawText;
      final responseError = _extractErrorFromJsonReply(response);
      if (responseError != null) {
        throw Exception(responseError);
      }
      var normalized = _normalizeAssistantReply(response);
      if (normalized.needsRetry) {
        await repository.updateAssistantMessageProgress(
          messageId: assistantMessageId,
          text: '',
        );
        final retryPrompt = _buildDirectRetryPrompt(
          userText: trimmedText,
          attachmentPath: normalizedAttachmentPath,
          attachmentText: attachmentText,
        );
        final retryStreamResult = await _streamAssistantReply(
          assistantMessageId: assistantMessageId,
          responseStream: imageInput != null &&
                  orchestrator is MultimodalChatInference
              ? (orchestrator as MultimodalChatInference)
                  .processMultimodalChatStream(
                  AiMultimodalRequest(
                    textPayload: _buildMultimodalChatTextPayload(
                      systemPrompt: systemPrompt,
                      userText: trimmedText,
                      attachmentText: attachmentText,
                      directReplyOnly: true,
                    ),
                    images: <AiImageInput>[imageInput],
                  ),
                )
              : orchestrator.processChatStream(retryPrompt),
        );
        response = retryStreamResult.rawText;
        final retryResponseError = _extractErrorFromJsonReply(response);
        if (retryResponseError != null) {
          throw Exception(retryResponseError);
        }
        normalized = _normalizeAssistantReply(response);
      }
      if (normalized.text.isEmpty) {
        throw Exception('AI returned an empty reply.');
      }
      await repository.updateAssistantMessage(
        messageId: assistantMessageId,
        text: normalized.text,
      );
      unawaited(
        diagnostics.logEvent(
          scope: 'ai.chat',
          event: 'message_done',
          data: <String, Object?>{
            'conversationId': conversationId,
            'assistantMessageId': assistantMessageId,
            'elapsedMs': totalWatch.elapsedMilliseconds,
            'chatOutcome': 'assistant_reply',
            'promptChars': effectivePrompt.length,
            'rawResponseChars': response.length,
            'visibleResponseChars': normalized.text.length,
            'firstChunkMs': streamResult.firstChunkMs,
          },
        ),
      );
    } catch (error) {
      await repository.markAssistantMessageFailed(
        messageId: assistantMessageId,
        error: '$error',
      );
      unawaited(
        diagnostics.logEvent(
          scope: 'ai.chat',
          event: 'message_failed',
          data: <String, Object?>{
            'conversationId': conversationId,
            'assistantMessageId': assistantMessageId,
            'elapsedMs': totalWatch.elapsedMilliseconds,
            'error': '$error',
          },
        ),
      );
    }
  }

  String _chatOutcomeForActionStatus(AiChatActionStatus status) {
    switch (status) {
      case AiChatActionStatus.executed:
        return 'action_executed';
      case AiChatActionStatus.rejected:
        return 'action_rejected';
      case AiChatActionStatus.parseFailure:
        return 'action_parse_failure';
    }
  }

  String? _identityReplyFor(String userText) {
    final normalized = userText.trim().toLowerCase();
    if (normalized.isEmpty) {
      return null;
    }

    const namePatterns = <String>[
      'what is your name',
      "what's your name",
      'who are you',
      'your name',
      'tell me your name',
    ];
    const modelPatterns = <String>[
      'which ai are you',
      'what ai are you',
      'which model are you',
      'what model are you',
      'what ai is this',
      'what model is this',
    ];

    if (namePatterns.any(normalized.contains) ||
        modelPatterns.any(normalized.contains)) {
      return _assistantIdentityReply;
    }
    return null;
  }

  Future<_ChatStreamResult> _streamAssistantReply({
    required int assistantMessageId,
    required Stream<String> responseStream,
  }) async {
    final watch = Stopwatch()..start();
    final rawBuffer = StringBuffer();
    var lastVisibleReply = '';
    var lastPersistedReply = '';
    var lastPersistedAt = DateTime.fromMillisecondsSinceEpoch(0);
    int? firstChunkMs;

    await for (final chunk in responseStream) {
      if (chunk.isEmpty) {
        continue;
      }
      firstChunkMs ??= watch.elapsedMilliseconds;
      rawBuffer.write(chunk);
      final visibleReply = _normalizeStreamingReply(rawBuffer.toString());
      if (visibleReply == lastVisibleReply) {
        continue;
      }
      lastVisibleReply = visibleReply;
      if (!_shouldPersistStreamingProgress(
        visibleReply: visibleReply,
        lastPersistedReply: lastPersistedReply,
        lastPersistedAt: lastPersistedAt,
      )) {
        continue;
      }
      lastPersistedReply = visibleReply;
      lastPersistedAt = DateTime.now();
      await repository.updateAssistantMessageProgress(
        messageId: assistantMessageId,
        text: visibleReply,
      );
    }

    final finalVisibleReply = _normalizeStreamingReply(rawBuffer.toString());
    if (finalVisibleReply != lastPersistedReply) {
      await repository.updateAssistantMessageProgress(
        messageId: assistantMessageId,
        text: finalVisibleReply,
      );
    }
    return _ChatStreamResult(
      rawText: rawBuffer.toString(),
      firstChunkMs: firstChunkMs,
    );
  }

  bool _shouldPersistStreamingProgress({
    required String visibleReply,
    required String lastPersistedReply,
    required DateTime lastPersistedAt,
  }) {
    if (visibleReply.isEmpty) {
      return false;
    }
    if (lastPersistedReply.isEmpty) {
      return true;
    }
    final now = DateTime.now();
    final enoughTimePassed =
        now.difference(lastPersistedAt) >= _chatProgressMinWriteInterval;
    final enoughNewChars =
        visibleReply.length - lastPersistedReply.length >=
            _chatProgressMinNewChars;
    return enoughTimePassed || enoughNewChars;
  }

  Future<String> _buildPrompt({
    required int conversationId,
    required String systemPrompt,
  }) async {
    final messages = await repository.getMessages(
      conversationId,
      limit: _chatContextWindow,
    );
    final conversation = <Map<String, String>>[];

    for (final message in messages) {
      if (message.status == AiChatMessageStatus.failed.value) continue;
      final role = AiChatMessageRole.fromValue(message.role);
      if (role == AiChatMessageRole.assistant &&
          message.status == AiChatMessageStatus.pending.value) {
        continue;
      }
      final content = await _formatMessageContent(message);
      if (content.isEmpty) continue;
      conversation.add(<String, String>{
        'role': role == AiChatMessageRole.user ? 'user' : 'assistant',
        'content': content,
      });
    }

    return _buildChatRequestPayload(
      systemPrompt: systemPrompt,
      conversation: conversation,
    );
  }

  String _buildDirectRetryPrompt({
    required String userText,
    String? attachmentPath,
    String? attachmentText,
  }) {
    final buffer = StringBuffer();

    final trimmedText = userText.trim();
    if (trimmedText.isNotEmpty) {
      buffer.writeln(trimmedText);
    } else {
      buffer.writeln('Reply to the attached image briefly.');
    }

    final normalizedAttachmentPath = attachmentPath?.trim();
    if (normalizedAttachmentPath != null &&
        normalizedAttachmentPath.isNotEmpty) {
      final fileName =
          normalizedAttachmentPath.replaceAll('\\', '/').split('/').last;
      buffer.writeln();
      buffer.writeln('[Image attached: $fileName]');
      final normalizedAttachmentText = _normalizeAttachmentText(attachmentText);
      if (normalizedAttachmentText != null) {
        buffer.writeln();
        buffer.writeln('[Image text OCR]');
        buffer.writeln(normalizedAttachmentText);
      }
    }

    return _buildChatRequestPayload(
      systemPrompt:
          'Answer with only the final reply in plain text. No <think>. One or two short sentences.',
      conversation: <Map<String, String>>[
        <String, String>{
          'role': 'user',
          'content': buffer.toString().trim(),
        },
      ],
    );
  }

  String _buildMultimodalChatTextPayload({
    required String systemPrompt,
    required String userText,
    String? attachmentText,
    String? attachmentPath,
    String? attachmentMimeType,
    bool directReplyOnly = false,
  }) {
    final trimmedText = userText.trim();
    final normalizedAttachmentText = _normalizeAttachmentText(attachmentText);
    final normalizedAttachmentPath = attachmentPath?.trim();
    final normalizedAttachmentMimeType = attachmentMimeType?.trim();
    return jsonEncode(<String, Object?>{
      'system_prompt': systemPrompt,
      'prompt_version': aiChatPromptVersion,
      'operation_mode': 'multimodal_chat',
      'user_text':
          trimmedText.isNotEmpty ? trimmedText : 'Describe the attached image briefly.',
      if (normalizedAttachmentText != null) 'ocr_text': normalizedAttachmentText,
      if (normalizedAttachmentPath != null && normalizedAttachmentPath.isNotEmpty)
        'attachment_path': normalizedAttachmentPath,
      if (normalizedAttachmentMimeType != null &&
          normalizedAttachmentMimeType.isNotEmpty)
        'attachment_mime_type': normalizedAttachmentMimeType,
      if (directReplyOnly) 'direct_reply_only': true,
    });
  }

  String _buildChatRequestPayload({
    required String systemPrompt,
    required List<Map<String, String>> conversation,
  }) {
    return jsonEncode(<String, Object?>{
      'system_prompt': systemPrompt,
      'prompt_version': aiChatPromptVersion,
      'operation_mode': 'chat_reply',
      'conversation': conversation,
    });
  }

  _NormalizedAssistantReply _normalizeAssistantReply(String raw) {
    final hadThinkTag = raw.toLowerCase().contains('<think>');
    final hadModelControl = _hasModelControlArtifact(raw);
    var trimmed = _cleanAssistantReplyArtifacts(raw).trim();
    if (trimmed.startsWith('Assistant:')) {
      trimmed = trimmed.substring('Assistant:'.length).trimLeft();
    }
    if (_looksLikeReasoningLeak(trimmed)) {
      return const _NormalizedAssistantReply(text: '', needsRetry: true);
    }
    if (trimmed.startsWith('{') && trimmed.endsWith('}')) {
      final jsonText = _extractTextFromJsonReply(trimmed);
      if (jsonText != null && jsonText.isNotEmpty) {
        return _NormalizedAssistantReply(text: jsonText);
      }
      return const _NormalizedAssistantReply(
        text:
            'The model returned note-format output instead of chat text. Try asking again more directly.',
      );
    }
    return _NormalizedAssistantReply(
      text: trimmed,
      needsRetry: (hadThinkTag || hadModelControl) && trimmed.isEmpty,
    );
  }

  String _normalizeStreamingReply(String raw) {
    final visible = _cleanAssistantReplyArtifacts(raw).trimLeft();
    if (_looksLikeReasoningLeak(visible)) {
      return '';
    }
    return visible;
  }

  String _cleanAssistantReplyArtifacts(String raw) {
    var text = raw
        .replaceAll(_thinkBlockPattern, '')
        .replaceAll(_gemmaThoughtBlockPattern, '')
        .replaceAll(_gemmaOpenThoughtPattern, '')
        .replaceAll('<|im_start|>assistant', '')
        .replaceAll('<|im_end|>', '');
    text = _dropReasoningBeforeLooseGemmaBoundary(text);
    return text.replaceAll(_gemmaControlTokenPattern, '').trimLeft();
  }

  String _dropReasoningBeforeLooseGemmaBoundary(String text) {
    var markerStart = -1;
    var markerEnd = -1;
    for (final marker in const <String>[
      '<channel|>',
      '<channel>',
      '<|channel>final',
    ]) {
      final index = text.toLowerCase().lastIndexOf(marker.toLowerCase());
      if (index > markerStart) {
        markerStart = index;
        markerEnd = index + marker.length;
      }
    }
    if (markerStart <= 0 || markerEnd <= markerStart) {
      return text;
    }
    final beforeMarker = text.substring(0, markerStart);
    if (!_looksLikeReasoningLeak(beforeMarker)) {
      return text;
    }
    return text.substring(markerEnd);
  }

  bool _hasModelControlArtifact(String raw) {
    return _gemmaControlTokenPattern.hasMatch(raw) ||
        raw.toLowerCase().contains('<|channel>thought');
  }

  bool _looksLikeReasoningLeak(String text) {
    final normalized = text.trimLeft().toLowerCase();
    if (normalized.isEmpty) {
      return false;
    }
    if (normalized.contains('<|channel') ||
        normalized.contains('<channel|>') ||
        normalized.contains('<channel>')) {
      return true;
    }
    return normalized.startsWith('the user said') ||
        normalized.startsWith('the user asked') ||
        normalized.startsWith('the user wants') ||
        normalized.startsWith('i should ') ||
        normalized.contains(' i should ');
  }

  Future<String> _formatMessageContent(AiChatMessage message) async {
    final text = message.content.trim();
    final attachmentPath = message.attachmentPath?.trim();
    final buffer = StringBuffer();
    if (text.isNotEmpty) {
      buffer.writeln(text);
    }
    if (attachmentPath != null && attachmentPath.isNotEmpty) {
      if (buffer.isNotEmpty) {
        buffer.writeln();
      }
      final normalized = attachmentPath.replaceAll('\\', '/');
      final fileName = normalized.split('/').last;
      buffer.writeln('[Image attached: $fileName]');
      final attachmentText = await _loadAttachmentText(attachmentPath);
      final normalizedAttachmentText = _normalizeAttachmentText(attachmentText);
      if (normalizedAttachmentText != null) {
        buffer.writeln();
        buffer.writeln('[Image text OCR]');
        buffer.writeln(normalizedAttachmentText);
      }
    }
    return buffer.toString().trim();
  }

  Future<String?> _loadAttachmentText(String? attachmentPath) async {
    final normalizedAttachmentPath = attachmentPath?.trim();
    if (normalizedAttachmentPath == null ||
        normalizedAttachmentPath.isEmpty ||
        attachmentTextLoader == null) {
      return null;
    }
    final cached = _attachmentTextCache.putIfAbsent(
      normalizedAttachmentPath,
      () async {
        try {
          final extracted = await attachmentTextLoader!(
            normalizedAttachmentPath,
          );
          return _normalizeAttachmentText(extracted);
        } catch (_) {
          return null;
        }
      },
    );
    return cached;
  }

  String? _normalizeAttachmentText(String? rawText) {
    final normalized = rawText?.trim();
    if (normalized == null || normalized.isEmpty) {
      return null;
    }
    if (normalized.length <= _maxPromptImageTextChars) {
      return normalized;
    }
    return '${normalized.substring(0, _maxPromptImageTextChars).trimRight()}...';
  }

  String? _extractTextFromJsonReply(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      for (final key in const ['reply', 'response', 'message', 'answer']) {
        final value = decoded[key];
        if (value is String && value.trim().isNotEmpty) {
          return value.trim();
        }
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  String? _extractErrorFromJsonReply(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      final error = decoded['error'];
      if (error is String && error.trim().isNotEmpty) {
        return error.trim();
      }
      return null;
    } catch (_) {
      return null;
    }
  }
}

class _NormalizedAssistantReply {
  const _NormalizedAssistantReply({
    required this.text,
    this.needsRetry = false,
  });

  final String text;
  final bool needsRetry;
}

class _ChatStreamResult {
  const _ChatStreamResult({
    required this.rawText,
    required this.firstChunkMs,
  });

  final String rawText;
  final int? firstChunkMs;
}

class AiChatBusyException implements Exception {
  const AiChatBusyException();
}
