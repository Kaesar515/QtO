import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mind_flow/ai/ai_note_status.dart';
import 'package:mind_flow/ai/application/ai_cooling_status.dart';
import 'package:mind_flow/ai/application/ai_chat_service.dart';
import 'package:mind_flow/ai/application/ai_note_processor.dart';
import 'package:mind_flow/ai/application/ai_runtime_control.dart';
import 'package:mind_flow/ai/application/ai_runtime_manager.dart';
import 'package:mind_flow/ai/application/ai_work_scheduler.dart';
import 'package:mind_flow/ai/domain/entities/ai_chat_message_role.dart';
import 'package:mind_flow/ai/domain/entities/ai_chat_message_status.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/notes_repository.dart';
import 'package:mind_flow/database/routines_repository.dart';
import 'package:mind_flow/database/tasks_repository.dart';
import 'package:mind_flow/diagnostics/app_diagnostics.dart';
import 'package:mind_flow/l10n/app_l10n.dart';
import 'package:mind_flow/theme/app_theme.dart';
import 'package:mind_flow/platform/voice_recognition_bridge.dart';
import 'package:mind_flow/ui/components/app_dialog_shell.dart';
import 'package:mind_flow/ui/components/app_top_notification.dart';
import 'package:mind_flow/ui/state/ai_runtime_localizations.dart';
import 'package:mind_flow/ui/state/voice_privacy_preferences.dart';
import 'package:mind_flow/ui/widgets/ai_content_report_dialog.dart';
import 'package:image_picker/image_picker.dart';
import 'package:speech_to_text/speech_to_text.dart';

final _chatNoteTargetsProvider = StreamProvider.autoDispose<List<Note>>((ref) {
  return ref.watch(notesRepositoryProvider).watchActiveNotes();
});

class AiChatSheet extends ConsumerStatefulWidget {
  const AiChatSheet({
    super.key,
    required this.initialConversationId,
    this.readOnly = false,
    this.readOnlyMessage,
  });

  final int initialConversationId;
  final bool readOnly;
  final String? readOnlyMessage;

  @override
  ConsumerState<AiChatSheet> createState() => _AiChatSheetState();
}

class _AiChatSheetState extends ConsumerState<AiChatSheet> {
  static const double _autoScrollBottomTolerance = 96;

  final TextEditingController _composerController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final FocusNode _focusNode = FocusNode();
  final SpeechToText _speechToText = SpeechToText();
  final ImagePicker _imagePicker = ImagePicker();

  late int _conversationId;
  String? _selectedAttachmentPath;
  bool _speechReady = false;
  bool _isListening = false;
  bool _sendInFlight = false;
  bool _speechAttempted = false;
  int _lastMessageCount = 0;
  String _lastScrollSignature = '';
  bool _autoFollowLatestMessage = true;
  bool _scrollFrameScheduled = false;
  int _sendSequence = 0;
  AiBackgroundPauseHandle? _backgroundPauseHandle;

  @override
  void initState() {
    super.initState();
    _conversationId = widget.initialConversationId;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(lastActiveChatConversationIdProvider.notifier).state =
          _conversationId;
      if (!widget.readOnly) {
        _backgroundPauseHandle ??= ref
            .read(aiRuntimeManagerProvider)
            .pauseBackgroundRefinement(
                'Note refinement paused while chat is open.');
        unawaited(
          ref.read(aiNoteProcessorProvider).yieldActiveBackgroundWorkForChat(
                reason: 'chat_open',
              ),
        );
        _focusNode.requestFocus();
      }
    });
  }

  @override
  void dispose() {
    _backgroundPauseHandle?.release();
    _backgroundPauseHandle = null;
    unawaited(_speechToText.stop());
    _composerController.dispose();
    _scrollController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = appL10n(context);
    final messagesAsync = ref.watch(chatMessagesProvider(_conversationId));
    final conversationsAsync = ref.watch(chatConversationsProvider);
    final queueStatus = ref.watch(aiNoteQueueStatusProvider).valueOrNull;
    final workStatus = ref.watch(aiRuntimeWorkStatusProvider).valueOrNull;
    final coolingStatus = ref.watch(aiCoolingStatusProvider);
    final runtimeControlStatus =
        ref.watch(aiRuntimeControlStatusProvider).valueOrNull ??
            const AiRuntimeControlStatus(
              residency: AiRuntimeResidency.loaded,
              backgroundQueuePaused: false,
            );
    final activeConversation = conversationsAsync.asData?.value
        .where((item) => item.id == _conversationId)
        .fold<AiChatConversation?>(null, (previous, item) => previous ?? item);
    final keyboardInset = MediaQuery.viewInsetsOf(context).bottom;

    return AnimatedPadding(
      duration: const Duration(milliseconds: 70),
      curve: Curves.easeOut,
      padding: EdgeInsets.only(bottom: keyboardInset),
      child: SafeArea(
        top: true,
        bottom: false,
        child: Column(
          children: [
            const SizedBox(height: 8),
            _ChatHeader(
              title: activeConversation?.title ?? l10n.aiChatDefaultTitle,
              onHistoryTap: _openHistory,
              onNewChatTap: _startNewChat,
              showNewChatAction: !widget.readOnly,
            ),
            const SizedBox(height: 16),
            if (widget.readOnly && widget.readOnlyMessage != null) ...[
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  widget.readOnlyMessage!,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context)
                            .colorScheme
                            .onSurface
                            .withValues(alpha: 0.72),
                      ),
                ),
              ),
            ],
            _ChatAiWorkStatus(
              queueStatus: queueStatus,
              workStatus: workStatus,
              coolingStatus: coolingStatus,
              runtimeControlStatus: runtimeControlStatus,
            ),
            const SizedBox(height: 12),
            Expanded(
              child: messagesAsync.when(
                data: (messages) {
                  _scheduleScroll(messages);
                  if (messages.isEmpty) {
                    return widget.readOnly
                        ? const Center(child: SizedBox.shrink())
                        : _EmptyChatState(
                            onPromptTap: (text) => unawaited(_seedPrompt(text)),
                          );
                  }
                  return NotificationListener<ScrollNotification>(
                    onNotification: _handleChatScrollNotification,
                    child: ListView.separated(
                      controller: _scrollController,
                      padding: const EdgeInsets.only(bottom: 12),
                      itemCount: messages.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 12),
                      itemBuilder: (context, index) {
                        final message = messages[index];
                        final previousMessage =
                            index > 0 ? messages[index - 1] : null;
                        final pendingImageAnalysis =
                            AiChatMessageRole.fromValue(message.role) ==
                                    AiChatMessageRole.assistant &&
                                AiChatMessageStatus.fromValue(message.status) ==
                                    AiChatMessageStatus.pending &&
                                message.content.trim().isEmpty &&
                                previousMessage != null &&
                                AiChatMessageRole.fromValue(
                                      previousMessage.role,
                                    ) ==
                                    AiChatMessageRole.user &&
                                (previousMessage.attachmentPath
                                        ?.trim()
                                        .isNotEmpty ??
                                    false);
                        return _MessageBubble(
                          message: message,
                          pendingImageAnalysis: pendingImageAnalysis,
                        );
                      },
                    ),
                  );
                },
                loading: () => const Center(
                  child: CircularProgressIndicator(color: AppTheme.primary),
                ),
                error: (error, _) => Center(
                  child: Text(l10n.genericErrorMessage(error.toString())),
                ),
              ),
            ),
            const SizedBox(height: 12),
            if (!widget.readOnly)
              _ChatComposer(
                controller: _composerController,
                focusNode: _focusNode,
                isListening: _isListening,
                isSending: _sendInFlight,
                selectedAttachmentPath: _selectedAttachmentPath,
                onGalleryTap: _pickPhotoFromGallery,
                onCameraTap: _takePhoto,
                onRemoveAttachment: _clearAttachment,
                onPreviewAttachment: _previewSelectedAttachment,
                onSend: _sendCurrentText,
                onMicTap: _toggleMic,
              ),
          ],
        ),
      ),
    );
  }

  void _scheduleScroll(List<AiChatMessage> messages) {
    if (messages.isEmpty) {
      _lastMessageCount = 0;
      _lastScrollSignature = '';
      return;
    }

    final lastMessage = messages.last;
    final signature = [
      messages.length,
      lastMessage.id,
      lastMessage.status,
      lastMessage.content.length,
    ].join(':');
    if (signature == _lastScrollSignature) return;

    final messageCountChanged = messages.length != _lastMessageCount;
    _lastScrollSignature = signature;
    _lastMessageCount = messages.length;

    if (messageCountChanged) {
      _autoFollowLatestMessage = true;
    }
    if (!_autoFollowLatestMessage) return;

    _scheduleScrollToBottom(animated: messageCountChanged);
  }

  void _scheduleScrollToBottom({required bool animated}) {
    if (_scrollFrameScheduled) return;
    _scrollFrameScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollFrameScheduled = false;
      _scrollToBottom(animated: animated);
    });
  }

  bool _handleChatScrollNotification(ScrollNotification notification) {
    if (notification.depth != 0 || !_scrollController.hasClients) {
      return false;
    }
    if (notification is! ScrollUpdateNotification &&
        notification is! UserScrollNotification) {
      return false;
    }

    final distanceFromBottom =
        notification.metrics.maxScrollExtent - notification.metrics.pixels;
    _autoFollowLatestMessage = distanceFromBottom <= _autoScrollBottomTolerance;
    return false;
  }

  void _scrollToBottom({required bool animated}) {
    if (!mounted || !_scrollController.hasClients) return;
    final target = _scrollController.position.maxScrollExtent;
    if (animated) {
      _scrollController.animateTo(
        target,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
      return;
    }
    _scrollController.jumpTo(target);
  }

  Future<void> _seedPrompt(String text) async {
    if (widget.readOnly) {
      return;
    }
    _composerController.text = text;
    _composerController.selection = TextSelection.collapsed(
      offset: _composerController.text.length,
    );
    await _sendCurrentText();
  }

  Future<void> _sendCurrentText() async {
    if (widget.readOnly) {
      return;
    }
    _logComposerEvent('send_tap');
    if (_sendInFlight) {
      _logComposerEvent('send_ignored_in_flight');
      return;
    }
    final draftText = _composerController.text;
    final text = draftText.trim();
    final attachmentPath = _selectedAttachmentPath?.trim();
    if (text.isEmpty && (attachmentPath == null || attachmentPath.isEmpty)) {
      return;
    }
    final sendId = ++_sendSequence;

    setState(() {
      _sendInFlight = true;
      _selectedAttachmentPath = null;
    });
    _composerController.clear();
    _logComposerEvent(
      'send_accepted',
      data: <String, Object?>{
        'textChars': text.length,
        'hasAttachment': attachmentPath != null && attachmentPath.isNotEmpty,
      },
    );
    _logComposerEvent('composer_cleared');

    try {
      await ref.read(aiNoteProcessorProvider).yieldActiveBackgroundWorkForChat(
            reason: 'chat_send',
          );
      await ref.read(aiChatServiceProvider).sendMessage(
            conversationId: _conversationId,
            text: text,
            attachmentPath: attachmentPath,
          );
    } on AiChatBusyException {
      if (!mounted || sendId != _sendSequence) {
        return;
      }
      _composerController.value = TextEditingValue(
        text: draftText,
        selection: TextSelection.collapsed(offset: draftText.length),
      );
      setState(() {
        _selectedAttachmentPath = attachmentPath;
      });
      _logComposerEvent(
        'busy_restore',
        data: <String, Object?>{
          'textChars': draftText.length,
          'hasAttachment': attachmentPath != null && attachmentPath.isNotEmpty,
        },
      );
      AppTopNotification.show(
        context,
        message: appL10n(context).aiChatBusyMessage,
        tone: AppTopNotificationTone.warning,
      );
      _focusNode.requestFocus();
    } finally {
      if (mounted && sendId == _sendSequence) {
        setState(() {
          _sendInFlight = false;
        });
        _logComposerEvent('send_done');
      }
    }
  }

  Future<void> _pickPhotoFromGallery() {
    return _pickPhoto(ImageSource.gallery);
  }

  Future<void> _takePhoto() {
    return _pickPhoto(ImageSource.camera);
  }

  Future<void> _pickPhoto(ImageSource source) async {
    try {
      final restoreFocus = _focusNode.hasFocus;
      final pickedFile = await _imagePicker.pickImage(
        source: source,
        imageQuality: 88,
      );
      if (pickedFile == null || !mounted) return;
      setState(() {
        _selectedAttachmentPath = pickedFile.path;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (restoreFocus) {
          _focusNode.requestFocus();
        }
        _scrollToBottom(animated: false);
      });
    } catch (_) {
      if (!mounted) return;
      AppTopNotification.show(
        context,
        message: source == ImageSource.camera
            ? appL10n(context).aiChatCameraUnavailable
            : appL10n(context).aiChatPhotoSelectionUnavailable,
        tone: AppTopNotificationTone.error,
      );
    }
  }

  void _clearAttachment({bool refocusComposer = true}) {
    if (!mounted) return;
    setState(() {
      _selectedAttachmentPath = null;
    });
    if (!refocusComposer) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _focusNode.requestFocus();
    });
  }

  void _logComposerEvent(
    String event, {
    Map<String, Object?>? data,
  }) {
    final keyboardInset =
        mounted ? MediaQuery.viewInsetsOf(context).bottom : 0.0;
    unawaited(
      ref.read(appDiagnosticsServiceProvider).logEvent(
        scope: 'ai.chat_composer',
        event: event,
        data: <String, Object?>{
          'conversationId': _conversationId,
          'textChars': _composerController.text.trim().length,
          'hasAttachment': _selectedAttachmentPath?.trim().isNotEmpty == true,
          'sendInFlight': _sendInFlight,
          'keyboardInset': keyboardInset,
          ...?data,
        },
      ),
    );
  }

  Future<void> _previewSelectedAttachment() async {
    final imagePath = _selectedAttachmentPath?.trim();
    if (imagePath == null || imagePath.isEmpty || !mounted) {
      return;
    }
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AppDialogShell(
        title: appL10n(dialogContext).aiChatAttachedPhotoTitle,
        icon: Icons.image_outlined,
        maxWidth: 640,
        maxHeight: 720,
        bodyPadding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
        child: Center(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: Image.file(
              File(imagePath),
              fit: BoxFit.contain,
              errorBuilder: (context, error, stackTrace) {
                return Container(
                  padding: const EdgeInsets.all(24),
                  alignment: Alignment.center,
                  child: const Icon(Icons.broken_image_outlined, size: 36),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _toggleMic() async {
    if (_isListening) {
      await _speechToText.stop();
      if (mounted) {
        setState(() {
          _isListening = false;
        });
      }
      return;
    }

    if (!_speechAttempted) {
      _speechAttempted = true;
      _speechReady = await _speechToText.initialize(
        onStatus: (status) {
          if (!mounted) return;
          if (status == 'done' || status == 'notListening') {
            setState(() {
              _isListening = false;
            });
          }
        },
        onError: (error) {
          if (!mounted) return;
          setState(() {
            _isListening = false;
          });
          AppTopNotification.show(
            context,
            message: error.errorMsg.isEmpty
                ? appL10n(context).aiChatVoiceUnavailable
                : error.errorMsg,
            tone: AppTopNotificationTone.error,
          );
        },
      );
    }

    if (!mounted) return;

    if (!_speechReady) {
      AppTopNotification.show(
        context,
        message: appL10n(context).aiChatVoicePermissionUnavailable,
        tone: AppTopNotificationTone.error,
      );
      return;
    }

    final useOnDevice = await ref
        .read(voiceRecognitionBridgeProvider)
        .isOnDeviceRecognitionAvailable();
    if (!mounted) return;
    if (!useOnDevice && !ref.read(voiceNetworkFallbackConsentProvider)) {
      final consented = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(
            localizedText(
              dialogContext,
              en: 'Voice processing on this device',
              de: 'Sprachverarbeitung auf diesem Gerät',
              ar: 'معالجة الصوت على هذا الجهاز',
              ru: 'Обработка голоса на этом устройстве',
            ),
          ),
          content: Text(
            localizedText(
              dialogContext,
              en: 'On-device speech recognition is unavailable. Your configured system speech provider may send audio to the Internet for processing. Allow this for voice input?',
              de: 'Die Spracherkennung auf dem Gerät ist nicht verfügbar. Der konfigurierte System-Sprachanbieter kann Audio zur Verarbeitung über das Internet senden. Für die Spracheingabe zulassen?',
              ar: 'التعرّف على الكلام داخل الجهاز غير متاح. قد يرسل مزوّد الكلام في النظام الصوت إلى الإنترنت لمعالجته. هل تسمح بذلك للإدخال الصوتي؟',
              ru: 'Распознавание речи на устройстве недоступно. Системный поставщик речи может отправлять аудио в Интернет для обработки. Разрешить это для голосового ввода?',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(
                localizedText(
                  dialogContext,
                  en: 'Not now',
                  de: 'Nicht jetzt',
                  ar: 'ليس الآن',
                  ru: 'Не сейчас',
                ),
              ),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(
                localizedText(
                  dialogContext,
                  en: 'Allow voice provider',
                  de: 'Sprachanbieter zulassen',
                  ar: 'السماح بمزوّد الصوت',
                  ru: 'Разрешить поставщика речи',
                ),
              ),
            ),
          ],
        ),
      );
      if (consented != true || !mounted) {
        setState(() {
          _isListening = false;
        });
        return;
      }
      await ref
          .read(voiceNetworkFallbackConsentProvider.notifier)
          .setValue(true);
      if (!mounted) return;
    }

    setState(() {
      _isListening = true;
    });
    try {
      await _speechToText.listen(
        listenOptions: SpeechListenOptions(
          listenMode: ListenMode.confirmation,
          partialResults: true,
          onDevice: useOnDevice,
        ),
        onResult: (result) {
          if (!mounted) return;
          final words = result.recognizedWords.trim();
          _composerController.text = words;
          _composerController.selection = TextSelection.collapsed(
            offset: words.length,
          );
        },
      );
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isListening = false;
      });
      AppTopNotification.show(
        context,
        message: appL10n(context).aiChatVoiceUnavailable,
        tone: AppTopNotificationTone.error,
      );
    }
  }

  Future<void> _openHistory() async {
    final selectedConversationId = await showDialog<int>(
      context: context,
      builder: (dialogContext) => AppDialogShell(
        title: appL10n(dialogContext).aiChatHistoryTitle,
        icon: Icons.history_rounded,
        maxWidth: 560,
        maxHeight: 620,
        bodyPadding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
        child: const _ConversationHistorySheet(),
      ),
    );

    if (selectedConversationId == null || !mounted) return;

    if (selectedConversationId == 0) {
      await _startNewChat();
      return;
    }

    setState(() {
      _conversationId = selectedConversationId;
      _lastMessageCount = 0;
      _lastScrollSignature = '';
      _autoFollowLatestMessage = true;
    });
    ref.read(lastActiveChatConversationIdProvider.notifier).state =
        selectedConversationId;
  }

  Future<void> _startNewChat() async {
    if (widget.readOnly) {
      return;
    }
    final conversationId =
        await ref.read(aiChatServiceProvider).createConversation();
    if (!mounted) return;
    setState(() {
      _conversationId = conversationId;
      _lastMessageCount = 0;
      _lastScrollSignature = '';
      _autoFollowLatestMessage = true;
    });
    ref.read(lastActiveChatConversationIdProvider.notifier).state =
        conversationId;
  }
}

class _ChatHeader extends StatelessWidget {
  const _ChatHeader({
    required this.title,
    required this.onHistoryTap,
    required this.onNewChatTap,
    this.showNewChatAction = true,
  });

  final String title;
  final VoidCallback onHistoryTap;
  final VoidCallback onNewChatTap;
  final bool showNewChatAction;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 44,
          height: 4,
          decoration: BoxDecoration(
            color:
                Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(999),
          ),
        ),
        const Spacer(),
        Expanded(
          flex: 6,
          child: Text(
            title,
            maxLines: 1,
            textAlign: TextAlign.center,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
        ),
        const Spacer(),
        if (showNewChatAction)
          IconButton(
            onPressed: onNewChatTap,
            icon: const Icon(Icons.add_comment_outlined),
            tooltip: appL10n(context).aiChatNewChatTooltip,
          ),
        IconButton(
          onPressed: onHistoryTap,
          icon: const Icon(Icons.history_rounded),
          tooltip: appL10n(context).aiChatHistoryTooltip,
        ),
      ],
    );
  }
}

class _EmptyChatState extends StatelessWidget {
  const _EmptyChatState({
    required this.onPromptTap,
  });

  final ValueChanged<String> onPromptTap;

  @override
  Widget build(BuildContext context) {
    final l10n = appL10n(context);
    final prompts = <String>[
      l10n.aiChatPromptTestLocal,
      l10n.aiChatPromptThreeIdeas,
      l10n.aiChatPromptRewrite,
    ];

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.chat_bubble_outline_rounded,
              size: 58,
              color: Theme.of(context)
                  .colorScheme
                  .onSurface
                  .withValues(alpha: 0.22),
            ),
            const SizedBox(height: 14),
            Text(
              l10n.aiChatEmptyTitle,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 8),
            Text(
              l10n.aiChatEmptySubtitle,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Theme.of(context)
                    .colorScheme
                    .onSurface
                    .withValues(alpha: 0.56),
              ),
            ),
            const SizedBox(height: 18),
            for (final prompt in prompts) ...[
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: () => onPromptTap(prompt),
                  child: Text(prompt),
                ),
              ),
              if (prompt != prompts.last) const SizedBox(height: 10),
            ],
          ],
        ),
      ),
    );
  }
}

class _MessageBubble extends ConsumerStatefulWidget {
  const _MessageBubble({
    required this.message,
    required this.pendingImageAnalysis,
  });

  final AiChatMessage message;
  final bool pendingImageAnalysis;

  @override
  ConsumerState<_MessageBubble> createState() => _MessageBubbleState();
}

class _MessageBubbleState extends ConsumerState<_MessageBubble> {
  String _visibleContent = '';

  @override
  void initState() {
    super.initState();
    _syncFromMessage(initial: true);
  }

  @override
  void didUpdateWidget(covariant _MessageBubble oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.message.content != widget.message.content ||
        oldWidget.message.status != widget.message.status ||
        oldWidget.message.id != widget.message.id) {
      _syncFromMessage();
    }
  }

  @override
  void dispose() {
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final message = widget.message;
    final role = AiChatMessageRole.fromValue(message.role);
    final status = AiChatMessageStatus.fromValue(message.status);
    final theme = Theme.of(context);
    final isUser = role == AiChatMessageRole.user;
    final bubbleColor =
        isUser ? AppTheme.primary : AppTheme.softSurfaceColor(context);
    final textColor = isUser ? Colors.black : theme.colorScheme.onSurface;
    final hasSavableContent = _hasSavableMessageContent(message);
    final displayText = _displayContentFor(message);

    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 320),
        child: Column(
          crossAxisAlignment:
              isUser ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: bubbleColor,
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(20),
                  topRight: const Radius.circular(20),
                  bottomLeft: Radius.circular(isUser ? 20 : 6),
                  bottomRight: Radius.circular(isUser ? 6 : 20),
                ),
                border: isUser
                    ? null
                    : Border.all(
                        color: Theme.of(context)
                            .colorScheme
                            .outline
                            .withValues(alpha: 0.5)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (message.attachmentPath?.trim().isNotEmpty == true) ...[
                    _AttachmentPreview(
                      imagePath: message.attachmentPath!.trim(),
                      isCompact: true,
                    ),
                    if (displayText.trim().isNotEmpty)
                      const SizedBox(height: 10),
                  ],
                  if (status == AiChatMessageStatus.pending)
                    if (displayText.trim().isNotEmpty)
                      Text(
                        displayText,
                        style: TextStyle(
                          color: textColor,
                          height: 1.45,
                        ),
                      )
                    else
                      _FirstTokenStatusLabel(
                        analyzingImage: widget.pendingImageAnalysis,
                      )
                  else if (status == AiChatMessageStatus.failed) ...[
                    Text(
                      appL10n(context).aiChatReplyFailed,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: Colors.redAccent.shade100,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      message.error?.trim().isNotEmpty == true
                          ? message.error!.trim()
                          : appL10n(context).aiChatReplyFailedMessage,
                      style: TextStyle(color: textColor),
                    ),
                  ] else if (displayText.trim().isNotEmpty)
                    Text(
                      displayText,
                      style: TextStyle(
                        color: textColor,
                        height: 1.45,
                      ),
                    )
                  else
                    Text(
                      appL10n(context).aiChatPhotoAttached,
                      style: TextStyle(
                        color: textColor.withValues(alpha: 0.8),
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                ],
              ),
            ),
            if (status == AiChatMessageStatus.sent && hasSavableContent) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _MessageActionChip(
                    keyName: 'copy',
                    icon: Icons.content_copy_rounded,
                    label: appL10n(context).aiChatCopy,
                    onPressed: _copyMessageContent,
                  ),
                  _MessageActionChip(
                    keyName: 'save-note',
                    icon: Icons.note_add_outlined,
                    label: appL10n(context).aiChatSaveNote,
                    onPressed: _saveAsNewNote,
                  ),
                  _MessageActionChip(
                    keyName: 'add-task',
                    icon: Icons.playlist_add_check_rounded,
                    label: appL10n(context).aiChatAddTask,
                    onPressed: _saveAsTask,
                  ),
                  _MessageActionChip(
                    keyName: 'add-routine',
                    icon: Icons.repeat_rounded,
                    label: appL10n(context).aiChatAddRoutine,
                    onPressed: _saveAsRoutine,
                  ),
                  _MessageActionChip(
                    keyName: 'add-to-note',
                    icon: Icons.drive_file_move_outline,
                    label: appL10n(context).aiChatAddToNote,
                    onPressed: _appendToExistingNote,
                  ),
                  if (_isAssistantMessage(message) &&
                      message.content.trim().isNotEmpty)
                    _MessageActionChip(
                      keyName: 'report',
                      icon: Icons.flag_outlined,
                      label: localizedText(
                        context,
                        en: 'Report',
                        ar: 'إبلاغ',
                        de: 'Melden',
                        ru: 'Пожаловаться',
                      ),
                      onPressed: _reportAiOutput,
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _syncFromMessage({bool initial = false}) {
    _visibleContent = widget.message.content;
    if (!initial && mounted) {
      setState(() {});
    }
  }

  bool _isAssistantMessage(AiChatMessage message) {
    return AiChatMessageRole.fromValue(message.role) ==
        AiChatMessageRole.assistant;
  }

  String _displayContentFor(AiChatMessage message) {
    final status = AiChatMessageStatus.fromValue(message.status);
    if (_isAssistantMessage(message) && _visibleContent.trim().isNotEmpty) {
      if (status == AiChatMessageStatus.pending) {
        return '${_visibleContent.trimRight()} |';
      }
      return _visibleContent;
    }
    return message.content;
  }

  Future<void> _copyMessageContent() async {
    final exportText = _buildClipboardExportText(context, widget.message);
    if (exportText.isEmpty) return;

    await Clipboard.setData(ClipboardData(text: exportText));
    if (!mounted) return;
    AppTopNotification.show(
      context,
      message: appL10n(context).aiChatCopiedToClipboard,
      tone: AppTopNotificationTone.success,
    );
  }

  Future<void> _reportAiOutput() async {
    final output = widget.message.content.trim();
    if (!_isAssistantMessage(widget.message) || output.isEmpty) return;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AiContentReportDialog(
        aiOutput: output,
        // Chat rows do not currently persist per-message model provenance.
        // Report that limitation explicitly instead of attributing the output
        // to the default model, which may not have produced this message.
        modelName: 'not_recorded_per_message',
      ),
    );
  }

  Future<void> _saveAsNewNote() async {
    final noteText = _buildNoteBodyText(widget.message);
    final attachmentPath = _normalizedMessageAttachmentPath(widget.message);
    if (noteText.isEmpty && attachmentPath == null) return;

    await ref.read(notesRepositoryProvider).addNote(
          appL10n(context).aiChatNewNoteTitle,
          noteText,
          refinedText: noteText.isEmpty ? null : noteText,
          aiStatus: AiNoteStatus.succeeded,
          aiDecisionReason: noteText.isEmpty
              ? appL10n(context).aiChatImageOnlyDecisionReason
              : appL10n(context).aiChatSavedFromChatDecisionReason,
          storeAsFinalContent: noteText.isNotEmpty,
          attachmentSourcePaths: attachmentPath == null
              ? const <String>[]
              : <String>[attachmentPath],
        );
    if (!mounted) return;
    AppTopNotification.show(
      context,
      message: appL10n(context).aiChatSavedAsNewNote,
      tone: AppTopNotificationTone.success,
    );
  }

  Future<void> _appendToExistingNote() async {
    final noteText = _buildNoteBodyText(widget.message);
    final attachmentPath = _normalizedMessageAttachmentPath(widget.message);
    if (noteText.isEmpty && attachmentPath == null) return;

    final noteId = await showDialog<int>(
      context: context,
      builder: (dialogContext) => AppDialogShell(
        title: appL10n(dialogContext).aiChatAddToNoteTitle,
        icon: Icons.note_add_outlined,
        maxWidth: 560,
        maxHeight: 620,
        bodyPadding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
        child: const _NoteTargetPickerSheet(),
      ),
    );

    if (noteId == null) return;

    final updatedNote =
        await ref.read(notesRepositoryProvider).appendTextToNote(
              noteId: noteId,
              text: noteText,
              storeAsFinalContent: noteText.isNotEmpty,
              attachmentSourcePaths: attachmentPath == null
                  ? const <String>[]
                  : <String>[attachmentPath],
            );
    if (updatedNote == null) return;
    if (!mounted) return;
    AppTopNotification.show(
      context,
      message: appL10n(context).aiChatAddedToNote(updatedNote.title),
      tone: AppTopNotificationTone.success,
    );
  }

  Future<void> _saveAsTask() async {
    final taskTitle = _buildEntryTitle(widget.message);
    final details = _buildEntryDetails(widget.message, title: taskTitle);
    if (taskTitle.isEmpty) {
      return;
    }

    await ref.read(tasksRepositoryProvider).addTask(
          title: taskTitle,
          details: details,
        );
    if (!mounted) {
      return;
    }
    AppTopNotification.show(
      context,
      message: appL10n(context).aiChatSavedAsTask,
      tone: AppTopNotificationTone.success,
    );
  }

  Future<void> _saveAsRoutine() async {
    final routineTitle = _buildEntryTitle(widget.message);
    final details = _buildEntryDetails(widget.message, title: routineTitle);
    if (routineTitle.isEmpty) {
      return;
    }

    await ref.read(routinesRepositoryProvider).addRoutine(
          title: routineTitle,
          details: details,
        );
    if (!mounted) {
      return;
    }
    AppTopNotification.show(
      context,
      message: appL10n(context).aiChatSavedAsRoutine,
      tone: AppTopNotificationTone.success,
    );
  }
}

class _FirstTokenStatusLabel extends StatelessWidget {
  const _FirstTokenStatusLabel({
    required this.analyzingImage,
  });

  final bool analyzingImage;

  @override
  Widget build(BuildContext context) {
    final label = analyzingImage
        ? appL10n(context).aiChatAnalyzingImage
        : appL10n(context).aiChatThinking;
    return Semantics(
      label: label,
      excludeSemantics: true,
      child: Text(
        label,
        style: TextStyle(
          color: Theme.of(context).colorScheme.onSurface.withValues(
                alpha: 0.72,
              ),
          fontStyle: FontStyle.italic,
        ),
      ),
    );
  }
}

class _MessageActionChip extends StatelessWidget {
  const _MessageActionChip({
    required this.keyName,
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final String keyName;
  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        label: label,
        child: Material(
          color: AppTheme.softSurfaceColor(context),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(
              color: AppTheme.primary.withValues(alpha: 0.2),
            ),
          ),
          child: InkWell(
            key: ValueKey('ai-chat-action-$keyName'),
            onTap: onPressed,
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Icon(
                icon,
                size: 20,
                color: AppTheme.primary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NoteTargetPickerSheet extends ConsumerWidget {
  const _NoteTargetPickerSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notesAsync = ref.watch(_chatNoteTargetsProvider);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          appL10n(context).aiChatChooseNoteTarget,
          textAlign: TextAlign.center,
          style: TextStyle(
            color:
                Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.62),
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 360,
          child: notesAsync.when(
            data: (notes) {
              if (notes.isEmpty) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Text(
                      appL10n(context).aiChatNoNotesAvailable,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Theme.of(context)
                            .colorScheme
                            .onSurface
                            .withValues(alpha: 0.62),
                      ),
                    ),
                  ),
                );
              }

              return ListView.separated(
                shrinkWrap: true,
                itemCount: notes.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final note = notes[index];
                  final preview =
                      (note.refinedText ?? note.originalText).trim();
                  return Material(
                    color: AppTheme.softSurfaceColor(context),
                    borderRadius: BorderRadius.circular(18),
                    child: ListTile(
                      onTap: () => Navigator.of(context).pop(note.id),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                      title: Text(
                        note.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: preview.isEmpty
                          ? null
                          : Text(
                              preview,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                    ),
                  );
                },
              );
            },
            loading: () => const Center(
              child: CircularProgressIndicator(color: AppTheme.primary),
            ),
            error: (error, _) => Center(
              child: Text(
                appL10n(context).aiChatErrorLoadingNotes(error.toString()),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

bool _hasSavableMessageContent(AiChatMessage message) {
  return _buildNoteBodyText(message).isNotEmpty ||
      _normalizedMessageAttachmentPath(message) != null;
}

String _buildClipboardExportText(BuildContext context, AiChatMessage message) {
  final parts = <String>[];
  final attachmentPath = _normalizedMessageAttachmentPath(message);
  if (attachmentPath != null) {
    parts.add(
      appL10n(context).aiChatClipboardImageLabel(
        _chatAttachmentFileName(attachmentPath),
      ),
    );
  }

  final noteText = _buildNoteBodyText(message);
  if (noteText.isNotEmpty) {
    parts.add(noteText);
  }

  return parts.join('\n\n').trim();
}

String _buildNoteBodyText(AiChatMessage message) {
  return message.content.trim();
}

String _buildEntryTitle(AiChatMessage message) {
  final content = _buildNoteBodyText(message);
  if (content.isEmpty) {
    return '';
  }

  final firstLine = content
      .split('\n')
      .map((line) => line.trim())
      .firstWhere((line) => line.isNotEmpty, orElse: () => content);
  return firstLine.length <= 80
      ? firstLine
      : '${firstLine.substring(0, 77).trimRight()}...';
}

String? _buildEntryDetails(
  AiChatMessage message, {
  required String title,
}) {
  final content = _buildNoteBodyText(message);
  if (content.isEmpty) {
    return null;
  }

  final normalized = content.trim();
  if (normalized == title) {
    return null;
  }
  return normalized;
}

String? _normalizedMessageAttachmentPath(AiChatMessage message) {
  final attachmentPath = message.attachmentPath?.trim();
  if (attachmentPath == null || attachmentPath.isEmpty) {
    return null;
  }
  return attachmentPath;
}

String _chatAttachmentFileName(String imagePath) {
  final normalized = imagePath.replaceAll('\\', '/');
  final segments = normalized.split('/');
  return segments.isEmpty ? imagePath : segments.last;
}

class _ChatComposer extends StatelessWidget {
  const _ChatComposer({
    required this.controller,
    required this.focusNode,
    required this.isListening,
    required this.isSending,
    required this.selectedAttachmentPath,
    required this.onGalleryTap,
    required this.onCameraTap,
    required this.onRemoveAttachment,
    required this.onPreviewAttachment,
    required this.onSend,
    required this.onMicTap,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool isListening;
  final bool isSending;
  final String? selectedAttachmentPath;
  final VoidCallback onGalleryTap;
  final VoidCallback onCameraTap;
  final VoidCallback onRemoveAttachment;
  final VoidCallback onPreviewAttachment;
  final VoidCallback onSend;
  final VoidCallback onMicTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
      decoration: BoxDecoration(
        color: AppTheme.searchSurfaceColor(context),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: theme.colorScheme.onSurface.withValues(alpha: 0.1),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (selectedAttachmentPath?.trim().isNotEmpty == true) ...[
            _AttachmentPreview(
              imagePath: selectedAttachmentPath!.trim(),
              onRemove: onRemoveAttachment,
              onPreview: onPreviewAttachment,
            ),
            const SizedBox(height: 10),
          ],
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              IconButton(
                onPressed: onGalleryTap,
                icon: const Icon(Icons.photo_library_outlined),
                tooltip: appL10n(context).aiChatChoosePhoto,
              ),
              IconButton(
                onPressed: onCameraTap,
                icon: const Icon(Icons.photo_camera_outlined),
                tooltip: appL10n(context).aiChatTakePhoto,
              ),
              Expanded(
                child: TextField(
                  controller: controller,
                  focusNode: focusNode,
                  minLines: 1,
                  maxLines: 5,
                  textInputAction: TextInputAction.newline,
                  decoration: InputDecoration(
                    hintText: isListening
                        ? appL10n(context).aiChatListening
                        : appL10n(context).aiChatAskAnything,
                    border: InputBorder.none,
                  ),
                ),
              ),
              IconButton(
                onPressed: onMicTap,
                icon: Icon(
                  isListening ? Icons.mic_rounded : Icons.mic_none_rounded,
                  color: isListening ? AppTheme.primary : null,
                ),
                tooltip: appL10n(context).aiChatVoiceInput,
              ),
              FilledButton(
                onPressed: isSending ? null : onSend,
                style: FilledButton.styleFrom(
                  backgroundColor: AppTheme.primary,
                  foregroundColor: Colors.black,
                ),
                child: isSending
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.black,
                        ),
                      )
                    : const Icon(Icons.arrow_upward_rounded),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AttachmentPreview extends StatelessWidget {
  const _AttachmentPreview({
    required this.imagePath,
    this.onRemove,
    this.onPreview,
    this.isCompact = false,
  });

  final String imagePath;
  final VoidCallback? onRemove;
  final VoidCallback? onPreview;
  final bool isCompact;

  @override
  Widget build(BuildContext context) {
    final previewSize = isCompact ? 120.0 : 88.0;

    return Align(
      alignment: Alignment.centerLeft,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onPreview,
              borderRadius: BorderRadius.circular(18),
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: Theme.of(context)
                        .colorScheme
                        .onSurface
                        .withValues(alpha: 0.08),
                  ),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: Image.file(
                    File(imagePath),
                    width: previewSize,
                    height: previewSize,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) {
                      return Container(
                        width: previewSize,
                        height: previewSize,
                        color: AppTheme.softSurfaceColor(context),
                        alignment: Alignment.center,
                        child: const Icon(Icons.broken_image_outlined),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
          if (onRemove != null)
            Positioned(
              top: -8,
              right: -8,
              child: Material(
                color: Theme.of(context).colorScheme.surface,
                shape: const CircleBorder(),
                child: InkWell(
                  onTap: onRemove,
                  customBorder: const CircleBorder(),
                  child: const Padding(
                    padding: EdgeInsets.all(6),
                    child: Icon(Icons.close_rounded, size: 16),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ChatAiWorkStatus extends StatelessWidget {
  const _ChatAiWorkStatus({
    required this.queueStatus,
    required this.workStatus,
    required this.coolingStatus,
    required this.runtimeControlStatus,
  });

  final AiNoteQueueStatus? queueStatus;
  final AiWorkSchedulerStatus? workStatus;
  final AiCoolingStatus coolingStatus;
  final AiRuntimeControlStatus runtimeControlStatus;

  @override
  Widget build(BuildContext context) {
    final queued = queueStatus?.queuedCount ?? 0;
    final active = queueStatus?.activeCount ?? 0;
    final paused = workStatus?.backgroundManuallyPaused == true;
    final runtimeUnloaded =
        runtimeControlStatus.residency == AiRuntimeResidency.unloaded;
    if (!coolingStatus.isVisible &&
        !paused &&
        !runtimeUnloaded &&
        queued == 0 &&
        active == 0) {
      return const SizedBox.shrink();
    }

    final theme = Theme.of(context);
    final l10n = appL10n(context);
    final statusText = runtimeUnloaded && (queued > 0 || active > 0)
        ? l10n.aiChatBackgroundNotesWaitingCanLoadOnSend
        : localizedAiCoolingMessage(context, coolingStatus) ??
            (paused
                ? l10n.aiChatStatusPaused(active, queued)
                : l10n.aiChatStatusActive(active, queued));
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: AppTheme.primary.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: AppTheme.primary.withValues(alpha: 0.20),
          ),
        ),
        child: Row(
          children: [
            Icon(
              runtimeUnloaded && (queued > 0 || active > 0)
                  ? Icons.eject_rounded
                  : coolingStatus.isVisible
                      ? Icons.device_thermostat_rounded
                      : paused
                          ? Icons.pause_circle_outline
                          : Icons.auto_awesome,
              size: 18,
              color: AppTheme.primary,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    statusText,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color:
                          theme.colorScheme.onSurface.withValues(alpha: 0.78),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (localizedAiCoolingTimerLabel(context, coolingStatus) !=
                      null) ...[
                    const SizedBox(height: 2),
                    Text(
                      localizedAiCoolingTimerLabel(context, coolingStatus)!,
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ConversationHistorySheet extends ConsumerWidget {
  const _ConversationHistorySheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final conversationsAsync = ref.watch(chatConversationsProvider);

    return conversationsAsync.when(
      data: (conversations) {
        if (conversations.isEmpty) {
          return SizedBox(
            height: 180,
            child: Center(child: Text(appL10n(context).aiChatNoSavedChats)),
          );
        }

        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
              tileColor: AppTheme.softSurfaceColor(context),
              leading: const Icon(
                Icons.add_comment_outlined,
                color: AppTheme.primary,
              ),
              title: Text(appL10n(context).aiChatStartNewChatAction),
              onTap: () => Navigator.pop(context, 0),
            ),
            const SizedBox(height: 12),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: conversations.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final conversation = conversations[index];
                  return ListTile(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                    tileColor: AppTheme.softSurfaceColor(context),
                    title: Text(
                      conversation.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(_formatDate(conversation.updatedAt)),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => Navigator.pop(context, conversation.id),
                  );
                },
              ),
            ),
          ],
        );
      },
      loading: () => const SizedBox(
        height: 180,
        child: Center(
          child: CircularProgressIndicator(color: AppTheme.primary),
        ),
      ),
      error: (error, _) => SizedBox(
        height: 180,
        child: Center(
          child: Text(appL10n(context).genericErrorMessage(error.toString())),
        ),
      ),
    );
  }

  String _formatDate(DateTime value) {
    final hours = value.hour.toString().padLeft(2, '0');
    final minutes = value.minute.toString().padLeft(2, '0');
    return '${value.year}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')} $hours:$minutes';
  }
}
