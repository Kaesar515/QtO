import 'package:flutter/services.dart';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mind_flow/ai/ai_orchestrator.dart';
import 'package:mind_flow/ai/application/ai_chat_action_service.dart';
import 'package:mind_flow/ai/domain/entities/ai_chat_message_role.dart';
import 'package:mind_flow/ai/domain/entities/ai_chat_message_status.dart';
import 'package:mind_flow/database/ai_chat_repository.dart';
import 'package:mind_flow/database/app_database.dart';

typedef ChatPromptLoader = Future<String> Function();

const aiChatPromptVersion = 'mindflow-chat-v2';
const _chatPromptAsset = 'assets/prompts/ai_chat_system_prompt.txt';
const _chatContextWindow = 12;

final chatConversationsProvider =
    StreamProvider.autoDispose<List<AiChatConversation>>((ref) {
  return ref.watch(aiChatRepositoryProvider).watchConversations();
});

final chatMessagesProvider =
    StreamProvider.autoDispose.family<List<AiChatMessage>, int>((ref, conversationId) {
  return ref.watch(aiChatRepositoryProvider).watchMessages(conversationId);
});

final aiChatServiceProvider = Provider<AiChatService>((ref) {
  final repository = ref.watch(aiChatRepositoryProvider);
  final orchestrator = ref.watch(chatInferenceProvider);
  final actionHandler = ref.watch(aiChatActionHandlerProvider);
  return AiChatService(
    repository: repository,
    orchestrator: orchestrator,
    actionHandler: actionHandler,
    promptLoader: () => rootBundle.loadString(_chatPromptAsset),
  );
});

final chatInferenceProvider = Provider<ChatInference>((ref) {
  return ref.watch(aiOrchestratorProvider);
});

class AiChatService {
  const AiChatService({
    required this.repository,
    required this.orchestrator,
    required this.actionHandler,
    required this.promptLoader,
  });

  final AiChatRepository repository;
  final ChatInference orchestrator;
  final ChatActionHandler actionHandler;
  final ChatPromptLoader promptLoader;

  Future<int> createConversation() {
    return repository.createConversation();
  }

  Future<void> sendMessage({
    required int conversationId,
    required String text,
    String? attachmentPath,
  }) async {
    final trimmedText = text.trim();
    final normalizedAttachmentPath = attachmentPath?.trim();
    if (trimmedText.isEmpty && (normalizedAttachmentPath == null || normalizedAttachmentPath.isEmpty)) {
      return;
    }

    await repository.addMessage(
      conversationId: conversationId,
      role: AiChatMessageRole.user,
      text: trimmedText,
      attachmentPath: normalizedAttachmentPath,
    );

    final assistantMessageId = await repository.addMessage(
      conversationId: conversationId,
      role: AiChatMessageRole.assistant,
      text: '',
      status: AiChatMessageStatus.pending,
    );

    try {
      final actionResult = await actionHandler.tryHandleActionRequest(trimmedText);
      if (actionResult != null) {
        await repository.updateAssistantMessage(
          messageId: assistantMessageId,
          text: actionResult.message,
        );
        return;
      }

      final prompt = await _buildPrompt(
        conversationId: conversationId,
      );
      final response = await orchestrator.processChat(prompt);
      final normalized = _normalizeAssistantReply(response);
      if (normalized.text.isEmpty) {
        throw Exception('AI returned an empty reply.');
      }
      await repository.updateAssistantMessage(
        messageId: assistantMessageId,
        text: normalized.text,
        thinking: normalized.thinking,
      );
    } catch (error) {
      await repository.markAssistantMessageFailed(
        messageId: assistantMessageId,
        error: '$error',
      );
    }
  }

  Future<String> _buildPrompt({
    required int conversationId,
  }) async {
    final systemPrompt = await promptLoader();
    final messages = await repository.getMessages(
      conversationId,
      limit: _chatContextWindow,
    );
    final buffer = StringBuffer()
      ..writeln('<|im_start|>system')
      ..writeln(systemPrompt.trim())
      ..writeln()
      ..writeln('Prompt version: $aiChatPromptVersion')
      ..writeln('Timezone offset minutes: ${DateTime.now().timeZoneOffset.inMinutes}')
      ..writeln('Now ISO: ${DateTime.now().toIso8601String()}')
      ..writeln()
      ..writeln('Additional rules:')
      ..writeln('- Reply as a direct helpful assistant.')
      ..writeln('- Do not output JSON, YAML, XML, or schemas.')
      ..writeln('- If useful, you may place brief draft reasoning inside <think>...</think> before the final answer.')
      ..writeln('- Keep any <think> content concise and keep the final answer outside the tags.')
      ..writeln('- If the user attached an image, acknowledge it and ask for description when visual details matter.')
      ..writeln('<|im_end|>');

    for (final message in messages) {
      if (message.status == AiChatMessageStatus.failed.value) continue;
      final role = AiChatMessageRole.fromValue(message.role);
      if (role == AiChatMessageRole.assistant &&
          message.status == AiChatMessageStatus.pending.value) {
        continue;
      }
      final content = _formatMessageContent(message);
      if (content.isEmpty) continue;
      final speaker = role == AiChatMessageRole.user ? 'user' : 'assistant';
      buffer
        ..writeln('<|im_start|>$speaker')
        ..writeln(content)
        ..writeln('<|im_end|>');
    }

    buffer.writeln('<|im_start|>assistant');

    return buffer.toString();
  }

  _NormalizedAssistantReply _normalizeAssistantReply(String raw) {
    var trimmed = raw.trim();
    final thinkingParts = RegExp(
      r'<think>([\s\S]*?)</think>',
      caseSensitive: false,
    ).allMatches(trimmed).map((match) => match.group(1)?.trim() ?? '').where((item) => item.isNotEmpty).toList(growable: false);
    trimmed = trimmed
        .replaceAll(RegExp(r'<think>[\s\S]*?</think>\s*', caseSensitive: false), '')
        .replaceAll('<|im_start|>assistant', '')
        .replaceAll('<|im_end|>', '')
        .trim();
    if (trimmed.startsWith('Assistant:')) {
      trimmed = trimmed.substring('Assistant:'.length).trimLeft();
    }
    if (trimmed.startsWith('{') && trimmed.endsWith('}')) {
      final jsonText = _extractTextFromJsonReply(trimmed);
      if (jsonText != null && jsonText.isNotEmpty) {
        return _NormalizedAssistantReply(
          text: jsonText,
          thinking: thinkingParts.isEmpty ? null : thinkingParts.join('\n\n'),
        );
      }
      return const _NormalizedAssistantReply(
        text: 'The model returned note-format output instead of chat text. Try asking again more directly.',
      );
    }
    return _NormalizedAssistantReply(
      text: trimmed,
      thinking: thinkingParts.isEmpty ? null : thinkingParts.join('\n\n'),
    );
  }

  String _formatMessageContent(AiChatMessage message) {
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
    }
    return buffer.toString().trim();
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
}

class _NormalizedAssistantReply {
  const _NormalizedAssistantReply({
    required this.text,
    this.thinking,
  });

  final String text;
  final String? thinking;
}
