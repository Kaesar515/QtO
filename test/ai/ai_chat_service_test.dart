import 'dart:convert';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/ai/ai_orchestrator.dart';
import 'package:mind_flow/ai/application/ai_chat_action_service.dart';
import 'package:mind_flow/ai/application/ai_image_input_preprocessor.dart';
import 'package:mind_flow/ai/application/ai_chat_service.dart';
import 'package:mind_flow/ai/domain/ai_multimodal_request.dart';
import 'package:mind_flow/ai/domain/ai_runtime_capabilities.dart';
import 'package:mind_flow/ai/domain/entities/ai_backend_type.dart';
import 'package:mind_flow/ai/domain/entities/ai_chat_message_status.dart';
import 'package:mind_flow/ai/model_catalog.dart';
import 'package:mind_flow/database/ai_chat_repository.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/diagnostics/app_diagnostics.dart';

class _FakeChatInference implements ChatInference, MultimodalChatInference {
  _FakeChatInference({
    this.response = 'Test reply',
    this.responses,
    this.streamResponses,
    this.streamDelays = const <Duration>[],
    this.throwError = false,
  });

  final String response;
  final List<String>? responses;
  final List<List<String>>? streamResponses;
  final List<Duration> streamDelays;
  final bool throwError;
  String? lastPrompt;
  AiMultimodalRequest? lastMultimodalRequest;
  int callCount = 0;
  int multimodalCallCount = 0;
  int _responseIndex = 0;
  int _streamResponseIndex = 0;

  @override
  Future<String> processChat(
    String prompt, {
    String? modelFileName,
    AiBackendType? backendType,
    String? runtimeProfileOverride,
  }) async {
    callCount++;
    lastPrompt = prompt;
    if (throwError) {
      throw Exception('chat failed');
    }
    if (responses != null && _responseIndex < responses!.length) {
      return responses![_responseIndex++];
    }
    return response;
  }

  @override
  Stream<String> processChatStream(
    String prompt, {
    String? modelFileName,
    AiBackendType? backendType,
    String? runtimeProfileOverride,
  }) async* {
    callCount++;
    lastPrompt = prompt;
    if (throwError) {
      throw Exception('chat failed');
    }
    if (streamResponses != null &&
        _streamResponseIndex < streamResponses!.length) {
      final delayIndex = _streamResponseIndex;
      final delay = delayIndex < streamDelays.length
          ? streamDelays[delayIndex]
          : Duration.zero;
      if (delay > Duration.zero) {
        await Future<void>.delayed(delay);
      }
      yield* Stream<String>.fromIterable(
          streamResponses![_streamResponseIndex++]);
      return;
    }
    if (responses != null && _responseIndex < responses!.length) {
      yield responses![_responseIndex++];
      return;
    }
    yield response;
  }

  @override
  Stream<String> processMultimodalChatStream(
    AiMultimodalRequest request, {
    String? modelFileName,
    AiBackendType? backendType,
    String? runtimeProfileOverride,
  }) {
    multimodalCallCount++;
    lastMultimodalRequest = request;
    return processChatStream(
      request.textPayload,
      modelFileName: modelFileName,
      backendType: backendType,
      runtimeProfileOverride: runtimeProfileOverride,
    );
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
  int callCount = 0;

  @override
  Future<AiChatActionResult?> tryHandleActionRequest(String userMessage) async {
    callCount += 1;
    lastUserMessage = userMessage;
    return result;
  }
}

class _DiagnosticsEntry {
  final String scope;
  final String event;
  final Map<String, Object?>? data;

  const _DiagnosticsEntry({
    required this.scope,
    required this.event,
    this.data,
  });
}

class _RecordingDiagnosticsService implements AppDiagnosticsService {
  final List<_DiagnosticsEntry> entries = <_DiagnosticsEntry>[];

  @override
  Map<String, Object?>? get lastRecoveredDangerousOperation => null;

  @override
  Map<String, Object?>? get lastRecoveredAppSessionSnapshot => null;

  @override
  Future<void> initialize() async {}

  @override
  Future<String> getCurrentLogPath() async => 'memory://chat-diagnostics.md';

  @override
  Future<void> logEvent({
    required String scope,
    required String event,
    String? message,
    Map<String, Object?>? data,
  }) async {
    entries.add(_DiagnosticsEntry(scope: scope, event: event, data: data));
  }

  @override
  Future<void> logError({
    required String scope,
    required String event,
    required Object error,
    StackTrace? stackTrace,
    Map<String, Object?>? data,
  }) async {
    entries.add(_DiagnosticsEntry(scope: scope, event: event, data: data));
  }

  @override
  Future<String> exportCombinedLog() async =>
      'memory://chat-diagnostics-export.md';

  @override
  Future<void> clearTemporaryDiagnostics() async {}

  @override
  Future<void> beginDangerousOperation({
    required String operation,
    required String scope,
    Map<String, Object?>? data,
  }) async {}

  @override
  Future<void> endDangerousOperation() async {}

  @override
  Future<Map<String, Object?>?> recoverUnfinishedDangerousOperation() async {
    return null;
  }

  @override
  Future<void> recordAppSessionSnapshot({
    required String phase,
    Map<String, Object?>? data,
  }) async {}

  @override
  Future<Map<String, Object?>?> recoverPreviousAppSessionSnapshot() async {
    return null;
  }

  @override
  List<AppDiagnosticEventRecord> recentEvents({
    String? scope,
    String? event,
  }) {
    return const <AppDiagnosticEventRecord>[];
  }
}

class _RecordingAiChatRepository extends AiChatRepository {
  _RecordingAiChatRepository(super.db);

  final List<String> progressWrites = <String>[];
  int startUserTurnCalls = 0;

  @override
  Future<void> updateAssistantMessageProgress({
    required int messageId,
    required String text,
  }) async {
    progressWrites.add(text);
    await super.updateAssistantMessageProgress(
        messageId: messageId,
        text: text,
      );
  }

  @override
  Future<int> startUserTurn({
    required int conversationId,
    required String userText,
    String? attachmentPath,
  }) async {
    startUserTurnCalls += 1;
    return super.startUserTurn(
      conversationId: conversationId,
      userText: userText,
      attachmentPath: attachmentPath,
    );
  }
}

class _ConflictingTurnStartRepository extends AiChatRepository {
  _ConflictingTurnStartRepository(super.db);

  @override
  Future<int> startUserTurn({
    required int conversationId,
    required String userText,
    String? attachmentPath,
  }) {
    throw const AiChatTurnConflictException();
  }
}

class _FakeImageInputPreprocessor implements AiImageInputPreprocessor {
  _FakeImageInputPreprocessor(this.image);

  final AiImageInput? image;
  String? lastPath;
  int callCount = 0;

  @override
  Future<AiImageInput?> prepare(String path) async {
    callCount++;
    lastPath = path;
    return image;
  }

  @override
  Future<List<AiImageInput>> prepareMany(Iterable<String> paths) async {
    final prepared = <AiImageInput>[];
    for (final path in paths) {
      final image = await prepare(path);
      if (image != null) {
        prepared.add(image);
      }
    }
    return prepared;
  }
}

void main() {
  group('AiChatService', () {
    late AppDatabase db;
    late AiChatRepository repository;
    late _RecordingDiagnosticsService diagnostics;

    setUp(() {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      repository = AiChatRepository(db);
      diagnostics = _RecordingDiagnosticsService();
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
        diagnostics: diagnostics,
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
      final payload = jsonDecode(inference.lastPrompt!) as Map<String, dynamic>;
      final conversation = (payload['conversation'] as List<dynamic>)
          .cast<Map<String, dynamic>>();
      expect(payload['system_prompt'], 'You are a chat assistant.');
      expect(payload['operation_mode'], 'chat_reply');
      expect(payload['prompt_version'], aiChatPromptVersion);
      expect(conversation.single['role'], 'user');
      expect(conversation.single['content'], contains('Hello chat'));
      expect(
        diagnostics.entries
            .where((entry) =>
                entry.scope == 'ai.chat' && entry.event == 'message_done')
            .single
            .data?['chatOutcome'],
        'assistant_reply',
      );
    });

    test('marks assistant placeholder as failed when inference throws',
        () async {
      final inference = _FakeChatInference(throwError: true);
      final service = AiChatService(
        repository: repository,
        orchestrator: inference,
        actionHandler: _NoopChatActionHandler(),
        promptLoader: () async => 'You are a chat assistant.',
        diagnostics: diagnostics,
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

    test('includes attachment marker in the prompt and persists attachment',
        () async {
      final inference =
          _FakeChatInference(response: 'Please describe the photo.');
      final service = AiChatService(
        repository: repository,
        orchestrator: inference,
        actionHandler: _NoopChatActionHandler(),
        promptLoader: () async => 'You are a chat assistant.',
        diagnostics: diagnostics,
      );
      final conversationId = await service.createConversation();

      await service.sendMessage(
        conversationId: conversationId,
        text: '',
        attachmentPath: r'C:\photos\test_image.png',
      );

      final messages = await repository.getMessages(conversationId);

      expect(messages.first.attachmentPath, r'C:\photos\test_image.png');
      expect(
          inference.lastPrompt, contains('[Image attached: test_image.png]'));
    });

    test('includes OCR text for attached chat images in the prompt', () async {
      final inference = _FakeChatInference(response: 'Meeting noted.');
      var attachmentLoaderCalls = 0;
      final service = AiChatService(
        repository: repository,
        orchestrator: inference,
        actionHandler: _NoopChatActionHandler(),
        promptLoader: () async => 'You are a chat assistant.',
        attachmentTextLoader: (attachmentPath) async {
          attachmentLoaderCalls++;
          expect(attachmentPath, r'C:\photos\meeting.png');
          return 'Board says client sync tomorrow 14:00';
        },
        diagnostics: diagnostics,
      );
      final conversationId = await service.createConversation();

      await service.sendMessage(
        conversationId: conversationId,
        text: 'What is in this image?',
        attachmentPath: r'C:\photos\meeting.png',
      );

      final payload = jsonDecode(inference.lastPrompt!) as Map<String, dynamic>;
      final conversation = (payload['conversation'] as List<dynamic>)
          .cast<Map<String, dynamic>>();
      expect(
        conversation.single['content'],
        contains('[Image text OCR]\nBoard says client sync tomorrow 14:00'),
      );
      expect(attachmentLoaderCalls, 1);
    });

    test(
        'builds an image-only chat prompt with OCR text when no typed text exists',
        () async {
      final inference =
          _FakeChatInference(response: 'Looks like a meeting board.');
      final service = AiChatService(
        repository: repository,
        orchestrator: inference,
        actionHandler: _NoopChatActionHandler(),
        promptLoader: () async => 'You are a chat assistant.',
        attachmentTextLoader: (attachmentPath) async {
          expect(attachmentPath, r'C:\photos\whiteboard.png');
          return 'Ship review Friday 11:00 and email the final agenda';
        },
        diagnostics: diagnostics,
      );
      final conversationId = await service.createConversation();

      await service.sendMessage(
        conversationId: conversationId,
        text: '',
        attachmentPath: r'C:\photos\whiteboard.png',
      );

      final payload = jsonDecode(inference.lastPrompt!) as Map<String, dynamic>;
      final conversation = (payload['conversation'] as List<dynamic>)
          .cast<Map<String, dynamic>>();

      expect(
        conversation.single['content'],
        contains('[Image attached: whiteboard.png]'),
      );
      expect(
        conversation.single['content'],
        contains(
            '[Image text OCR]\nShip review Friday 11:00 and email the final agenda'),
      );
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
        diagnostics: diagnostics,
      );
      final conversationId = await service.createConversation();

      await service.sendMessage(
        conversationId: conversationId,
        text: 'What is 1 + 2?',
      );

      final messages = await repository.getMessages(conversationId);

      expect(messages.last.content, '3');
      expect(messages.last.thinking, isNull);
    });

    test('strips Gemma thought channel text from chat replies', () async {
      final inference = _FakeChatInference(
        response:
            '<|channel>thought\nThe user said hey. I should greet them.\n<channel|>Hello! How can I help?',
      );
      final service = AiChatService(
        repository: repository,
        orchestrator: inference,
        actionHandler: _NoopChatActionHandler(),
        promptLoader: () async => 'You are a chat assistant.',
        diagnostics: diagnostics,
      );
      final conversationId = await service.createConversation();

      await service.sendMessage(
        conversationId: conversationId,
        text: 'hey',
      );

      final messages = await repository.getMessages(conversationId);

      expect(messages.last.content, 'Hello! How can I help?');
    });

    test('keeps streamed Gemma reasoning hidden until final text appears',
        () async {
      final inference = _FakeChatInference(
        streamResponses: const <List<String>>[
          <String>[
            'The user asked for a story. I should write one.',
            '<channel|>Once there was a tiny lantern.',
          ],
        ],
      );
      final service = AiChatService(
        repository: repository,
        orchestrator: inference,
        actionHandler: _NoopChatActionHandler(),
        promptLoader: () async => 'You are a chat assistant.',
        diagnostics: diagnostics,
      );
      final conversationId = await service.createConversation();

      await service.sendMessage(
        conversationId: conversationId,
        text: 'tell me a story',
      );

      final messages = await repository.getMessages(conversationId);

      expect(messages.last.content, 'Once there was a tiny lantern.');
      expect(messages.last.content, isNot(contains('The user asked')));
      expect(messages.last.content, isNot(contains('<channel')));
    });

    test('throttles chat progress writes while streaming short chunks',
        () async {
      repository = _RecordingAiChatRepository(db);
      final inference = _FakeChatInference(
        streamResponses: const <List<String>>[
          <String>['Hello', ' there', ' again'],
        ],
      );
      final service = AiChatService(
        repository: repository,
        orchestrator: inference,
        actionHandler: _NoopChatActionHandler(),
        promptLoader: () async => 'You are a chat assistant.',
        diagnostics: diagnostics,
      );
      final conversationId = await service.createConversation();

      await service.sendMessage(
        conversationId: conversationId,
        text: 'say hi',
      );

      final progressWrites =
          (repository as _RecordingAiChatRepository).progressWrites;
      expect(progressWrites, <String>['Hello', 'Hello there again']);
    });

    test('retries when the model returns an incomplete think block', () async {
      final inference = _FakeChatInference(
        responses: const <String>[
          '<think>I should greet the user and be concise',
          'Hello! How can I help?',
        ],
      );
      final service = AiChatService(
        repository: repository,
        orchestrator: inference,
        actionHandler: _NoopChatActionHandler(),
        promptLoader: () async => 'You are a chat assistant.',
        diagnostics: diagnostics,
      );
      final conversationId = await service.createConversation();

      await service.sendMessage(
        conversationId: conversationId,
        text: 'hey',
      );

      final messages = await repository.getMessages(conversationId);

      expect(inference.callCount, 2);
      expect(messages.last.content, 'Hello! How can I help?');
    });

    test('retries when the model returns only leaked reasoning text', () async {
      final inference = _FakeChatInference(
        responses: const <String>[
          'The user said "hey". I should answer briefly.',
          'Hello! How can I help?',
        ],
      );
      final service = AiChatService(
        repository: repository,
        orchestrator: inference,
        actionHandler: _NoopChatActionHandler(),
        promptLoader: () async => 'You are a chat assistant.',
        diagnostics: diagnostics,
      );
      final conversationId = await service.createConversation();

      await service.sendMessage(
        conversationId: conversationId,
        text: 'hey',
      );

      final messages = await repository.getMessages(conversationId);

      expect(inference.callCount, 2);
      expect(messages.last.content, 'Hello! How can I help?');
    });

    test('uses direct chat actions without calling the model', () async {
      final inference = _FakeChatInference(response: 'This should not be used');
      final actionHandler = _FakeChatActionHandler(
        const AiChatActionResult(
          message: 'Task created: Buy milk.',
          status: AiChatActionStatus.executed,
          actionKind: 'task',
          appliedCount: 1,
        ),
      );
      final service = AiChatService(
        repository: repository,
        orchestrator: inference,
        actionHandler: actionHandler,
        promptLoader: () async => 'You are a chat assistant.',
        diagnostics: diagnostics,
      );
      final conversationId = await service.createConversation();

      await service.sendMessage(
        conversationId: conversationId,
        text: 'Create a task to buy milk tomorrow',
      );

      final messages = await repository.getMessages(conversationId);

      expect(
          actionHandler.lastUserMessage, 'Create a task to buy milk tomorrow');
      expect(messages.last.content, 'Task created: Buy milk.');
      expect(inference.lastPrompt, isNull);
      final doneEvent = diagnostics.entries
          .where((entry) =>
              entry.scope == 'ai.chat' && entry.event == 'message_done')
          .single;
      expect(doneEvent.data?['chatOutcome'], 'action_executed');
      expect(doneEvent.data?['actionStatus'], 'executed');
    });

    test('attachment messages skip the text-only action handler and log attachment context',
        () async {
      final inference = _FakeChatInference(response: 'OCR-aware reply');
      final actionHandler = _FakeChatActionHandler(
        const AiChatActionResult(
          message: 'Action path should be skipped',
          status: AiChatActionStatus.executed,
          actionKind: 'task',
          appliedCount: 1,
        ),
      );
      final service = AiChatService(
        repository: repository,
        orchestrator: inference,
        actionHandler: actionHandler,
        promptLoader: () async => 'You are a chat assistant.',
        diagnostics: diagnostics,
        attachmentTextLoader: (attachmentPath) async => 'milk eggs bread',
      );
      final conversationId = await service.createConversation();

      await service.sendMessage(
        conversationId: conversationId,
        text: 'Create a task from this image',
        attachmentPath: '/tmp/note-photo.jpg',
      );

      expect(actionHandler.callCount, 0);
      expect(inference.callCount, 1);
      expect(inference.lastPrompt, contains('[Image attached: note-photo.jpg]'));
      expect(inference.lastPrompt, contains('[Image text OCR]'));
      expect(inference.lastPrompt, contains('milk eggs bread'));

      final attachmentEvent = diagnostics.entries
          .where((entry) =>
              entry.scope == 'ai.chat' &&
              entry.event == 'attachment_context_built')
          .single;
      expect(attachmentEvent.data?['hasAttachment'], true);
      expect(attachmentEvent.data?['attachmentPathPresent'], true);
      expect(attachmentEvent.data?['ocrAvailable'], true);
      expect(attachmentEvent.data?['ocrChars'], 15);
      expect(attachmentEvent.data?['usedVision'], false);
      expect(attachmentEvent.data?['fallbackReason'], 'runtime_ocr_only');
      expect(attachmentEvent.data?['promptChars'], isA<int>());
    });

    test('logs vision usage when runtime capabilities say image chat is supported',
        () async {
      final inference = _FakeChatInference(response: 'Vision-aware reply');
      final imagePreprocessor = _FakeImageInputPreprocessor(
        AiImageInput(
          path: '/tmp/receipt.jpg',
          bytes: Uint8List.fromList(const <int>[1, 2, 3, 4]),
          mimeType: 'image/jpeg',
          width: 0,
          height: 0,
        ),
      );
      final service = AiChatService(
        repository: repository,
        orchestrator: inference,
        actionHandler: _NoopChatActionHandler(),
        promptLoader: () async => 'You are a chat assistant.',
        diagnostics: diagnostics,
        runtimeCapabilities: const AiRuntimeCapabilities(
          supportsTextChat: true,
          supportsTextNoteRefine: true,
          supportsImageChat: true,
          supportsImageNoteRefine: false,
        ),
        imageInputPreprocessor: imagePreprocessor,
        attachmentTextLoader: (attachmentPath) async => 'receipt total 4.50',
      );
      final conversationId = await service.createConversation();

      await service.sendMessage(
        conversationId: conversationId,
        text: 'What is in this image?',
        attachmentPath: '/tmp/receipt.jpg',
      );

      final attachmentEvent = diagnostics.entries
          .where((entry) =>
              entry.scope == 'ai.chat' &&
              entry.event == 'attachment_context_built')
          .single;
      expect(imagePreprocessor.callCount, 1);
      expect(inference.multimodalCallCount, 1);
      expect(inference.lastMultimodalRequest, isNotNull);
      expect(inference.lastMultimodalRequest!.images, hasLength(1));
      expect(attachmentEvent.data?['usedVision'], true);
      expect(attachmentEvent.data?['fallbackReason'], isNull);
      expect(attachmentEvent.data?['imageInputCount'], 1);
      expect(attachmentEvent.data?['imageBytes'], 4);
      final payload = jsonDecode(inference.lastMultimodalRequest!.textPayload)
          as Map<String, dynamic>;
      expect(payload['system_prompt'], 'You are a chat assistant.');
      expect(payload['prompt_version'], aiChatPromptVersion);
      expect(payload['operation_mode'], 'multimodal_chat');
      expect(payload['user_text'], 'What is in this image?');
      expect(payload['ocr_text'], 'receipt total 4.50');
      expect(payload['attachment_path'], '/tmp/receipt.jpg');
      expect(payload['attachment_mime_type'], 'image/jpeg');
    });

    test('marks assistant message as failed when multimodal runtime returns error json',
        () async {
      final inference = _FakeChatInference(
        response: '{"error":"LiteRT-LM stream generation failed to start with code 13."}',
      );
      final imagePreprocessor = _FakeImageInputPreprocessor(
        AiImageInput(
          path: '/tmp/photo.jpg',
          bytes: Uint8List.fromList(const <int>[1, 2, 3]),
          mimeType: 'image/jpeg',
          width: 0,
          height: 0,
        ),
      );
      final service = AiChatService(
        repository: repository,
        orchestrator: inference,
        actionHandler: _NoopChatActionHandler(),
        promptLoader: () async => 'You are a chat assistant.',
        diagnostics: diagnostics,
        runtimeCapabilities: const AiRuntimeCapabilities(
          supportsTextChat: true,
          supportsTextNoteRefine: true,
          supportsImageChat: true,
          supportsImageNoteRefine: false,
        ),
        imageInputPreprocessor: imagePreprocessor,
      );
      final conversationId = await service.createConversation();

      await service.sendMessage(
        conversationId: conversationId,
        text: 'What do you see?',
        attachmentPath: '/tmp/photo.jpg',
      );

      final messages = await repository.getMessages(conversationId);
      expect(messages.last.status, AiChatMessageStatus.failed.value);
      expect(
        messages.last.error,
        contains('LiteRT-LM stream generation failed to start with code 13.'),
      );
      final failedEvent = diagnostics.entries
          .where((entry) =>
              entry.scope == 'ai.chat' && entry.event == 'message_failed')
          .single;
      expect(
        failedEvent.data?['error'],
        contains('LiteRT-LM stream generation failed to start with code 13.'),
      );
    });

    test('streams assistant reply chunks into the pending message', () async {
      final inference = _FakeChatInference(
        streamResponses: const <List<String>>[
          <String>['Hel', 'lo', ' there'],
        ],
      );
      final service = AiChatService(
        repository: repository,
        orchestrator: inference,
        actionHandler: _NoopChatActionHandler(),
        promptLoader: () async => 'You are a chat assistant.',
        diagnostics: diagnostics,
      );
      final conversationId = await service.createConversation();

      await service.sendMessage(
        conversationId: conversationId,
        text: 'hey',
      );

      final messages = await repository.getMessages(conversationId);

      expect(messages.last.content, 'Hello there');
      expect(messages.last.status, AiChatMessageStatus.sent.value);
    });

    test('records rejected chat actions distinctly from plain replies',
        () async {
      final inference = _FakeChatInference(response: 'This should not be used');
      final actionHandler = _FakeChatActionHandler(
        const AiChatActionResult(
          message: 'Tell me the task details after asking to create a task.',
          status: AiChatActionStatus.rejected,
          actionKind: 'task',
        ),
      );
      final service = AiChatService(
        repository: repository,
        orchestrator: inference,
        actionHandler: actionHandler,
        promptLoader: () async => 'You are a chat assistant.',
        diagnostics: diagnostics,
      );
      final conversationId = await service.createConversation();

      await service.sendMessage(
        conversationId: conversationId,
        text: 'Create a task',
      );

      final doneEvent = diagnostics.entries
          .where((entry) =>
              entry.scope == 'ai.chat' && entry.event == 'message_done')
          .single;
      expect(doneEvent.data?['chatOutcome'], 'action_rejected');
      expect(doneEvent.data?['actionStatus'], 'rejected');
      expect(inference.lastPrompt, isNull);
    });

    test('records parse-failed chat actions distinctly from plain replies',
        () async {
      final inference = _FakeChatInference(response: 'This should not be used');
      final actionHandler = _FakeChatActionHandler(
        const AiChatActionResult(
          message: 'I could not create that yet.',
          status: AiChatActionStatus.parseFailure,
          actionKind: 'event',
        ),
      );
      final service = AiChatService(
        repository: repository,
        orchestrator: inference,
        actionHandler: actionHandler,
        promptLoader: () async => 'You are a chat assistant.',
        diagnostics: diagnostics,
      );
      final conversationId = await service.createConversation();

      await service.sendMessage(
        conversationId: conversationId,
        text: 'Add event tomorrow',
      );

      final doneEvent = diagnostics.entries
          .where((entry) =>
              entry.scope == 'ai.chat' && entry.event == 'message_done')
          .single;
      expect(doneEvent.data?['chatOutcome'], 'action_parse_failure');
      expect(doneEvent.data?['actionStatus'], 'parseFailure');
      expect(inference.lastPrompt, isNull);
    });

    test('answers the assistant identity without calling the model', () async {
      final inference = _FakeChatInference(response: 'This should not be used');
      final service = AiChatService(
        repository: repository,
        orchestrator: inference,
        actionHandler: _NoopChatActionHandler(),
        promptLoader: () async => 'You are a chat assistant.',
        diagnostics: diagnostics,
      );
      final conversationId = await service.createConversation();

      await service.sendMessage(
        conversationId: conversationId,
        text: 'What is your name?',
      );

      final messages = await repository.getMessages(conversationId);

      expect(messages.last.content, contains('QtO AI'));
      expect(messages.last.content, contains(aiActiveModelLabel));
      expect(inference.lastPrompt, isNull);
    });

    test('blocks a newer chat message while an older reply is still pending',
        () async {
      final inference = _FakeChatInference(
        streamResponses: const <List<String>>[
          <String>['Old reply'],
        ],
        streamDelays: const <Duration>[
          Duration(milliseconds: 40),
        ],
      );
      final service = AiChatService(
        repository: repository,
        orchestrator: inference,
        actionHandler: _NoopChatActionHandler(),
        promptLoader: () async => 'You are a chat assistant.',
        diagnostics: diagnostics,
      );
      final conversationId = await service.createConversation();

      final firstSend = service.sendMessage(
        conversationId: conversationId,
        text: 'first',
      );
      await Future<void>.delayed(const Duration(milliseconds: 5));
      await expectLater(
        service.sendMessage(
          conversationId: conversationId,
          text: 'second',
        ),
        throwsA(isA<AiChatBusyException>()),
      );
      await firstSend;

      final messages = await repository.getMessages(conversationId);

      expect(messages, hasLength(2));
      expect(messages[1].content, 'Old reply');
      expect(messages[1].status, AiChatMessageStatus.sent.value);
      expect(messages[1].error, isNull);
      expect(inference.callCount, 1);
    });

    test('uses the repository atomic turn-start path', () async {
      repository = _RecordingAiChatRepository(db);
      final inference = _FakeChatInference(response: 'Atomic reply');
      final service = AiChatService(
        repository: repository,
        orchestrator: inference,
        actionHandler: _NoopChatActionHandler(),
        promptLoader: () async => 'You are a chat assistant.',
        diagnostics: diagnostics,
      );
      final conversationId = await service.createConversation();

      await service.sendMessage(
        conversationId: conversationId,
        text: 'hello',
      );

      expect(
        (repository as _RecordingAiChatRepository).startUserTurnCalls,
        1,
      );
    });

    test('maps repository turn conflict to AiChatBusyException', () async {
      repository = _ConflictingTurnStartRepository(db);
      final inference = _FakeChatInference(response: 'Should not run');
      final service = AiChatService(
        repository: repository,
        orchestrator: inference,
        actionHandler: _NoopChatActionHandler(),
        promptLoader: () async => 'You are a chat assistant.',
        diagnostics: diagnostics,
      );
      final conversationId = await service.createConversation();

      await expectLater(
        service.sendMessage(
          conversationId: conversationId,
          text: 'hello',
        ),
        throwsA(isA<AiChatBusyException>()),
      );

      expect(inference.callCount, 0);
    });
  });
}
