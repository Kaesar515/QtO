import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mind_flow/ai/ai_note_status.dart';
import 'package:mind_flow/ai/application/ai_chat_service.dart';
import 'package:mind_flow/ai/application/ai_note_processor.dart';
import 'package:mind_flow/ai/application/ai_runtime_manager.dart';
import 'package:mind_flow/ai/application/ai_work_scheduler.dart';
import 'package:mind_flow/ai/domain/entities/ai_chat_message_role.dart';
import 'package:mind_flow/ai/domain/entities/ai_chat_message_status.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/notes_repository.dart';
import 'package:mind_flow/theme/app_theme.dart';
import 'package:image_picker/image_picker.dart';
import 'package:speech_to_text/speech_to_text.dart';

final _chatNoteTargetsProvider = StreamProvider.autoDispose<List<Note>>((ref) {
  return ref.watch(notesRepositoryProvider).watchActiveNotes();
});

const _chatShortcutNoteTitle = 'New Note';

class AiChatSheet extends ConsumerStatefulWidget {
  const AiChatSheet({
    super.key,
    required this.initialConversationId,
  });

  final int initialConversationId;

  @override
  ConsumerState<AiChatSheet> createState() => _AiChatSheetState();
}

class _AiChatSheetState extends ConsumerState<AiChatSheet> {
  final TextEditingController _composerController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final FocusNode _focusNode = FocusNode();
  final SpeechToText _speechToText = SpeechToText();
  final ImagePicker _imagePicker = ImagePicker();

  late int _conversationId;
  String? _selectedAttachmentPath;
  bool _speechReady = false;
  bool _isListening = false;
  bool _speechAttempted = false;
  int _lastMessageCount = 0;
  AiBackgroundPauseHandle? _backgroundPauseHandle;

  @override
  void initState() {
    super.initState();
    _conversationId = widget.initialConversationId;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(lastActiveChatConversationIdProvider.notifier).state =
          _conversationId;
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
    final messagesAsync = ref.watch(chatMessagesProvider(_conversationId));
    final conversationsAsync = ref.watch(chatConversationsProvider);
    final queueStatus = ref.watch(aiNoteQueueStatusProvider).valueOrNull;
    final workStatus = ref.watch(aiRuntimeWorkStatusProvider).valueOrNull;
    final activeConversation = conversationsAsync.asData?.value
        .where((item) => item.id == _conversationId)
        .fold<AiChatConversation?>(null, (previous, item) => previous ?? item);
    final keyboardInset = MediaQuery.viewInsetsOf(context).bottom;

    return AnimatedPadding(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
      padding: EdgeInsets.only(bottom: keyboardInset),
      child: SafeArea(
        top: true,
        bottom: false,
        child: Column(
          children: [
            const SizedBox(height: 8),
            _ChatHeader(
              title: activeConversation?.title ?? 'AI Chat',
              onHistoryTap: _openHistory,
              onNewChatTap: _startNewChat,
            ),
            const SizedBox(height: 16),
            _ChatAiWorkStatus(
              queueStatus: queueStatus,
              workStatus: workStatus,
              onOpenFlowTap: _openAiFlow,
            ),
            const SizedBox(height: 12),
            Expanded(
              child: messagesAsync.when(
                data: (messages) {
                  _scheduleScroll(messages.length);
                  if (messages.isEmpty) {
                    return _EmptyChatState(
                      onPromptTap: (text) => unawaited(_seedPrompt(text)),
                    );
                  }
                  return ListView.separated(
                    controller: _scrollController,
                    padding: const EdgeInsets.only(bottom: 12),
                    itemCount: messages.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final message = messages[index];
                      return _MessageBubble(message: message);
                    },
                  );
                },
                loading: () => const Center(
                  child: CircularProgressIndicator(color: AppTheme.primary),
                ),
                error: (error, _) => Center(child: Text('Error: $error')),
              ),
            ),
            const SizedBox(height: 12),
            _ChatComposer(
              controller: _composerController,
              focusNode: _focusNode,
              isListening: _isListening,
              selectedAttachmentPath: _selectedAttachmentPath,
              onGalleryTap: _pickPhotoFromGallery,
              onCameraTap: _takePhoto,
              onRemoveAttachment: _clearAttachment,
              onSend: _sendCurrentText,
              onMicTap: _toggleMic,
            ),
          ],
        ),
      ),
    );
  }

  void _scheduleScroll(int messageCount) {
    if (messageCount == _lastMessageCount) return;
    _lastMessageCount = messageCount;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollToBottom(animated: true);
    });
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
    _composerController.text = text;
    _composerController.selection = TextSelection.collapsed(
      offset: _composerController.text.length,
    );
    await _sendCurrentText();
  }

  Future<void> _sendCurrentText() async {
    final text = _composerController.text.trim();
    final attachmentPath = _selectedAttachmentPath?.trim();
    if (text.isEmpty && (attachmentPath == null || attachmentPath.isEmpty)) {
      return;
    }

    _composerController.clear();
    _clearAttachment();
    await ref.read(aiNoteProcessorProvider).yieldActiveBackgroundWorkForChat(
          reason: 'chat_send',
        );
    await ref.read(aiChatServiceProvider).sendMessage(
          conversationId: _conversationId,
          text: text,
          attachmentPath: attachmentPath,
        );
  }

  void _openAiFlow() {
    unawaited(Navigator.of(context).maybePop());
    context.go('/inbox');
  }

  Future<void> _pickPhotoFromGallery() {
    return _pickPhoto(ImageSource.gallery);
  }

  Future<void> _takePhoto() {
    return _pickPhoto(ImageSource.camera);
  }

  Future<void> _pickPhoto(ImageSource source) async {
    try {
      final pickedFile = await _imagePicker.pickImage(
        source: source,
        imageQuality: 88,
      );
      if (pickedFile == null || !mounted) return;
      setState(() {
        _selectedAttachmentPath = pickedFile.path;
      });
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            source == ImageSource.camera
                ? 'Camera capture is unavailable on this device.'
                : 'Photo selection is unavailable on this device.',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _clearAttachment() {
    if (!mounted) return;
    setState(() {
      _selectedAttachmentPath = null;
    });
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
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                error.errorMsg.isEmpty
                    ? 'Voice input is unavailable on this device.'
                    : error.errorMsg,
              ),
              behavior: SnackBarBehavior.floating,
            ),
          );
        },
      );
    }

    if (!mounted) return;

    if (!_speechReady) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Voice input is unavailable or permission was denied.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    setState(() {
      _isListening = true;
    });

    await _speechToText.listen(
      // Plugin version in this app still exposes these parameters directly.
      // ignore: deprecated_member_use
      listenMode: ListenMode.confirmation,
      // ignore: deprecated_member_use
      partialResults: true,
      onResult: (result) {
        if (!mounted) return;
        final words = result.recognizedWords.trim();
        _composerController.text = words;
        _composerController.selection = TextSelection.collapsed(
          offset: words.length,
        );
      },
    );
  }

  Future<void> _openHistory() async {
    final selectedConversationId = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: AppTheme.panelSurfaceColor(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (context) => const _ConversationHistorySheet(),
    );

    if (selectedConversationId == null || !mounted) return;

    if (selectedConversationId == 0) {
      await _startNewChat();
      return;
    }

    setState(() {
      _conversationId = selectedConversationId;
      _lastMessageCount = 0;
    });
    ref.read(lastActiveChatConversationIdProvider.notifier).state =
        selectedConversationId;
  }

  Future<void> _startNewChat() async {
    final conversationId =
        await ref.read(aiChatServiceProvider).createConversation();
    if (!mounted) return;
    setState(() {
      _conversationId = conversationId;
      _lastMessageCount = 0;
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
  });

  final String title;
  final VoidCallback onHistoryTap;
  final VoidCallback onNewChatTap;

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
        IconButton(
          onPressed: onNewChatTap,
          icon: const Icon(Icons.add_comment_outlined),
          tooltip: 'New chat',
        ),
        IconButton(
          onPressed: onHistoryTap,
          icon: const Icon(Icons.history_rounded),
          tooltip: 'Chat history',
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
    const prompts = [
      'Help me test this local AI chat.',
      'Give me 3 ideas for today.',
      'Rewrite this message more clearly.',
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
              'Start a new AI chat',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 8),
            Text(
              'Type or speak first, then send when you are ready.',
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
  });

  final AiChatMessage message;

  @override
  ConsumerState<_MessageBubble> createState() => _MessageBubbleState();
}

class _MessageBubbleState extends ConsumerState<_MessageBubble>
    with SingleTickerProviderStateMixin {
  static final RegExp _wordChunkPattern = RegExp(r'\S+\s*');

  late final AnimationController _revealController;
  VoidCallback? _revealListener;
  List<String> _revealChunks = const <String>[];
  int _revealStep = 1;
  String _visibleContent = '';
  bool _isRevealRunning = false;

  @override
  void initState() {
    super.initState();
    _revealController = AnimationController(vsync: this);
    _syncFromMessage(initial: true);
  }

  @override
  void didUpdateWidget(covariant _MessageBubble oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldStatus = AiChatMessageStatus.fromValue(oldWidget.message.status);
    final newStatus = AiChatMessageStatus.fromValue(widget.message.status);
    final hadVisiblePendingContent = _isAssistantMessage(oldWidget.message) &&
        oldStatus == AiChatMessageStatus.pending &&
        oldWidget.message.content.trim().isNotEmpty;
    final replyJustFinished = _isAssistantMessage(widget.message) &&
        oldStatus == AiChatMessageStatus.pending &&
        newStatus == AiChatMessageStatus.sent;
    if (replyJustFinished && !hadVisiblePendingContent) {
      _startReveal(widget.message.content);
      return;
    }
    if (oldWidget.message.content != widget.message.content ||
        oldWidget.message.status != widget.message.status ||
        oldWidget.message.id != widget.message.id) {
      _syncFromMessage();
    }
  }

  @override
  void dispose() {
    if (_revealListener != null) {
      _revealController.removeListener(_revealListener!);
    }
    _revealController.dispose();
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
                      const _FirstTokenTypingIndicator()
                  else if (status == AiChatMessageStatus.failed) ...[
                    Text(
                      'Reply failed',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: Colors.redAccent.shade100,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      message.error?.trim().isNotEmpty == true
                          ? message.error!.trim()
                          : 'The AI reply could not be generated.',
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
                      'Photo attached',
                      style: TextStyle(
                        color: textColor.withValues(alpha: 0.8),
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                ],
              ),
            ),
            if (status == AiChatMessageStatus.sent &&
                hasSavableContent &&
                !_isRevealRunning) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _MessageActionChip(
                    icon: Icons.content_copy_rounded,
                    label: 'Copy',
                    onPressed: _copyMessageContent,
                  ),
                  _MessageActionChip(
                    icon: Icons.note_add_outlined,
                    label: 'Save note',
                    onPressed: _saveAsNewNote,
                  ),
                  _MessageActionChip(
                    icon: Icons.drive_file_move_outline,
                    label: 'Add to note',
                    onPressed: _appendToExistingNote,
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
    _stopRevealAnimation();
    _visibleContent = widget.message.content;
    _isRevealRunning = false;
    if (!initial && mounted) {
      setState(() {});
    }
  }

  void _startReveal(String content) {
    _stopRevealAnimation();
    final chunks = _wordChunkPattern
        .allMatches(content)
        .map((match) => match.group(0)!)
        .toList(growable: false);
    if (chunks.isEmpty) {
      setState(() {
        _visibleContent = content;
        _isRevealRunning = false;
      });
      return;
    }

    final step = chunks.length > 80
        ? 3
        : chunks.length > 36
            ? 2
            : 1;
    final intervalMs = chunks.length > 80
        ? 16
        : chunks.length > 36
            ? 24
            : 36;
    final totalGroups = ((chunks.length + step) - 1) ~/ step;
    const initialGroups = 1;
    final initialChunkCount = step > chunks.length ? chunks.length : step;
    _revealChunks = chunks;
    _revealStep = step;
    setState(() {
      _visibleContent = chunks.take(initialChunkCount).join();
      _isRevealRunning = initialChunkCount < chunks.length;
    });

    if (initialChunkCount >= chunks.length) {
      return;
    }

    _revealController.duration =
        Duration(milliseconds: totalGroups * intervalMs);
    _revealListener = () {
      final progress = _revealController.value;
      final revealedGroups =
          initialGroups + ((totalGroups - initialGroups) * progress).ceil();
      final chunkCount = (revealedGroups * _revealStep) > _revealChunks.length
          ? _revealChunks.length
          : revealedGroups * _revealStep;
      if (!mounted) {
        return;
      }
      setState(() {
        _visibleContent = _revealChunks.take(chunkCount).join();
        _isRevealRunning = chunkCount < _revealChunks.length;
      });
    };
    _revealController.addListener(_revealListener!);
    _revealController.forward(from: 0);
  }

  void _stopRevealAnimation() {
    _revealController.stop();
    _revealController.reset();
    if (_revealListener != null) {
      _revealController.removeListener(_revealListener!);
      _revealListener = null;
    }
    _revealChunks = const <String>[];
    _revealStep = 1;
  }

  bool _isAssistantMessage(AiChatMessage message) {
    return AiChatMessageRole.fromValue(message.role) ==
        AiChatMessageRole.assistant;
  }

  String _displayContentFor(AiChatMessage message) {
    final status = AiChatMessageStatus.fromValue(message.status);
    if (_isAssistantMessage(message) && _visibleContent.trim().isNotEmpty) {
      if (status == AiChatMessageStatus.pending || _isRevealRunning) {
        return '${_visibleContent.trimRight()} |';
      }
      return _visibleContent;
    }
    return message.content;
  }

  Future<void> _copyMessageContent() async {
    final exportText = _buildClipboardExportText(widget.message);
    if (exportText.isEmpty) return;

    await Clipboard.setData(ClipboardData(text: exportText));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Copied to clipboard.'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _saveAsNewNote() async {
    final noteText = _buildNoteBodyText(widget.message);
    final attachmentPath = _normalizedMessageAttachmentPath(widget.message);
    if (noteText.isEmpty && attachmentPath == null) return;

    await ref.read(notesRepositoryProvider).addNote(
          _chatShortcutNoteTitle,
          noteText,
          refinedText: noteText.isEmpty ? null : noteText,
          aiStatus: AiNoteStatus.succeeded,
          aiDecisionReason: noteText.isEmpty
              ? 'AI refinement is skipped for image-only notes.'
              : 'Saved from AI chat.',
          storeAsFinalContent: noteText.isNotEmpty,
          attachmentSourcePaths: attachmentPath == null
              ? const <String>[]
              : <String>[attachmentPath],
        );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Saved as a new note.'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _appendToExistingNote() async {
    final noteText = _buildNoteBodyText(widget.message);
    final attachmentPath = _normalizedMessageAttachmentPath(widget.message);
    if (noteText.isEmpty && attachmentPath == null) return;

    final noteId = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: AppTheme.panelSurfaceColor(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (context) => const _NoteTargetPickerSheet(),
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
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Added to ${updatedNote.title}.'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}

class _FirstTokenTypingIndicator extends StatelessWidget {
  const _FirstTokenTypingIndicator();

  @override
  Widget build(BuildContext context) {
    final color =
        Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.64);
    return Semantics(
      label: 'Waiting for first words',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: List<Widget>.generate(
          3,
          (index) => Padding(
            padding: EdgeInsets.only(right: index == 2 ? 0 : 5),
            child: Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MessageActionChip extends StatelessWidget {
  const _MessageActionChip({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final actionKey =
        'ai-chat-action-${label.toLowerCase().replaceAll(' ', '-')}';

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
            key: ValueKey(actionKey),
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

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 44,
              height: 4,
              decoration: BoxDecoration(
                color: Theme.of(context)
                    .colorScheme
                    .onSurface
                    .withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Add to note',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 8),
            Text(
              'Choose which note should receive this chat content.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Theme.of(context)
                    .colorScheme
                    .onSurface
                    .withValues(alpha: 0.62),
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
                          'No notes available yet. Use "Save note" first.',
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
                  child: Text('Failed to load notes: $error'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

bool _hasSavableMessageContent(AiChatMessage message) {
  return _buildNoteBodyText(message).isNotEmpty ||
      _normalizedMessageAttachmentPath(message) != null;
}

String _buildClipboardExportText(AiChatMessage message) {
  final parts = <String>[];
  final attachmentPath = _normalizedMessageAttachmentPath(message);
  if (attachmentPath != null) {
    parts.add(
        '[Image from AI chat: ${_chatAttachmentFileName(attachmentPath)}]');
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
    required this.selectedAttachmentPath,
    required this.onGalleryTap,
    required this.onCameraTap,
    required this.onRemoveAttachment,
    required this.onSend,
    required this.onMicTap,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool isListening;
  final String? selectedAttachmentPath;
  final VoidCallback onGalleryTap;
  final VoidCallback onCameraTap;
  final VoidCallback onRemoveAttachment;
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
            ),
            const SizedBox(height: 10),
          ],
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              IconButton(
                onPressed: onGalleryTap,
                icon: const Icon(Icons.photo_library_outlined),
                tooltip: 'Choose photo',
              ),
              IconButton(
                onPressed: onCameraTap,
                icon: const Icon(Icons.photo_camera_outlined),
                tooltip: 'Take photo',
              ),
              Expanded(
                child: TextField(
                  controller: controller,
                  focusNode: focusNode,
                  minLines: 1,
                  maxLines: 5,
                  textInputAction: TextInputAction.newline,
                  decoration: InputDecoration(
                    hintText:
                        isListening ? 'Listening...' : 'Ask the AI anything',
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
                tooltip: 'Voice input',
              ),
              FilledButton(
                onPressed: onSend,
                style: FilledButton.styleFrom(
                  backgroundColor: AppTheme.primary,
                  foregroundColor: Colors.black,
                ),
                child: const Icon(Icons.arrow_upward_rounded),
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
    this.isCompact = false,
  });

  final String imagePath;
  final VoidCallback? onRemove;
  final bool isCompact;

  @override
  Widget build(BuildContext context) {
    final previewSize = isCompact ? 120.0 : 88.0;

    return Align(
      alignment: Alignment.centerLeft,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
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
    required this.onOpenFlowTap,
  });

  final AiNoteQueueStatus? queueStatus;
  final AiWorkSchedulerStatus? workStatus;
  final VoidCallback onOpenFlowTap;

  @override
  Widget build(BuildContext context) {
    final queued = queueStatus?.queuedCount ?? 0;
    final active = queueStatus?.activeCount ?? 0;
    final paused = workStatus?.backgroundManuallyPaused == true;
    if (!paused && queued == 0 && active == 0) {
      return const SizedBox.shrink();
    }

    final theme = Theme.of(context);
    final statusText = paused
        ? 'Note refinement paused while you chat. Processing $active, queued $queued.'
        : 'AI notes: processing $active, queued $queued.';
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: AppTheme.primary.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: AppTheme.primary.withValues(alpha: 0.20),
          ),
        ),
        child: Row(
          children: [
            Icon(
              paused ? Icons.pause_circle_outline : Icons.auto_awesome,
              size: 18,
              color: AppTheme.primary,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                statusText,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.78),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            TextButton(
              onPressed: onOpenFlowTap,
              child: const Text('View flow'),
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

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 18),
        child: conversationsAsync.when(
          data: (conversations) {
            if (conversations.isEmpty) {
              return const SizedBox(
                height: 180,
                child: Center(child: Text('No saved chats yet.')),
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
                  title: const Text('Start new chat'),
                  onTap: () => Navigator.pop(context, 0),
                ),
                const SizedBox(height: 8),
                Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Theme.of(context)
                        .colorScheme
                        .onSurface
                        .withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Chat History',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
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
            child: Center(child: Text('Error: $error')),
          ),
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
