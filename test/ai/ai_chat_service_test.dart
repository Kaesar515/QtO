import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/ai/ai_orchestrator.dart';
import 'package:mind_flow/ai/application/ai_chat_action_service.dart';
import 'package:mind_flow/ai/application/ai_chat_service.dart';
import 'package:mind_flow/ai/domain/entities/ai_chat_message_status.dart';
import 'package:mind_flow/database/ai_chat_repository.dart';
import 'package:mind_flow/database/app_database.dart';

class _FakeChatInference implements ChatInference {
  _FakeChatInference({
    this.response = 'Test reply',
    this.throwError = false,
  });

  final String response;
  final bool throwError;
  String? lastPrompt;

  @override
  Future<String> processChat(String prompt, {String modelFileName = ''}) async {
    lastPrompt = prompt;
    if (throwError) {
      throw Exception('chat failed');
    }
    return response;
  }
}

class _NoopChatActionHandler implements ChatActionHandler {
  @override
  Future<AiChatActionResult?> tryHandleActionRequest(String userMessage) async {
    return null;
  }
}

class _FakeChatActionHandler implements ChatActionHandler {
  _FakeChatActionHandler(this.result);

  final AiChatActionResult? result;
  String? lastUserMessage;

  @override
  Future<AiChatActionResult?> tryHandleActionRequest(String userMessage) async {
    lastUserMessage = userMessage;
    return result;
  }
}

void main() {
  group('AiChatService', () {
    late AppDatabase db;
    late AiChatRepository repository;

    setUp(() {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      repository = AiChatRepository(db);
    });

    tearDown(() async {
      await db.close();
    });

    test('stores user message and successful assistant reply', () async {
      final inference = _FakeChatInference(response: 'Local answer');
      final service = AiChatService(
        repository: repository,
        orchestrator: inference,
        actionHandler: _NoopChatActionHandler(),
        promptLoader: () async => 'You are a chat assistant.',
      );
      final conversationId = await service.createConversation();

      await service.sendMessage(
        conversationId: conversationId,
        text: 'Hello chat',
      );

      final messages = await repository.getMessages(conversationId);

      expect(messages, hasLength(2));
      expect(messages.first.content, 'Hello chat');
      expect(messages.last.content, 'Local answer');
      expect(messages.last.status, AiChatMessageStatus.sent.value);
      expect(inference.lastPrompt, contains('Hello chat'));
      expect(inference.lastPrompt, contains('<|im_start|>system'));
      expect(inference.lastPrompt, contains('<|im_start|>user'));
      expect(inference.lastPrompt, contains('<|im_start|>assistant'));
    });

    test('marks assistant placeholder as failed when inference throws', () async {
      final inference = _FakeChatInference(throwError: true);
      final service = AiChatService(
        repository: repository,
        orchestrator: inference,
        actionHandler: _NoopChatActionHandler(),
        promptLoader: () async => 'You are a chat assistant.',
      );
      final conversationId = await service.createConversation();

      await service.sendMessage(
        conversationId: conversationId,
        text: 'This should fail',
      );

      final messages = await repository.getMessages(conversationId);

      expect(messages, hasLength(2));
      expect(messages.last.status, AiChatMessageStatus.failed.value);
      expect(messages.last.error, contains('chat failed'));
    });

    test('includes attachment marker in the prompt and persists attachment', () async {
      final inference = _FakeChatInference(response: 'Please describe the photo.');
      final service = AiChatService(
        repository: repository,
        orchestrator: inference,
        actionHandler: _NoopChatActionHandler(),
        promptLoader: () async => 'You are a chat assistant.',
      );
      final conversationId = await service.createConversation();

      await service.sendMessage(
        conversationId: conversationId,
        text: '',
        attachmentPath: r'C:\photos\test_image.png',
      );

      final messages = await repository.getMessages(conversationId);

      expect(messages.first.attachmentPath, r'C:\photos\test_image.png');
      expect(inference.lastPrompt, contains('[Image attached: test_image.png]'));
    });

    test('strips think tags from chat replies', () async {
      final inference = _FakeChatInference(
        response: '<think>internal reasoning</think>\n\n3',
      );
      final service = AiChatService(
        repository: repository,
        orchestrator: inference,
        actionHandler: _NoopChatActionHandler(),
        promptLoader: () async => 'You are a chat assistant.',
      );
      final conversationId = await service.createConversation();

      await service.sendMessage(
        conversationId: conversationId,
        text: 'What is 1 + 2?',
      );

      final messages = await repository.getMessages(conversationId);

      expect(messages.last.content, '3');
      expect(messages.last.thinking, 'internal reasoning');
    });

    test('uses direct chat actions without calling the model', () async {
      final inference = _FakeChatInference(response: 'This should not be used');
      final actionHandler = _FakeChatActionHandler(
        const AiChatActionResult(message: 'Task created: Buy milk.'),
      );
      final service = AiChatService(
        repository: repository,
        orchestrator: inference,
        actionHandler: actionHandler,
        promptLoader: () async => 'You are a chat assistant.',
      );
      final conversationId = await service.createConversation();

      await service.sendMessage(
        conversationId: conversationId,
        text: 'Create a task to buy milk tomorrow',
      );

      final messages = await repository.getMessages(conversationId);

      expect(actionHandler.lastUserMessage, 'Create a task to buy milk tomorrow');
      expect(messages.last.content, 'Task created: Buy milk.');
      expect(inference.lastPrompt, isNull);
    });
  });
}
