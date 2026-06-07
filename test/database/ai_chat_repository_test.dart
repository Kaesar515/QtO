import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/ai/domain/entities/ai_chat_message_role.dart';
import 'package:mind_flow/ai/domain/entities/ai_chat_message_status.dart';
import 'package:mind_flow/database/ai_chat_repository.dart';
import 'package:mind_flow/database/app_database.dart';

void main() {
  group('AiChatRepository', () {
    late AppDatabase db;
    late AiChatRepository repository;

    setUp(() {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      repository = AiChatRepository(db);
    });

    tearDown(() async {
      await db.close();
    });

    test('schema includes chat tables', () async {
      final rows = await db.customSelect(
        "SELECT name FROM sqlite_master WHERE type = 'table' AND name IN ('ai_chat_conversations', 'ai_chat_messages')",
      ).get();

      expect(rows.map((row) => row.read<String>('name')).toSet(), {
        'ai_chat_conversations',
        'ai_chat_messages',
      });
    });

    test('creates conversations and orders history by latest update', () async {
      final firstId = await repository.createConversation(title: 'First chat');
      final secondId = await repository.createConversation(title: 'Second chat');

      await repository.addMessage(
        conversationId: firstId,
        role: AiChatMessageRole.user,
        text: 'hello from first',
      );

      final items = await repository.watchConversations().first;

      expect(items.first.id, firstId);
      expect(items.last.id, secondId);
    });

    test('derives title from first user message and updates assistant state', () async {
      final conversationId = await repository.createConversation();

      await repository.addMessage(
        conversationId: conversationId,
        role: AiChatMessageRole.user,
        text: 'Plan my week around 3 meetings',
      );
      final assistantMessageId = await repository.addMessage(
        conversationId: conversationId,
        role: AiChatMessageRole.assistant,
        text: '',
        status: AiChatMessageStatus.pending,
      );

      await repository.updateAssistantMessage(
        messageId: assistantMessageId,
        text: 'Here is a weekly plan.',
        thinking: 'First I grouped the meetings.',
      );

      final conversations = await repository.watchConversations().first;
      final messages = await repository.getMessages(conversationId);

      expect(conversations.single.title, 'Plan my week around 3 meetings');
      expect(messages.last.content, 'Here is a weekly plan.');
      expect(messages.last.thinking, 'First I grouped the meetings.');
      expect(messages.last.status, AiChatMessageStatus.sent.value);
    });

    test('marks assistant failure without losing history', () async {
      final conversationId = await repository.createConversation();
      await repository.addMessage(
        conversationId: conversationId,
        role: AiChatMessageRole.user,
        text: 'Test failure',
      );
      final assistantMessageId = await repository.addMessage(
        conversationId: conversationId,
        role: AiChatMessageRole.assistant,
        text: '',
        status: AiChatMessageStatus.pending,
      );

      await repository.markAssistantMessageFailed(
        messageId: assistantMessageId,
        error: 'Model timeout',
      );

      final messages = await repository.getMessages(conversationId);

      expect(messages, hasLength(2));
      expect(messages.last.status, AiChatMessageStatus.failed.value);
      expect(messages.last.error, 'Model timeout');
    });

    test('stores attachment path on user messages', () async {
      final conversationId = await repository.createConversation();

      await repository.addMessage(
        conversationId: conversationId,
        role: AiChatMessageRole.user,
        text: '',
        attachmentPath: 'C:/temp/sample.png',
      );

      final messages = await repository.getMessages(conversationId);

      expect(messages.single.attachmentPath, 'C:/temp/sample.png');
      expect(messages.single.content, isEmpty);
    });

    test('detects pending assistant messages for a conversation', () async {
      final conversationId = await repository.createConversation();

      await repository.addMessage(
        conversationId: conversationId,
        role: AiChatMessageRole.user,
        text: 'hello',
      );
      expect(
        await repository.hasPendingAssistantMessage(conversationId),
        isFalse,
      );

      final assistantMessageId = await repository.addMessage(
        conversationId: conversationId,
        role: AiChatMessageRole.assistant,
        text: '',
        status: AiChatMessageStatus.pending,
      );
      expect(
        await repository.hasPendingAssistantMessage(conversationId),
        isTrue,
      );

      await repository.updateAssistantMessage(
        messageId: assistantMessageId,
        text: 'done',
      );
      expect(
        await repository.hasPendingAssistantMessage(conversationId),
        isFalse,
      );
    });

    test('startUserTurn inserts the user message and pending assistant together',
        () async {
      final conversationId = await repository.createConversation();

      final assistantMessageId = await repository.startUserTurn(
        conversationId: conversationId,
        userText: 'hello there',
      );

      final messages = await repository.getMessages(conversationId);

      expect(messages, hasLength(2));
      expect(messages.first.role, AiChatMessageRole.user.value);
      expect(messages.first.content, 'hello there');
      expect(messages.last.id, assistantMessageId);
      expect(messages.last.role, AiChatMessageRole.assistant.value);
      expect(messages.last.status, AiChatMessageStatus.pending.value);
      expect(messages.last.content, isEmpty);
    });

    test('startUserTurn rejects when a pending assistant already exists',
        () async {
      final conversationId = await repository.createConversation();

      await repository.startUserTurn(
        conversationId: conversationId,
        userText: 'first',
      );

      await expectLater(
        repository.startUserTurn(
          conversationId: conversationId,
          userText: 'second',
        ),
        throwsA(isA<AiChatTurnConflictException>()),
      );
    });

    test('progress writes update only pending assistant messages', () async {
      final conversationId = await repository.createConversation();
      final assistantMessageId = await repository.startUserTurn(
        conversationId: conversationId,
        userText: 'hello',
      );

      final accepted = await repository.updateAssistantMessageProgress(
        messageId: assistantMessageId,
        text: 'Hel',
      );

      final messages = await repository.getMessages(conversationId);
      expect(accepted, isTrue);
      expect(messages.last.content, 'Hel');
      expect(messages.last.status, AiChatMessageStatus.pending.value);
    });

    test('progress writes are ignored after assistant message is finalized',
        () async {
      final conversationId = await repository.createConversation();
      final assistantMessageId = await repository.startUserTurn(
        conversationId: conversationId,
        userText: 'hello',
      );
      await repository.updateAssistantMessage(
        messageId: assistantMessageId,
        text: 'Final answer',
      );

      final accepted = await repository.updateAssistantMessageProgress(
        messageId: assistantMessageId,
        text: 'Late chunk',
      );

      final messages = await repository.getMessages(conversationId);
      expect(accepted, isFalse);
      expect(messages.last.content, 'Final answer');
      expect(messages.last.status, AiChatMessageStatus.sent.value);
    });

    test('progress writes are ignored for user messages', () async {
      final conversationId = await repository.createConversation();
      await repository.addMessage(
        conversationId: conversationId,
        role: AiChatMessageRole.user,
        text: 'I am not an assistant row',
      );
      final messages = await repository.getMessages(conversationId);
      final userMessageId = messages.single.id;

      final accepted = await repository.updateAssistantMessageProgress(
        messageId: userMessageId,
        text: 'Wrong write',
      );

      final after = await repository.getMessages(conversationId);
      expect(accepted, isFalse);
      expect(after.single.content, 'I am not an assistant row');
    });

    test('resetAssistantMessageProgress clears only pending assistant messages',
        () async {
      final conversationId = await repository.createConversation();
      final assistantMessageId = await repository.startUserTurn(
        conversationId: conversationId,
        userText: 'hello',
      );
      await repository.updateAssistantMessageProgress(
        messageId: assistantMessageId,
        text: 'Bad partial',
      );

      final reset = await repository.resetAssistantMessageProgress(
        messageId: assistantMessageId,
      );

      final messages = await repository.getMessages(conversationId);
      expect(reset, isTrue);
      expect(messages.last.content, isEmpty);
      expect(messages.last.status, AiChatMessageStatus.pending.value);
    });

    test('disabling AI fails pending assistant messages without deleting history',
        () async {
      final conversationId = await repository.createConversation();
      await repository.addMessage(
        conversationId: conversationId,
        role: AiChatMessageRole.user,
        text: 'hello',
      );
      final pendingAssistantId = await repository.addMessage(
        conversationId: conversationId,
        role: AiChatMessageRole.assistant,
        text: '',
        status: AiChatMessageStatus.pending,
      );
      await repository.addMessage(
        conversationId: conversationId,
        role: AiChatMessageRole.assistant,
        text: 'done already',
      );

      final updated = await repository.failPendingAssistantMessagesForDisabledAi();
      final messages = await repository.getMessages(conversationId);

      expect(updated, 1);
      expect(messages, hasLength(3));
      expect(messages[0].role, AiChatMessageRole.user.value);
      expect(messages[1].id, pendingAssistantId);
      expect(messages[1].status, AiChatMessageStatus.failed.value);
      expect(
        messages[1].error,
        'Local AI was disabled before the reply completed.',
      );
      expect(messages[2].status, AiChatMessageStatus.sent.value);
    });
  });
}
