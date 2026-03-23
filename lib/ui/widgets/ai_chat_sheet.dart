import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:mind_flow/ai/ai_note_status.dart';
import 'package:mind_flow/ai/application/ai_note_processor.dart';
import 'package:mind_flow/ai/application/ai_chat_service.dart';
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

  @override
  void initState() {
    super.initState();
    _conversationId = widget.initialConversationId;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _focusNode.requestFocus();
      }
    });
  }

  @override
  void dispose() {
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
    final activeConversation = conversationsAsync.asData?.value
        .where((item) => item.id == _conversationId)
        .fold<AiChatConversation?>(null, (previous, item) => previous ?? item);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
        child: Column(
          children: [
            _ChatHeader(
              title: activeConversation?.title ?? 'AI Chat',
              onHistoryTap: _openHistory,
            ),
            const SizedBox(height: 16),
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
      if (!mounted || !_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    });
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
    await ref.read(aiChatServiceProvider).sendMessage(
          conversationId: _conversationId,
          text: text,
          attachmentPath: attachmentPath,
        );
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
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (context) => const _ConversationHistorySheet(),
    );

    if (selectedConversationId == null || !mounted) return;

    setState(() {
      _conversationId = selectedConversationId;
      _lastMessageCount = 0;
    });
  }
}

class _ChatHeader extends StatelessWidget {
  const _ChatHeader({
    required this.title,
    required this.onHistoryTap,
  });

  final String title;
  final VoidCallback onHistoryTap;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 44,
          height: 4,
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.12),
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
              color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.22),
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
                color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.56),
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

class _MessageBubbleState extends ConsumerState<_MessageBubble> {
  bool _showThinking = false;

  @override
  Widget build(BuildContext context) {
    final message = widget.message;
    final role = AiChatMessageRole.fromValue(message.role);
    final status = AiChatMessageStatus.fromValue(message.status);
    final isUser = role == AiChatMessageRole.user;
    final bubbleColor = isUser
        ? AppTheme.primary
        : Theme.of(context).colorScheme.surfaceContainerHighest;
    final textColor = isUser ? Colors.black : Theme.of(context).colorScheme.onSurface;
    final hasSavableContent = _hasSavableMessageContent(message);
    final hasThinking = message.thinking?.trim().isNotEmpty == true;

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
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (message.attachmentPath?.trim().isNotEmpty == true) ...[
                    _AttachmentPreview(
                      imagePath: message.attachmentPath!.trim(),
                      isCompact: true,
                    ),
                    if (status != AiChatMessageStatus.pending &&
                        message.content.trim().isNotEmpty)
                      const SizedBox(height: 10),
                  ],
                  if (status == AiChatMessageStatus.pending)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Theme.of(context)
                                .colorScheme
                                .onSurface
                                .withValues(alpha: 0.7),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'AI is thinking...',
                          style: TextStyle(
                            color: Theme.of(context)
                                .colorScheme
                                .onSurface
                                .withValues(alpha: 0.7),
                          ),
                        ),
                      ],
                    )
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
                  ] else if (message.content.trim().isNotEmpty)
                    Text(
                      message.content,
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
                  if (!isUser && hasThinking && status == AiChatMessageStatus.sent) ...[
                    const SizedBox(height: 10),
                    _ThinkingPanel(
                      isExpanded: _showThinking,
                      thinkingText: message.thinking!.trim(),
                      onTap: () {
                        setState(() {
                          _showThinking = !_showThinking;
                        });
                      },
                    ),
                  ],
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

    final noteId = await ref.read(notesRepositoryProvider).addNote(
          _chatShortcutNoteTitle,
          noteText,
          aiStatus:
              noteText.isEmpty ? AiNoteStatus.succeeded : AiNoteStatus.queued,
          aiDecisionReason: noteText.isEmpty
              ? 'AI refinement is skipped for image-only notes.'
              : null,
          attachmentSourcePaths:
              attachmentPath == null ? const <String>[] : <String>[attachmentPath],
        );
    if (noteText.isNotEmpty) {
      unawaited(ref.read(aiNoteProcessorProvider).queueAndProcess(noteId));
    }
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
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (context) => const _NoteTargetPickerSheet(),
    );

    if (noteId == null) return;

    final updatedNote = await ref.read(notesRepositoryProvider).appendTextToNote(
          noteId: noteId,
          text: noteText,
          attachmentSourcePaths:
              attachmentPath == null ? const <String>[] : <String>[attachmentPath],
        );
    if (updatedNote == null) return;

    if (noteText.isNotEmpty) {
      unawaited(ref.read(aiNoteProcessorProvider).queueAndProcess(noteId));
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Added to ${updatedNote.title}.'),
        behavior: SnackBarBehavior.floating,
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
    return ActionChip(
      avatar: Icon(icon, size: 16),
      label: Text(label),
      onPressed: onPressed,
      side: BorderSide(
        color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.08),
      ),
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerHigh,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      visualDensity: VisualDensity.compact,
    );
  }
}

class _ThinkingPanel extends StatelessWidget {
  const _ThinkingPanel({
    required this.isExpanded,
    required this.thinkingText,
    required this.onTap,
  });

  final bool isExpanded;
  final String thinkingText;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.78);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.psychology_alt_outlined,
                  size: 16,
                  color: accent,
                ),
                const SizedBox(width: 6),
                Text(
                  isExpanded ? 'Hide thinking' : 'Show thinking',
                  style: TextStyle(
                    color: accent,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  isExpanded
                      ? Icons.keyboard_arrow_up_rounded
                      : Icons.keyboard_arrow_down_rounded,
                  size: 18,
                  color: accent,
                ),
              ],
            ),
          ),
        ),
        AnimatedCrossFade(
          firstChild: const SizedBox.shrink(),
          secondChild: Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.08),
                ),
              ),
              child: Text(
                thinkingText,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.78),
                  height: 1.45,
                ),
              ),
            ),
          ),
          crossFadeState:
              isExpanded ? CrossFadeState.showSecond : CrossFadeState.showFirst,
          duration: const Duration(milliseconds: 180),
        ),
      ],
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
                color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.12),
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
                color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.62),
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
                      final preview = (note.refinedText ?? note.originalText).trim();
                      return Material(
                        color: Theme.of(context).colorScheme.surfaceContainerHigh,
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
    parts.add('[Image from AI chat: ${_chatAttachmentFileName(attachmentPath)}]');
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
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.08),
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
                    hintText: isListening ? 'Listening...' : 'Ask the AI anything',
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
                color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.08),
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
                    color: Theme.of(context).colorScheme.surfaceContainerHighest,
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
                Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.12),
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
                        tileColor: Theme.of(context)
                            .colorScheme
                            .surfaceContainerHighest
                            .withValues(alpha: 0.46),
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
