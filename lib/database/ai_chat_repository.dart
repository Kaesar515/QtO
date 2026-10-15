import 'dart:io';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mind_flow/ai/domain/entities/ai_chat_message_role.dart';
import 'package:mind_flow/ai/domain/entities/ai_chat_message_status.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/notes_repository.dart';

final aiChatRepositoryProvider = Provider<AiChatRepository>((ref) {
  final db = ref.watch(databaseProvider);
  return AiChatRepository(db);
});

class AiChatTurnConflictException implements Exception {
  const AiChatTurnConflictException();
}

class AiChatRepository {
  AiChatRepository(this.db, {Future<Directory> Function()? attachmentsDirectoryResolver})
      : _attachmentsDirectoryResolver = attachmentsDirectoryResolver ?? _defaultChatDirectory;

  final Future<Directory> Function() _attachmentsDirectoryResolver;
  static Future<Directory> _defaultChatDirectory() async =>
      Directory(p.join((await getApplicationDocumentsDirectory()).path, 'chat-attachments'));


  final AppDatabase db;

  Stream<List<AiChatConversation>> watchConversations() {
    return (db.select(db.aiChatConversations)
          ..orderBy([(t) => OrderingTerm.desc(t.updatedAt)]))
        .watch();
  }

  Stream<List<AiChatMessage>> watchMessages(int conversationId) {
    return (db.select(db.aiChatMessages)
          ..where((t) => t.conversationId.equals(conversationId))
          ..orderBy([
            (t) => OrderingTerm.asc(t.createdAt),
            (t) => OrderingTerm.asc(t.id)
          ]))
        .watch();
  }

  Future<List<AiChatMessage>> getMessages(
    int conversationId, {
    int? limit,
  }) async {
    final query = db.select(db.aiChatMessages)
      ..where((t) => t.conversationId.equals(conversationId))
      ..orderBy([
        (t) => OrderingTerm.desc(t.createdAt),
        (t) => OrderingTerm.desc(t.id)
      ]);
    if (limit != null) {
      query.limit(limit);
    }
    final items = await query.get();
    return items.reversed.toList(growable: false);
  }

  Future<int> createConversation({String title = 'New chat'}) {
    final now = DateTime.now();
    return db.into(db.aiChatConversations).insert(
          AiChatConversationsCompanion.insert(
            title: Value(title),
            createdAt: Value(now),
            updatedAt: Value(now),
          ),
        );
  }

  Future<int> startUserTurn({
    required int conversationId,
    required String userText,
    String? attachmentPath,
  }) async {
    File? importedImage;
    Directory? importedDirectory;
    try {
      return await db.transaction<int>(() async {
      if (await hasPendingAssistantMessage(conversationId)) {
        throw const AiChatTurnConflictException();
      }

      if (attachmentPath != null && attachmentPath.trim().isNotEmpty) {
        final root = await _attachmentsDirectoryResolver();
        await root.create(recursive: true);
        final directory = await root.createTemp('image-');
        importedDirectory = directory;
        importedImage = await File(attachmentPath).copy(
          p.join(directory.path, p.basename(attachmentPath)),
        );
      }
      await addMessage(
        conversationId: conversationId,
        role: AiChatMessageRole.user,
        text: userText,
        attachmentPath: importedImage?.path,
      );

      return addMessage(
        conversationId: conversationId,
        role: AiChatMessageRole.assistant,
        text: '',
        status: AiChatMessageStatus.pending,
      );
      });
    } catch (_) {
      if (importedDirectory != null && await importedDirectory!.exists()) {
        await importedDirectory!.delete(recursive: true);
      }
      rethrow;
    }
  }

  Future<int> addMessage({
    required int conversationId,
    required AiChatMessageRole role,
    required String text,
    String? attachmentPath,
    String? thinking,
    AiChatMessageStatus status = AiChatMessageStatus.sent,
    String? error,
  }) async {
    final now = DateTime.now();
    final messageId = await db.into(db.aiChatMessages).insert(
          AiChatMessagesCompanion.insert(
            conversationId: conversationId,
            role: role.value,
            content: text,
            attachmentPath: Value(attachmentPath),
            thinking: Value(thinking),
            status: Value(status.value),
            error: Value(error),
            createdAt: Value(now),
          ),
        );

    await _touchConversation(conversationId, now: now);

    if (role == AiChatMessageRole.user) {
      await _ensureDerivedTitle(conversationId, text);
    }

    return messageId;
  }

  Future<void> updateAssistantMessage({
    required int messageId,
    required String text,
    String? thinking,
  }) async {
    final conversationId = await _conversationIdForMessage(messageId);
    final updated = await (db.update(db.aiChatMessages)
          ..where(
            (t) =>
                t.id.equals(messageId) &
                t.role.equals(AiChatMessageRole.assistant.value) &
                t.status.equals(AiChatMessageStatus.pending.value),
          ))
        .write(
      AiChatMessagesCompanion(
        content: Value(text),
        thinking: Value(thinking),
        status: Value(AiChatMessageStatus.sent.value),
        error: const Value(null),
      ),
    );
    if (updated == 0) {
      return;
    }
    if (conversationId != null) {
      await _touchConversation(conversationId);
    }
  }

  Future<bool> updateAssistantMessageProgress({
    required int messageId,
    required String text,
  }) {
    return (db.update(db.aiChatMessages)
          ..where(
            (t) =>
                t.id.equals(messageId) &
                t.role.equals(AiChatMessageRole.assistant.value) &
                t.status.equals(AiChatMessageStatus.pending.value),
          ))
        .write(
      AiChatMessagesCompanion(
        content: Value(text),
        status: Value(AiChatMessageStatus.pending.value),
        error: const Value(null),
      ),
    ).then((updated) => updated > 0);
  }

  Future<bool> resetAssistantMessageProgress({
    required int messageId,
  }) {
    return updateAssistantMessageProgress(
      messageId: messageId,
      text: '',
    );
  }

  Future<void> markAssistantMessageFailed({
    required int messageId,
    required String error,
  }) async {
    final conversationId = await _conversationIdForMessage(messageId);
    final updated = await (db.update(db.aiChatMessages)
          ..where(
            (t) =>
                t.id.equals(messageId) &
                t.role.equals(AiChatMessageRole.assistant.value) &
                t.status.equals(AiChatMessageStatus.pending.value),
          ))
        .write(
      AiChatMessagesCompanion(
        status: Value(AiChatMessageStatus.failed.value),
        error: Value(error),
      ),
    );
    if (updated == 0) {
      return;
    }
    if (conversationId != null) {
      await _touchConversation(conversationId);
    }
  }

  Future<bool> hasPendingAssistantMessage(int conversationId) async {
    final row = await (db.selectOnly(db.aiChatMessages)
          ..addColumns([db.aiChatMessages.id])
          ..where(
            db.aiChatMessages.conversationId.equals(conversationId) &
                db.aiChatMessages.role
                    .equals(AiChatMessageRole.assistant.value) &
                db.aiChatMessages.status
                    .equals(AiChatMessageStatus.pending.value),
          )
          ..limit(1))
        .getSingleOrNull();
    return row != null;
  }

  Future<int> recoverInterruptedReplies() {
    return failPendingAssistantMessagesForDisabledAi(
      error: 'The reply was interrupted when the app closed.',
    );
  }

  Future<int> failPendingAssistantMessagesForDisabledAi({
    String error = 'Local AI was disabled before the reply completed.',
  }) {
    return (db.update(db.aiChatMessages)
          ..where(
            (t) =>
                t.role.equals(AiChatMessageRole.assistant.value) &
                t.status.equals(AiChatMessageStatus.pending.value),
          ))
        .write(
      AiChatMessagesCompanion(
        status: Value(AiChatMessageStatus.failed.value),
        error: Value(error),
      ),
    );
  }

  Future<void> _ensureDerivedTitle(
      int conversationId, String firstUserMessage) async {
    final conversation = await (db.select(db.aiChatConversations)
          ..where((t) => t.id.equals(conversationId)))
        .getSingleOrNull();
    if (conversation == null) return;

    final trimmedTitle = conversation.title.trim();
    if (trimmedTitle.isNotEmpty && trimmedTitle != 'New chat') {
      return;
    }

    final lines = firstUserMessage
        .split(RegExp(r'\r?\n'))
        .map((item) => item.trim())
        .where((item) => item.isNotEmpty);
    final firstLine = lines.isEmpty ? firstUserMessage.trim() : lines.first;
    final title = firstLine.length <= 42
        ? firstLine
        : '${firstLine.substring(0, 39).trimRight()}...';

    if (title.isEmpty) return;

    await (db.update(db.aiChatConversations)
          ..where((t) => t.id.equals(conversationId)))
        .write(
      AiChatConversationsCompanion(
        title: Value(title),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<int?> _conversationIdForMessage(int messageId) async {
    final row = await (db.selectOnly(db.aiChatMessages)
          ..addColumns([db.aiChatMessages.conversationId])
          ..where(db.aiChatMessages.id.equals(messageId)))
        .getSingleOrNull();
    return row?.read(db.aiChatMessages.conversationId);
  }

  Future<void> _touchConversation(int conversationId, {DateTime? now}) {
    return (db.update(db.aiChatConversations)
          ..where((t) => t.id.equals(conversationId)))
        .write(
      AiChatConversationsCompanion(
        updatedAt: Value(now ?? DateTime.now()),
      ),
    );
  }
}
