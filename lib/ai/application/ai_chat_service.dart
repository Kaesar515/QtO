import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mind_flow/ai/ai_orchestrator.dart';
import 'package:mind_flow/ai/application/ai_chat_action_service.dart';
import 'package:mind_flow/ai/application/ai_image_input_preprocessor.dart';
import 'package:mind_flow/ai/application/ai_runtime_manager.dart';
import 'package:mind_flow/ai/domain/ai_disabled_exception.dart';
import 'package:mind_flow/ai/domain/ai_multimodal_request.dart';
import 'package:mind_flow/ai/domain/ai_runtime_capabilities.dart';
import 'package:mind_flow/ai/domain/entities/ai_chat_message_role.dart';
import 'package:mind_flow/ai/domain/entities/ai_chat_message_status.dart';
import 'package:mind_flow/ai/model_catalog.dart';
import 'package:mind_flow/database/ai_chat_repository.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/diagnostics/app_diagnostics.dart';
import 'package:mind_flow/platform/note_photo_text_extractor.dart';
import 'package:mind_flow/ui/state/ai_mode_preferences.dart';

typedef ChatPromptLoader = Future<String> Function();
typedef ChatAttachmentTextLoader = Future<String?> Function(
    String attachmentPath);
typedef ChatVisionReadinessChecker = Future<AiChatVisionReadinessResult>
    Function();

const aiChatPromptVersion = 'mindflow-chat-v4-gemma';
const _chatPromptAsset = 'assets/prompts/ai_chat_system_prompt.txt';
const _chatContextWindow = 6;
const _maxPromptImageTextChars = 1200;
const _ocrOnlyTextQuestionPhrases = <String>[
  'what is written',
  'what does it say',
  'read the text',
  'read this text',
  'extract the text',
  'transcribe',
  'ocr',
  'text in the image',
  'text on the image',
  'text in this image',
  'text on this image',
];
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
const _chatProgressMinWriteInterval = Duration(milliseconds: 80);
const _chatProgressMinNewChars = 12;
const _chatAutoVisionRetryCooldown = Duration(minutes: 10);

@immutable
class AiChatVisionReadinessResult {
  const AiChatVisionReadinessResult({
    required this.runtimeCapabilities,
    required this.probeAttempted,
    this.failureClass,
    this.skippedReason,
  });

  final AiRuntimeCapabilities runtimeCapabilities;
  final bool probeAttempted;
  final String? failureClass;
  final String? skippedReason;
}

final chatConversationsProvider =
    StreamProvider.autoDispose<List<AiChatConversation>>((ref) {
  return ref.watch(aiChatRepositoryProvider).watchConversations();
});

final chatMessagesProvider = StreamProvider.autoDispose
    .family<List<AiChatMessage>, int>((ref, conversationId) {
  return ref.watch(aiChatRepositoryProvider).watchMessages(conversationId);
});

final Provider<AiChatService> aiChatServiceProvider =
    Provider<AiChatService>((ref) {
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
    aiEnabledResolver: () => ref.read(aiWorkAllowedProvider),
    imageVisionReadinessChecker: () async {
      final currentCapabilities = ref.read(aiRuntimeCapabilitiesProvider);
      if (currentCapabilities.supportsImageChat) {
        return AiChatVisionReadinessResult(
          runtimeCapabilities: currentCapabilities,
          probeAttempted: false,
        );
      }

      final latestProbe = await ref.read(aiRuntimeVisionProbeProvider.future);
      if (latestProbe != null &&
          !latestProbe.passed &&
          DateTime.now().difference(latestProbe.checkedAt) <
              _chatAutoVisionRetryCooldown) {
        return AiChatVisionReadinessResult(
          runtimeCapabilities: currentCapabilities,
          probeAttempted: false,
          failureClass: latestProbe.failureClass,
          skippedReason: 'recent_probe_failure',
        );
      }

      final noteVisionProbePassed =
          ref.read(aiRuntimeNoteVisionProbeProvider).valueOrNull?.passed;
      final runtimeManager = ref.read(aiRuntimeManagerProvider);
      final result = await runtimeManager.runVisionProbeForActiveModel();
      ref.invalidate(aiRuntimeVisionProbeProvider);
      return AiChatVisionReadinessResult(
        runtimeCapabilities: runtimeManager.runtimeCapabilities(
          visionProbePassedOverride: result.passed,
          noteVisionProbePassedOverride: noteVisionProbePassed,
        ),
        probeAttempted: true,
        failureClass: result.failureClass,
      );
    },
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
    bool Function()? aiEnabledResolver,
    this.imageVisionReadinessChecker,
    this.attachmentTextLoader,
    Duration? imageVisionAutoRetryCooldown,
  })  : runtimeCapabilities = runtimeCapabilities ??
            const AiRuntimeCapabilities(
              supportsTextChat: true,
              supportsTextNoteRefine: true,
              supportsImageChat: false,
              supportsImageNoteRefine: false,
            ),
        imageVisionAutoRetryCooldown =
            imageVisionAutoRetryCooldown ?? _chatAutoVisionRetryCooldown,
        _aiEnabledResolver = aiEnabledResolver ?? (() => true),
        _attachmentTextCache = <String, Future<String?>>{};

  final AiChatRepository repository;
  final ChatInference orchestrator;
  final ChatActionHandler actionHandler;
  final ChatPromptLoader promptLoader;
  final AppDiagnosticsService diagnostics;
  final AiRuntimeCapabilities runtimeCapabilities;
  final AiImageInputPreprocessor? imageInputPreprocessor;
  final bool Function() _aiEnabledResolver;
  final ChatVisionReadinessChecker? imageVisionReadinessChecker;
  final ChatAttachmentTextLoader? attachmentTextLoader;
  final Duration imageVisionAutoRetryCooldown;
  final Map<String, Future<String?>> _attachmentTextCache;
  DateTime? _lastFailedAutoVisionReadinessCheckAt;

  void _throwIfAiDisabled() {
    if (!_aiEnabledResolver()) {
      throw const AiDisabledException();
    }
  }

  Future<void> _failAssistantForDisabledMode(int messageId) {
    return repository.markAssistantMessageFailed(
      messageId: messageId,
      error: 'Local AI was disabled before the reply completed.',
    );
  }

  Future<void> _ensureAiStillEnabled(int messageId) async {
    if (_aiEnabledResolver()) {
      return;
    }
    await _failAssistantForDisabledMode(messageId);
    throw const AiDisabledException();
  }

  Future<int> createConversation() {
    _throwIfAiDisabled();
    return repository.createConversation();
  }

  Future<void> sendMessage({
    required int conversationId,
    required String text,
    String? attachmentPath,
  }) async {
    _throwIfAiDisabled();
    final totalWatch = Stopwatch()..start();
    final trimmedText = text.trim();
    var normalizedAttachmentPath = attachmentPath?.trim();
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
      await _ensureAiStillEnabled(assistantMessageId);
      if (hasAttachment) {
        final turn = await repository.getMessages(conversationId, limit: 2);
        normalizedAttachmentPath = turn.first.attachmentPath;
      }
      final identityReply = _identityReplyFor(trimmedText);
      if (identityReply != null) {
        await _ensureAiStillEnabled(assistantMessageId);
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
          await _ensureAiStillEnabled(assistantMessageId);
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

      var effectiveRuntimeCapabilities = runtimeCapabilities;
      final attachmentText = hasAttachment
          ? await _loadAttachmentText(normalizedAttachmentPath)
          : null;
      await _ensureAiStillEnabled(assistantMessageId);
      AiChatVisionReadinessResult? visionReadinessResult;
      var ocrOnlyImagePrompt =
          hasAttachment && !effectiveRuntimeCapabilities.supportsImageChat
              ? _buildOcrOnlyAttachmentPrompt(
                  userText: trimmedText,
                  attachmentText: attachmentText,
                )
              : null;
      if (hasAttachment &&
          !effectiveRuntimeCapabilities.supportsImageChat &&
          ocrOnlyImagePrompt == null) {
        visionReadinessResult = await _ensureImageVisionReadiness(
          conversationId: conversationId,
          assistantMessageId: assistantMessageId,
        );
        await _ensureAiStillEnabled(assistantMessageId);
        effectiveRuntimeCapabilities =
            visionReadinessResult.runtimeCapabilities;
        if (!effectiveRuntimeCapabilities.supportsImageChat) {
          ocrOnlyImagePrompt = _buildOcrOnlyAttachmentPrompt(
            userText: trimmedText,
            attachmentText: attachmentText,
          );
        }
      }
      final imageInput =
          hasAttachment && effectiveRuntimeCapabilities.supportsImageChat
              ? await imageInputPreprocessor?.prepare(normalizedAttachmentPath!)
              : null;
      final usedVision = imageInput != null;
      final fallbackReason = hasAttachment
          ? usedVision
              ? null
              : effectiveRuntimeCapabilities.supportsImageChat
                  ? 'image_prepare_failed_or_empty'
                  : visionReadinessResult?.probeAttempted == true
                      ? 'vision_readiness_check_failed_or_unavailable'
                      : 'runtime_ocr_only'
          : null;
      if (hasAttachment) {
        _logAttachmentContextBuilt(
          conversationId: conversationId,
          assistantMessageId: assistantMessageId,
          attachmentText: attachmentText,
          usedVision: usedVision,
          fallbackReason: fallbackReason,
          imageInput: imageInput,
          promptChars: ocrOnlyImagePrompt?.length ?? 0,
        );
      }
      if (ocrOnlyImagePrompt == null && hasAttachment && !usedVision) {
        await _ensureAiStillEnabled(assistantMessageId);
        final limitationReply = _ocrOnlyImageLimitationReply(
          attachmentText: attachmentText,
        );
        await repository.updateAssistantMessage(
          messageId: assistantMessageId,
          text: limitationReply,
        );
        unawaited(
          diagnostics.logEvent(
            scope: 'ai.chat',
            event: 'message_done',
            data: <String, Object?>{
              'conversationId': conversationId,
              'assistantMessageId': assistantMessageId,
              'elapsedMs': totalWatch.elapsedMilliseconds,
              'chatOutcome': 'ocr_only_image_limitation',
              'visibleResponseChars': limitationReply.length,
              'ocrAvailable': attachmentText != null,
            },
          ),
        );
        return;
      }
      await _ensureAiStillEnabled(assistantMessageId);
      final systemPrompt = (await promptLoader()).trim();
      await _ensureAiStillEnabled(assistantMessageId);
      final prompt = await _buildPrompt(
        conversationId: conversationId,
        systemPrompt: systemPrompt,
        currentUserContentOverride: ocrOnlyImagePrompt,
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
      final multimodalRequest = imageInput == null
          ? null
          : AiMultimodalRequest(
              textPayload: multimodalTextPayload!,
              images: <AiImageInput>[imageInput],
            );
      await _ensureAiStillEnabled(assistantMessageId);
      final streamResult = await _streamAssistantReply(
        assistantMessageId: assistantMessageId,
        responseStream:
            multimodalRequest != null && orchestrator is MultimodalChatInference
                ? (orchestrator as MultimodalChatInference)
                    .processMultimodalChatStream(multimodalRequest)
                : orchestrator.processChatStream(prompt),
      );
      var response = streamResult.rawText;
      _ChatStreamResult? retryStreamResult;
      final responseError = _extractErrorFromJsonReply(response);
      if (responseError != null) {
        throw Exception(responseError);
      }
      var normalized = _normalizeAssistantReply(response);
      if (normalized.needsRetry) {
        await _ensureAiStillEnabled(assistantMessageId);
        await repository.resetAssistantMessageProgress(
          messageId: assistantMessageId,
        );
        final retryPrompt = _buildDirectRetryPrompt(
          userText: trimmedText,
          attachmentPath: normalizedAttachmentPath,
          attachmentText: attachmentText,
          ocrOnlyAttachmentMode: ocrOnlyImagePrompt != null,
        );
        retryStreamResult = await _streamAssistantReply(
          assistantMessageId: assistantMessageId,
          responseStream:
              imageInput != null && orchestrator is MultimodalChatInference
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
      await _ensureAiStillEnabled(assistantMessageId);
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
            'streamChunkCount': streamResult.chunkCount,
            'streamProgressWriteCount': streamResult.progressWriteCount,
            if (retryStreamResult != null) ...<String, Object?>{
              'retryStreamChunkCount': retryStreamResult.chunkCount,
              'retryStreamProgressWriteCount':
                  retryStreamResult.progressWriteCount,
            },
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

  Future<AiChatVisionReadinessResult> _ensureImageVisionReadiness({
    required int conversationId,
    required int assistantMessageId,
  }) async {
    if (imageVisionReadinessChecker == null) {
      return AiChatVisionReadinessResult(
        runtimeCapabilities: runtimeCapabilities,
        probeAttempted: false,
        skippedReason: 'checker_unavailable',
      );
    }
    final lastFailedCheckAt = _lastFailedAutoVisionReadinessCheckAt;
    if (lastFailedCheckAt != null &&
        DateTime.now().difference(lastFailedCheckAt) <
            imageVisionAutoRetryCooldown) {
      final result = AiChatVisionReadinessResult(
        runtimeCapabilities: runtimeCapabilities,
        probeAttempted: false,
        skippedReason: 'recent_auto_check_failure',
      );
      unawaited(
        diagnostics.logEvent(
          scope: 'ai.chat',
          event: 'vision_readiness_check_result',
          data: <String, Object?>{
            'conversationId': conversationId,
            'assistantMessageId': assistantMessageId,
            'autoProbe': true,
            'capabilityBefore': runtimeCapabilities.supportsImageChat,
            'capabilityAfter': result.runtimeCapabilities.supportsImageChat,
            'probeAttempted': false,
            'failureClass': null,
            'skippedReason': result.skippedReason,
          },
        ),
      );
      return result;
    }

    unawaited(
      diagnostics.logEvent(
        scope: 'ai.chat',
        event: 'vision_readiness_check_started',
        data: <String, Object?>{
          'conversationId': conversationId,
          'assistantMessageId': assistantMessageId,
          'autoProbe': true,
          'capabilityBefore': runtimeCapabilities.supportsImageChat,
        },
      ),
    );

    try {
      final result = await imageVisionReadinessChecker!();
      if (result.probeAttempted &&
          !result.runtimeCapabilities.supportsImageChat) {
        _lastFailedAutoVisionReadinessCheckAt = DateTime.now();
      } else if (result.runtimeCapabilities.supportsImageChat) {
        _lastFailedAutoVisionReadinessCheckAt = null;
      }
      unawaited(
        diagnostics.logEvent(
          scope: 'ai.chat',
          event: 'vision_readiness_check_result',
          data: <String, Object?>{
            'conversationId': conversationId,
            'assistantMessageId': assistantMessageId,
            'autoProbe': true,
            'capabilityBefore': runtimeCapabilities.supportsImageChat,
            'capabilityAfter': result.runtimeCapabilities.supportsImageChat,
            'probeAttempted': result.probeAttempted,
            'failureClass': result.failureClass,
            'skippedReason': result.skippedReason,
          },
        ),
      );
      return result;
    } catch (error, stackTrace) {
      _lastFailedAutoVisionReadinessCheckAt = DateTime.now();
      unawaited(
        diagnostics.logError(
          scope: 'ai.chat',
          event: 'vision_readiness_check_failed',
          error: error,
          stackTrace: stackTrace,
          data: <String, Object?>{
            'conversationId': conversationId,
            'assistantMessageId': assistantMessageId,
            'autoProbe': true,
          },
        ),
      );
      return AiChatVisionReadinessResult(
        runtimeCapabilities: runtimeCapabilities,
        probeAttempted: true,
        failureClass: 'vision_readiness_exception',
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
    var chunkCount = 0;
    var progressWriteCount = 0;
    int? firstChunkMs;

    await for (final chunk in responseStream) {
      if (chunk.isEmpty) {
        continue;
      }
      firstChunkMs ??= watch.elapsedMilliseconds;
      chunkCount += 1;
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
      final accepted = await repository.updateAssistantMessageProgress(
        messageId: assistantMessageId,
        text: visibleReply,
      );
      if (accepted) {
        progressWriteCount += 1;
      }
    }

    final finalVisibleReply = _normalizeStreamingReply(rawBuffer.toString());
    if (finalVisibleReply != lastPersistedReply) {
      final accepted = await repository.updateAssistantMessageProgress(
        messageId: assistantMessageId,
        text: finalVisibleReply,
      );
      if (accepted) {
        progressWriteCount += 1;
      }
    }
    return _ChatStreamResult(
      rawText: rawBuffer.toString(),
      firstChunkMs: firstChunkMs,
      chunkCount: chunkCount,
      progressWriteCount: progressWriteCount,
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
    final enoughNewChars = visibleReply.length - lastPersistedReply.length >=
        _chatProgressMinNewChars;
    return enoughTimePassed || enoughNewChars;
  }

  Future<String> _buildPrompt({
    required int conversationId,
    required String systemPrompt,
    String? currentUserContentOverride,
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

    if (currentUserContentOverride != null && conversation.isNotEmpty) {
      final lastMessage = conversation.last;
      if (lastMessage['role'] == 'user') {
        lastMessage['content'] = currentUserContentOverride;
      }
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
    bool ocrOnlyAttachmentMode = false,
  }) {
    if (ocrOnlyAttachmentMode) {
      final ocrOnlyPrompt = _buildOcrOnlyAttachmentPrompt(
        userText: userText,
        attachmentText: attachmentText,
        directReplyOnly: true,
      );
      if (ocrOnlyPrompt != null) {
        return _buildChatRequestPayload(
          systemPrompt:
              'Answer with only the final reply in plain text. No <think>. One or two short sentences.',
          conversation: <Map<String, String>>[
            <String, String>{
              'role': 'user',
              'content': ocrOnlyPrompt,
            },
          ],
        );
      }
    }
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

  String? _buildOcrOnlyAttachmentPrompt({
    required String userText,
    required String? attachmentText,
    bool directReplyOnly = false,
  }) {
    final normalizedAttachmentText = _normalizeAttachmentText(attachmentText);
    if (normalizedAttachmentText == null) {
      return null;
    }
    if (!_looksLikeTextReadingQuestion(userText)) {
      return null;
    }
    final buffer = StringBuffer()
      ..writeln(
        'Use only the OCR text below. Do not describe objects, scenes, people, colors, or layout.',
      )
      ..writeln(
        'If the question needs image understanding beyond OCR, say image understanding is not enabled yet.',
      );
    if (directReplyOnly) {
      buffer.writeln('Answer in plain text only.');
    }
    final trimmedText = userText.trim();
    if (trimmedText.isNotEmpty) {
      buffer
        ..writeln()
        ..writeln('User request:')
        ..writeln(trimmedText);
    }
    buffer
      ..writeln()
      ..writeln('OCR text:')
      ..write(normalizedAttachmentText);
    return buffer.toString().trim();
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
      'user_text': trimmedText.isNotEmpty
          ? trimmedText
          : 'Describe the attached image briefly.',
      if (normalizedAttachmentText != null)
        'ocr_text': normalizedAttachmentText,
      if (normalizedAttachmentPath != null &&
          normalizedAttachmentPath.isNotEmpty)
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

  void _logAttachmentContextBuilt({
    required int conversationId,
    required int assistantMessageId,
    required String? attachmentText,
    required bool usedVision,
    required String? fallbackReason,
    required AiImageInput? imageInput,
    required int promptChars,
  }) {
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
          'promptChars': promptChars,
        },
      ),
    );
  }

  bool _looksLikeTextReadingQuestion(String userText) {
    final normalized = userText.trim().toLowerCase();
    if (normalized.isEmpty) {
      return false;
    }
    return _ocrOnlyTextQuestionPhrases.any(normalized.contains);
  }

  String _ocrOnlyImageLimitationReply({
    required String? attachmentText,
  }) {
    if (_normalizeAttachmentText(attachmentText) == null) {
      return "I can't inspect images yet on this build. I can only help with text OCR when the image contains readable text.";
    }
    return "I can't inspect the image itself yet. I can only use any text OCR can read from it. Ask me what is written if you want help with that text.";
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
    var visible = _cleanAssistantReplyArtifacts(raw).trimLeft();
    if (visible.startsWith('Assistant:')) {
      visible = visible.substring('Assistant:'.length).trimLeft();
    }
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
    required this.chunkCount,
    required this.progressWriteCount,
  });

  final String rawText;
  final int? firstChunkMs;
  final int chunkCount;
  final int progressWriteCount;
}

class AiChatBusyException implements Exception {
  const AiChatBusyException();
}
