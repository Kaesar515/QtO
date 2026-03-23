import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mind_flow/ai/ai_note_status.dart';
import 'package:mind_flow/ai/application/ai_note_processor.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/notes_repository.dart';
import 'package:mind_flow/theme/app_theme.dart';

const _defaultNewNoteTitle = 'New Note';
const _imageOnlyNoteReason = 'AI refinement is skipped for image-only notes.';

class NoteEditorDialog extends ConsumerStatefulWidget {
  const NoteEditorDialog({
    super.key,
    this.note,
    this.initialAttachments = const <NoteAttachment>[],
  });

  final Note? note;
  final List<NoteAttachment> initialAttachments;

  @override
  ConsumerState<NoteEditorDialog> createState() => _NoteEditorDialogState();
}

class _NoteEditorDialogState extends ConsumerState<NoteEditorDialog> {
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _contentController = TextEditingController();
  final ImagePicker _imagePicker = ImagePicker();

  late List<NoteAttachment> _keptExistingAttachments;
  final List<String> _pendingAttachmentPaths = <String>[];
  bool _isSaving = false;

  bool get _isEditing => widget.note != null;

  @override
  void initState() {
    super.initState();
    _titleController.text = widget.note?.title ?? '';
    _contentController.text = widget.note?.originalText ?? '';
    _keptExistingAttachments = List<NoteAttachment>.from(widget.initialAttachments);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _contentController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AlertDialog(
      backgroundColor: theme.colorScheme.surface,
      title: Text(
        _isEditing ? 'Edit Note' : 'New Note',
        style: const TextStyle(color: AppTheme.primary),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _titleController,
              decoration: InputDecoration(
                hintText: 'Title',
                hintStyle: TextStyle(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.3),
                ),
              ),
              style: TextStyle(color: theme.colorScheme.onSurface),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _contentController,
              maxLines: 5,
              decoration: InputDecoration(
                hintText: _isEditing ? 'Type your note...' : 'Write your note...',
                hintStyle: TextStyle(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.3),
                ),
              ),
              style: TextStyle(color: theme.colorScheme.onSurface),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                _AttachmentIconButton(
                  icon: Icons.camera_alt_outlined,
                  onTap: () => _pickAttachment(ImageSource.camera),
                ),
                const SizedBox(width: 8),
                _AttachmentIconButton(
                  icon: Icons.photo_library_outlined,
                  onTap: () => _pickAttachment(ImageSource.gallery),
                ),
                const Spacer(),
                Text(
                  'Attach photos to this note',
                  style: TextStyle(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.4),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
            if (_keptExistingAttachments.isNotEmpty || _pendingAttachmentPaths.isNotEmpty) ...[
              const SizedBox(height: 16),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final attachment in _keptExistingAttachments)
                    _NoteDraftAttachmentPreview(
                      imagePath: attachment.filePath,
                      onRemove: () {
                        setState(() {
                          _keptExistingAttachments.removeWhere(
                            (item) => item.id == attachment.id,
                          );
                        });
                      },
                    ),
                  for (final attachmentPath in _pendingAttachmentPaths)
                    _NoteDraftAttachmentPreview(
                      imagePath: attachmentPath,
                      onRemove: () {
                        setState(() {
                          _pendingAttachmentPaths.remove(attachmentPath);
                        });
                      },
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSaving ? null : () => Navigator.pop(context),
          child: Text(
            'CANCEL',
            style: TextStyle(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.4),
            ),
          ),
        ),
        ElevatedButton(
          onPressed: _isSaving ? null : _save,
          style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primary),
          child: _isSaving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.black,
                  ),
                )
              : Text(
                  _isEditing ? 'SAVE' : 'DONE',
                  style: const TextStyle(
                    color: Colors.black,
                    fontWeight: FontWeight.bold,
                  ),
                ),
        ),
      ],
    );
  }

  Future<void> _pickAttachment(ImageSource source) async {
    try {
      final pickedFile = await _imagePicker.pickImage(
        source: source,
        imageQuality: 90,
      );
      if (pickedFile == null || !mounted) return;
      setState(() {
        _pendingAttachmentPaths.add(pickedFile.path);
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

  Future<void> _save() async {
    final title = _resolvedTitle(_titleController.text.trim());
    final content = _contentController.text.trim();
    final hasAttachments =
        _keptExistingAttachments.isNotEmpty || _pendingAttachmentPaths.isNotEmpty;
    if (content.isEmpty && !hasAttachments) {
      return;
    }

    setState(() {
      _isSaving = true;
    });

    final notesRepository = ref.read(notesRepositoryProvider);
    final aiNoteProcessor = ref.read(aiNoteProcessorProvider);
    final shouldQueueAi = content.isNotEmpty;

    try {
      if (!_isEditing) {
        final noteId = await notesRepository.addNote(
          title,
          content,
          aiStatus: shouldQueueAi ? AiNoteStatus.queued : AiNoteStatus.succeeded,
          aiDecisionReason: shouldQueueAi ? null : _imageOnlyNoteReason,
          attachmentSourcePaths: _pendingAttachmentPaths,
        );
        if (shouldQueueAi) {
          unawaited(aiNoteProcessor.queueAndProcess(noteId));
        }
      } else {
        final note = widget.note!;
        final contentChanged = content != note.originalText.trim();
        final titleChanged = title != note.title;
        final attachmentsChanged =
            _pendingAttachmentPaths.isNotEmpty ||
            _keptExistingAttachments.length != widget.initialAttachments.length;

        if (contentChanged || titleChanged) {
          final updatedNote = contentChanged
              ? note.copyWith(
                  title: title,
                  originalText: content,
                  refinedText: const Value(null),
                  aiStatus: shouldQueueAi
                      ? AiNoteStatus.queued
                      : AiNoteStatus.succeeded,
                  aiError: const Value(null),
                  aiIntentClass: const Value(null),
                  aiDecisionReason:
                      Value(shouldQueueAi ? null : _imageOnlyNoteReason),
                  lastAiProcessedAt: const Value(null),
                )
              : note.copyWith(title: title);
          await notesRepository.updateNote(updatedNote);
        }

        if (attachmentsChanged) {
          await notesRepository.syncAttachments(
            noteId: note.id,
            keptAttachmentIds:
                _keptExistingAttachments.map((attachment) => attachment.id),
            newAttachmentSourcePaths: _pendingAttachmentPaths,
          );
        }

        if (contentChanged && shouldQueueAi) {
          unawaited(aiNoteProcessor.queueAndProcess(note.id));
        }
      }

      if (mounted) {
        Navigator.pop(context);
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }
}

String _resolvedTitle(String titleText) {
  return titleText.isEmpty ? _defaultNewNoteTitle : titleText;
}

class _AttachmentIconButton extends StatelessWidget {
  const _AttachmentIconButton({
    required this.icon,
    required this.onTap,
  });

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          color: Colors.transparent,
        ),
        child: Icon(
          icon,
          size: 20,
          color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
        ),
      ),
    );
  }
}

class _NoteDraftAttachmentPreview extends StatelessWidget {
  const _NoteDraftAttachmentPreview({
    required this.imagePath,
    required this.onRemove,
  });

  final String imagePath;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Stack(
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
              width: 86,
              height: 86,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) {
                return Container(
                  width: 86,
                  height: 86,
                  color: Theme.of(context).colorScheme.surfaceContainerHighest,
                  alignment: Alignment.center,
                  child: const Icon(Icons.broken_image_outlined),
                );
              },
            ),
          ),
        ),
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
    );
  }
}
