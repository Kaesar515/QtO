import 'dart:async';
import 'dart:io';
import 'dart:convert';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/ai/ai_model_download_manager.dart';
import 'package:mind_flow/ai/ai_orchestrator.dart';
import 'package:mind_flow/ai/ai_process_result.dart';
import 'package:mind_flow/ai/application/ai_chat_action_service.dart';
import 'package:mind_flow/ai/application/ai_image_input_preprocessor.dart';
import 'package:mind_flow/ai/application/ai_chat_service.dart';
import 'package:mind_flow/ai/application/ai_runtime_manager.dart';
import 'package:mind_flow/ai/domain/ai_disabled_exception.dart';
import 'package:mind_flow/ai/domain/ai_multimodal_request.dart';
import 'package:mind_flow/ai/domain/ai_runtime_capabilities.dart';
import 'package:mind_flow/ai/domain/entities/ai_backend_type.dart';
import 'package:mind_flow/ai/domain/entities/ai_calibration_state.dart';
import 'package:mind_flow/ai/domain/entities/ai_command_intent.dart';
import 'package:mind_flow/ai/domain/entities/ai_chat_message_status.dart';
import 'package:mind_flow/ai/domain/entities/ai_litert_executor_preference.dart';
import 'package:mind_flow/ai/domain/entities/ai_performance_mode.dart';
import 'package:mind_flow/ai/model_catalog.dart';
import 'package:mind_flow/ai/model_install_state.dart';
import 'package:mind_flow/database/ai_runtime_repository.dart';
import 'package:mind_flow/database/ai_chat_repository.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/notes_repository.dart';
import 'package:mind_flow/diagnostics/app_diagnostics.dart';
import 'package:mind_flow/platform/note_photo_text_extractor.dart';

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

class _FakeRuntimeEngine extends _FakeChatInference implements AiRuntimeEngine {
  _FakeRuntimeEngine({
    super.responses,
  });

  @override
  Future<AiProcessResult> processNote(
    String text, {
    AiCommandIntent fallbackCommandIntent = AiCommandIntent.none,
    String? modelFileName,
    AiBackendType? backendType,
    String? runtimeProfileOverride,
    Duration? requestTimeout,
    Duration? cancelDrainTimeout,
  }) {
    throw UnimplementedError();
  }

  @override
  Future<AiProcessResult> processMultimodalNote(
    AiMultimodalRequest request, {
    AiCommandIntent fallbackCommandIntent = AiCommandIntent.none,
    String? modelFileName,
    AiBackendType? backendType,
    String? runtimeProfileOverride,
    Duration? requestTimeout,
    Duration? cancelDrainTimeout,
  }) {
    throw UnimplementedError();
  }

  @override
  Future<String> ensureModelIsLocal(String modelFileName) async =>
      modelFileName;

  @override
  Future<bool> removeLocalModelCopy(String modelFileName) async => true;

  @override
  Future<bool> warmModel({
    String modelFileName = aiActiveModelName,
    AiBackendType backendType = AiBackendType.llamaCpu,
    String? runtimeProfileOverride,
  }) async =>
      true;

  @override
  Future<Map<String, dynamic>> probeBackend({
    String modelFileName = aiActiveModelName,
    required AiBackendType backendType,
    String? runtimeProfileOverride,
  }) async =>
      <String, dynamic>{};

  @override
  Future<Map<String, dynamic>> benchmarkBackend({
    String modelFileName = aiActiveModelName,
    required AiBackendType backendType,
    String operationMode = 'chat',
    required String prompt,
    required int maxGenTokens,
    String? runtimeProfileOverride,
  }) async =>
      <String, dynamic>{};

  @override
  Future<bool> setRuntimeProfile(String runtimeProfile) async => true;

  @override
  Future<void> unloadCurrentModel() async {}
}

class _ControlledStreamChatInference implements ChatInference {
  final StreamController<String> controller = StreamController<String>();
  String? lastPrompt;
  int callCount = 0;

  @override
  Future<String> processChat(
    String prompt, {
    String? modelFileName,
    AiBackendType? backendType,
    String? runtimeProfileOverride,
  }) async {
    throw UnimplementedError('This test uses processChatStream.');
  }

  @override
  Stream<String> processChatStream(
    String prompt, {
    String? modelFileName,
    AiBackendType? backendType,
    String? runtimeProfileOverride,
  }) {
    callCount += 1;
    lastPrompt = prompt;
    return controller.stream;
  }

  Future<void> close() => controller.close();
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

class _ToggleAiOffActionHandler implements ChatActionHandler {
  _ToggleAiOffActionHandler({
    required this.onChecked,
  });

  final void Function() onChecked;

  @override
  Future<AiChatActionResult?> tryHandleActionRequest(String userMessage) async {
    onChecked();
    return null;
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
  _RecordingAiChatRepository(super.db, {super.attachmentsDirectoryResolver});

  final List<String> progressWrites = <String>[];
  int startUserTurnCalls = 0;

  @override
  Future<bool> updateAssistantMessageProgress({
    required int messageId,
    required String text,
  }) async {
    progressWrites.add(text);
    return super.updateAssistantMessageProgress(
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

class _FakeNotePhotoTextExtractor extends NotePhotoTextExtractor {
  const _FakeNotePhotoTextExtractor();

  @override
  Future<List<ExtractedNotePhotoText>> extractTextFromImages(
    Iterable<String> filePaths,
  ) async {
    return const <ExtractedNotePhotoText>[];
  }
}

class _NoopManagedModelDownloader implements AiManagedModelDownloader {
  @override
  Future<String> downloadModel({
    required AiManagedModel model,
    required String targetPath,
    AiManagedModelDownloadProgressCallback? onProgress,
  }) {
    throw UnimplementedError();
  }
}

void main() {
  group('AiChatService', () {
    late AppDatabase db;
    late AiChatRepository repository;
    late _RecordingDiagnosticsService diagnostics;
    late Directory mediaRoot;
    String imagePath(String name) => '${mediaRoot.path}${Platform.pathSeparator}$name';

    setUp(() async {
      mediaRoot = await Directory.systemTemp.createTemp('qto-chat-service-');
      for (final name in ['test_image.png','meeting.png','whiteboard.png','note-photo.jpg','ceiling.png','screen.png','mug.png','first.png','second.png','receipt.jpg','photo.jpg']) {
        await File(imagePath(name)).writeAsString('synthetic image fixture');
      }
      db = AppDatabase.forTesting(NativeDatabase.memory());
      repository = AiChatRepository(db, attachmentsDirectoryResolver: () async => Directory('${mediaRoot.path}/durable'));
      diagnostics = _RecordingDiagnosticsService();
    });

    tearDown(() async {
      await db.close();
      await mediaRoot.delete(recursive: true);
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

    test('createConversation throws when Local AI is disabled', () async {
      final inference = _FakeChatInference(response: 'unused');
      final service = AiChatService(
        repository: repository,
        orchestrator: inference,
        actionHandler: _NoopChatActionHandler(),
        promptLoader: () async => 'You are a chat assistant.',
        diagnostics: diagnostics,
        aiEnabledResolver: () => false,
      );

      expect(
        () => service.createConversation(),
        throwsA(isA<AiDisabledException>()),
      );
    });

    test('disabling during send fails the pending assistant row safely',
        () async {
      final inference = _FakeChatInference(response: 'unused');
      var aiEnabled = true;
      final service = AiChatService(
        repository: repository,
        orchestrator: inference,
        actionHandler: _ToggleAiOffActionHandler(
          onChecked: () {
            aiEnabled = false;
          },
        ),
        promptLoader: () async => 'You are a chat assistant.',
        diagnostics: diagnostics,
        aiEnabledResolver: () => aiEnabled,
      );
      final conversationId = await service.createConversation();

      await service.sendMessage(
        conversationId: conversationId,
        text: 'hello',
      );

      final messages = await repository.getMessages(conversationId);
      expect(messages, hasLength(2));
      expect(messages.last.status, AiChatMessageStatus.failed.value);
      expect(
        messages.last.error,
        'Local AI was disabled before the reply completed.',
      );
    });

    test(
        'returns a limitation reply for attachment-only chats without OCR when vision is unavailable',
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
        attachmentPath: imagePath('test_image.png'),
      );

      final messages = await repository.getMessages(conversationId);

      expect(messages.first.attachmentPath, endsWith('test_image.png'));
      expect(messages.first.attachmentPath, isNot(imagePath('test_image.png')));
      expect(await File(messages.first.attachmentPath!).exists(), true);
      expect(inference.callCount, 0);
      expect(inference.lastPrompt, isNull);
      expect(messages.last.content, contains("can't inspect images yet"));
    });

    test(
        'uses an OCR-only prompt for attached chat images when the user asks to read text',
        () async {
      final inference = _FakeChatInference(response: 'Meeting noted.');
      var attachmentLoaderCalls = 0;
      final service = AiChatService(
        repository: repository,
        orchestrator: inference,
        actionHandler: _NoopChatActionHandler(),
        promptLoader: () async => 'You are a chat assistant.',
        attachmentTextLoader: (attachmentPath) async {
          attachmentLoaderCalls++;
          expect(attachmentPath, endsWith('meeting.png'));
          return 'Board says client sync tomorrow 14:00';
        },
        diagnostics: diagnostics,
      );
      final conversationId = await service.createConversation();

      await service.sendMessage(
        conversationId: conversationId,
        text: 'What is written in this image?',
        attachmentPath: imagePath('meeting.png'),
      );

      final payload = jsonDecode(inference.lastPrompt!) as Map<String, dynamic>;
      final conversation = (payload['conversation'] as List<dynamic>)
          .cast<Map<String, dynamic>>();
      expect(
        conversation.single['content'],
        contains('Use only the OCR text below.'),
      );
      expect(
        conversation.single['content'],
        contains('Board says client sync tomorrow 14:00'),
      );
      expect(
          conversation.single['content'], isNot(contains('[Image attached:')));
      expect(attachmentLoaderCalls, 1);
    });

    test(
        'blocks empty OCR-only image chats when no text-reading request exists',
        () async {
      final inference =
          _FakeChatInference(response: 'Looks like a meeting board.');
      final service = AiChatService(
        repository: repository,
        orchestrator: inference,
        actionHandler: _NoopChatActionHandler(),
        promptLoader: () async => 'You are a chat assistant.',
        attachmentTextLoader: (attachmentPath) async {
          expect(attachmentPath, endsWith('whiteboard.png'));
          return 'Ship review Friday 11:00 and email the final agenda';
        },
        diagnostics: diagnostics,
      );
      final conversationId = await service.createConversation();

      await service.sendMessage(
        conversationId: conversationId,
        text: '',
        attachmentPath: imagePath('whiteboard.png'),
      );

      final messages = await repository.getMessages(conversationId);

      expect(inference.callCount, 0);
      expect(messages.last.content, contains("can't inspect the image itself"));
      expect(messages.last.content, contains('what is written'));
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
      repository = _RecordingAiChatRepository(db, attachmentsDirectoryResolver: () async => Directory('${mediaRoot.path}/durable'));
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

    test(
        'attachment messages skip the text-only action handler and log attachment context',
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
        attachmentPath: imagePath('note-photo.jpg'),
      );

      final messages = await repository.getMessages(conversationId);
      expect(actionHandler.callCount, 0);
      expect(inference.callCount, 0);
      expect(inference.lastPrompt, isNull);
      expect(messages.last.content, contains("can't inspect the image itself"));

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

    test(
        'does not call the model for OCR-only image chats that ask for visual understanding',
        () async {
      final inference = _FakeChatInference(response: 'This should not run');
      final service = AiChatService(
        repository: repository,
        orchestrator: inference,
        actionHandler: _NoopChatActionHandler(),
        promptLoader: () async => 'You are a chat assistant.',
        diagnostics: diagnostics,
        attachmentTextLoader: (attachmentPath) async => null,
      );
      final conversationId = await service.createConversation();

      await service.sendMessage(
        conversationId: conversationId,
        text: 'what can you see',
        attachmentPath: imagePath('ceiling.png'),
      );

      final messages = await repository.getMessages(conversationId);
      final doneEvent = diagnostics.entries
          .where((entry) =>
              entry.scope == 'ai.chat' && entry.event == 'message_done')
          .single;

      expect(inference.callCount, 0);
      expect(messages.last.content, contains("can't inspect images yet"));
      expect(messages.last.content, contains('text OCR'));
      expect(doneEvent.data?['chatOutcome'], 'ocr_only_image_limitation');
    });

    test(
        'uses an OCR-only prompt for text-reading image questions when vision is unavailable',
        () async {
      final inference =
          _FakeChatInference(response: 'The screen says Welcome.');
      final service = AiChatService(
        repository: repository,
        orchestrator: inference,
        actionHandler: _NoopChatActionHandler(),
        promptLoader: () async => 'You are a chat assistant.',
        diagnostics: diagnostics,
        attachmentTextLoader: (attachmentPath) async => 'Welcome\nOpen File...',
      );
      final conversationId = await service.createConversation();

      await service.sendMessage(
        conversationId: conversationId,
        text: 'what is written',
        attachmentPath: imagePath('screen.png'),
      );

      expect(inference.callCount, 1);
      expect(inference.lastPrompt, isNot(contains('[Image attached:')));
      expect(inference.lastPrompt, contains('Use only the OCR text below.'));
      expect(inference.lastPrompt, contains('Do not describe objects, scenes'));
      expect(inference.lastPrompt, contains('Welcome\\nOpen File...'));
    });

    test(
        'does not use OCR text to answer visual image questions when vision is unavailable',
        () async {
      final inference = _FakeChatInference(response: 'This should not run');
      final service = AiChatService(
        repository: repository,
        orchestrator: inference,
        actionHandler: _NoopChatActionHandler(),
        promptLoader: () async => 'You are a chat assistant.',
        diagnostics: diagnostics,
        attachmentTextLoader: (attachmentPath) async => 'QtO dashboard',
      );
      final conversationId = await service.createConversation();

      await service.sendMessage(
        conversationId: conversationId,
        text: 'what is that',
        attachmentPath: imagePath('mug.png'),
      );

      final messages = await repository.getMessages(conversationId);
      expect(inference.callCount, 0);
      expect(messages.last.content, contains("can't inspect the image itself"));
      expect(messages.last.content, contains('OCR can read'));
    });

    test(
        'auto-runs a vision readiness check and reuses the same image chat when it passes',
        () async {
      final inference = _FakeChatInference(response: 'I see a dark mug.');
      final imagePreprocessor = _FakeImageInputPreprocessor(
        AiImageInput(
          path: '/tmp/mug.jpg',
          bytes: Uint8List.fromList(const <int>[9, 8, 7]),
          mimeType: 'image/jpeg',
          width: 0,
          height: 0,
        ),
      );
      var readinessCalls = 0;
      final service = AiChatService(
        repository: repository,
        orchestrator: inference,
        actionHandler: _NoopChatActionHandler(),
        promptLoader: () async => 'You are a chat assistant.',
        diagnostics: diagnostics,
        runtimeCapabilities: const AiRuntimeCapabilities(
          supportsTextChat: true,
          supportsTextNoteRefine: true,
          supportsImageChat: false,
          supportsImageNoteRefine: false,
        ),
        imageVisionReadinessChecker: () async {
          readinessCalls += 1;
          return const AiChatVisionReadinessResult(
            runtimeCapabilities: AiRuntimeCapabilities(
              supportsTextChat: true,
              supportsTextNoteRefine: true,
              supportsImageChat: true,
              supportsImageNoteRefine: false,
            ),
            probeAttempted: true,
          );
        },
        imageInputPreprocessor: imagePreprocessor,
        attachmentTextLoader: (attachmentPath) async => null,
      );
      final conversationId = await service.createConversation();

      await service.sendMessage(
        conversationId: conversationId,
        text: 'what can you see',
        attachmentPath: imagePath('mug.png'),
      );

      final messages = await repository.getMessages(conversationId);
      final readinessStarted = diagnostics.entries
          .where((entry) =>
              entry.scope == 'ai.chat' &&
              entry.event == 'vision_readiness_check_started')
          .single;
      final readinessResult = diagnostics.entries
          .where((entry) =>
              entry.scope == 'ai.chat' &&
              entry.event == 'vision_readiness_check_result')
          .single;
      final attachmentEvent = diagnostics.entries
          .where((entry) =>
              entry.scope == 'ai.chat' &&
              entry.event == 'attachment_context_built')
          .single;

      expect(readinessCalls, 1);
      expect(imagePreprocessor.callCount, 1);
      expect(inference.multimodalCallCount, 1);
      expect(messages.last.content, 'I see a dark mug.');
      expect(readinessStarted.data?['capabilityBefore'], false);
      expect(readinessResult.data?['capabilityAfter'], true);
      expect(readinessResult.data?['probeAttempted'], true);
      expect(attachmentEvent.data?['usedVision'], true);
      expect(attachmentEvent.data?['fallbackReason'], isNull);
      expect(attachmentEvent.data?['imageInputCount'], 1);
    });

    test(
        'does not rerun the automatic vision readiness check immediately after a failed attempt',
        () async {
      final inference = _FakeChatInference(response: 'This should not run');
      var readinessCalls = 0;
      final service = AiChatService(
        repository: repository,
        orchestrator: inference,
        actionHandler: _NoopChatActionHandler(),
        promptLoader: () async => 'You are a chat assistant.',
        diagnostics: diagnostics,
        runtimeCapabilities: const AiRuntimeCapabilities(
          supportsTextChat: true,
          supportsTextNoteRefine: true,
          supportsImageChat: false,
          supportsImageNoteRefine: false,
        ),
        imageVisionReadinessChecker: () async {
          readinessCalls += 1;
          return const AiChatVisionReadinessResult(
            runtimeCapabilities: AiRuntimeCapabilities(
              supportsTextChat: true,
              supportsTextNoteRefine: true,
              supportsImageChat: false,
              supportsImageNoteRefine: false,
            ),
            probeAttempted: true,
            failureClass: 'probe_failed',
          );
        },
        attachmentTextLoader: (attachmentPath) async => null,
      );
      final conversationId = await service.createConversation();

      await service.sendMessage(
        conversationId: conversationId,
        text: 'what is that',
        attachmentPath: imagePath('first.png'),
      );
      await service.sendMessage(
        conversationId: conversationId,
        text: 'what is that',
        attachmentPath: imagePath('second.png'),
      );

      final readinessResults = diagnostics.entries
          .where((entry) =>
              entry.scope == 'ai.chat' &&
              entry.event == 'vision_readiness_check_result')
          .toList(growable: false);

      expect(readinessCalls, 1);
      expect(inference.callCount, 0);
      expect(inference.multimodalCallCount, 0);
      expect(readinessResults, hasLength(2));
      expect(readinessResults.first.data?['probeAttempted'], true);
      expect(readinessResults[1].data?['probeAttempted'], false);
      expect(
        readinessResults[1].data?['skippedReason'],
        'recent_auto_check_failure',
      );
    });

    test(
        'provider-backed auto vision readiness check does not invalidate itself',
        () async {
      final runtimeRepository = AiRuntimeRepository(db);
      await runtimeRepository.ensureBundledModelsSeeded();
      await runtimeRepository.setModelInstalled(
        modelId: 'gemma-4-e2b-it-litert-lm',
        installState: AiModelInstallState.ready,
        installedPath: '/tmp/gemma-4-E2B-it.litertlm',
        installedAt: DateTime(2026, 6, 3, 23, 30),
      );
      await runtimeRepository.setActiveModel('gemma-4-e2b-it-litert-lm');

      final inference = _FakeRuntimeEngine(
        responses: const <String>['brain', 'I see a dark mug.'],
      );
      final manager = AiRuntimeManager(
        repository: runtimeRepository,
        orchestrator: inference,
        managedModelDownloader: _NoopManagedModelDownloader(),
        visionProbeRequestBuilderOverride: () async => AiMultimodalRequest(
          textPayload: '{"input_text":"What icon category is shown?"}',
          images: <AiImageInput>[
            AiImageInput(
              path: '/tmp/probe.png',
              bytes: Uint8List.fromList(const <int>[1, 2, 3]),
              mimeType: 'image/png',
              width: 0,
              height: 0,
            ),
          ],
        ),
        nativeRuntimeInfoOverride: const <String, Object?>{
          'supportsLiteRtLmRuntime': true,
          'supportsMultimodalSymbols': true,
          'visionProbePassed': false,
        },
        isAndroidRuntimeOverride: true,
      );
      await runtimeRepository.upsertSelection(
        deviceKey: manager.deviceKey,
        modelId: 'gemma-4-e2b-it-litert-lm',
        selectedBackend: AiBackendType.androidLiteRtLm,
        rankedBackends: const <AiBackendType>[AiBackendType.androidLiteRtLm],
        selectionReason: 'Test selection.',
        calibrationState: AiCalibrationState.ready,
        calibrationVersion: aiRuntimeCalibrationVersion,
        performanceMode: AiPerformanceMode.balanced,
        selectedRuntimeExecutor: AiLiteRtExecutorPreference.gpu,
      );

      final imagePreprocessor = _FakeImageInputPreprocessor(
        AiImageInput(
          path: '/tmp/chat.png',
          bytes: Uint8List.fromList(const <int>[9, 8, 7]),
          mimeType: 'image/png',
          width: 0,
          height: 0,
        ),
      );

      final container = ProviderContainer(
        overrides: [
          databaseProvider.overrideWithValue(db),
          aiRuntimeManagerProvider.overrideWithValue(manager),
          chatInferenceProvider.overrideWithValue(inference),
          aiChatActionHandlerProvider.overrideWithValue(
            _NoopChatActionHandler(),
          ),
          aiImageInputPreprocessorProvider.overrideWithValue(imagePreprocessor),
          notePhotoTextExtractorProvider.overrideWithValue(
            const _FakeNotePhotoTextExtractor(),
          ),
        ],
      );
      addTearDown(container.dispose);

      final service = container.read(aiChatServiceProvider);
      final readinessResult = await service.imageVisionReadinessChecker!();

      expect(readinessResult.probeAttempted, isTrue);
      expect(container.read(aiChatServiceProvider), isA<AiChatService>());
    });

    test(
        'logs vision usage when runtime capabilities say image chat is supported',
        () async {
      final inference = _FakeChatInference(response: 'Vision-aware reply');
      final imagePreprocessor = _FakeImageInputPreprocessor(
        AiImageInput(
          path: imagePath('receipt.jpg'),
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
        attachmentPath: imagePath('receipt.jpg'),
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
      expect(payload['attachment_path'], endsWith('receipt.jpg'));
      expect(payload['attachment_mime_type'], 'image/jpeg');
    });

    test(
        'marks assistant message as failed when multimodal runtime returns error json',
        () async {
      final inference = _FakeChatInference(
        response:
            '{"error":"LiteRT-LM stream generation failed to start with code 13."}',
      );
      final imagePreprocessor = _FakeImageInputPreprocessor(
        AiImageInput(
          path: imagePath('photo.jpg'),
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
        attachmentPath: imagePath('photo.jpg'),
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
      final doneEvent = diagnostics.entries
          .where((entry) =>
              entry.scope == 'ai.chat' && entry.event == 'message_done')
          .single;
      expect(doneEvent.data?['streamChunkCount'], 3);
      expect(doneEvent.data?['streamProgressWriteCount'], greaterThanOrEqualTo(1));
      expect(doneEvent.data?.containsKey('rawChunkText'), isFalse);
    });

    test('strips leading assistant role label while streaming', () async {
      final inference = _FakeChatInference(
        streamResponses: const <List<String>>[
          <String>['Assistant: Hel', 'lo'],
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
        text: 'say hello',
      );

      final messages = await repository.getMessages(conversationId);
      expect(messages.last.content, 'Hello');
      expect(messages.last.content.startsWith('Assistant:'), isFalse);
    });

    test('persists visible streamed text before sendMessage completes',
        () async {
      final inference = _ControlledStreamChatInference();
      final service = AiChatService(
        repository: repository,
        orchestrator: inference,
        actionHandler: _NoopChatActionHandler(),
        promptLoader: () async => 'You are a chat assistant.',
        diagnostics: diagnostics,
      );
      final conversationId = await service.createConversation();

      final sendFuture = service.sendMessage(
        conversationId: conversationId,
        text: 'write live',
      );
      await Future<void>.delayed(Duration.zero);

      inference.controller.add('Hel');
      await Future<void>.delayed(const Duration(milliseconds: 20));

      var messages = await repository.getMessages(conversationId);
      expect(messages.last.status, AiChatMessageStatus.pending.value);
      expect(messages.last.content, 'Hel');

      inference.controller.add('lo there');
      await inference.close();
      await sendFuture;

      messages = await repository.getMessages(conversationId);
      expect(messages.last.status, AiChatMessageStatus.sent.value);
      expect(messages.last.content, 'Hello there');
    });

    test('late stream chunks cannot overwrite a finalized assistant row',
        () async {
      final inference = _ControlledStreamChatInference();
      final service = AiChatService(
        repository: repository,
        orchestrator: inference,
        actionHandler: _NoopChatActionHandler(),
        promptLoader: () async => 'You are a chat assistant.',
        diagnostics: diagnostics,
      );
      final conversationId = await service.createConversation();

      final sendFuture = service.sendMessage(
        conversationId: conversationId,
        text: 'write live',
      );
      await Future<void>.delayed(Duration.zero);

      final messages = await repository.getMessages(conversationId);
      final assistantMessageId = messages.last.id;
      await repository.updateAssistantMessage(
        messageId: assistantMessageId,
        text: 'External final text',
      );

      inference.controller.add('Late partial');
      await inference.close();
      await sendFuture;

      final after = await repository.getMessages(conversationId);
      expect(after.last.content, 'External final text');
      expect(after.last.status, AiChatMessageStatus.sent.value);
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
      repository = _RecordingAiChatRepository(db, attachmentsDirectoryResolver: () async => Directory('${mediaRoot.path}/durable'));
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
