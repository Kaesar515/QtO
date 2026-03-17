import 'dart:async';

import 'package:drift/drift.dart' hide Column;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mind_flow/ai/ai_note_status.dart';
import 'package:mind_flow/ai/ai_orchestrator.dart';
import 'package:mind_flow/ai/ai_process_result.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/notes_repository.dart';
import 'package:mind_flow/theme/app_theme.dart';
import 'package:mind_flow/ui/widgets/note_card.dart';

final allNotesProvider = StreamProvider((ref) {
  return ref.watch(notesRepositoryProvider).watchAllNotes();
});

const _defaultNewNoteTitle = 'New Note';

class NotesScreen extends ConsumerWidget {
  const NotesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notesAsync = ref.watch(allNotesProvider);
    final repo = ref.watch(notesRepositoryProvider);

    return Scaffold(
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Row(
                      children: [
                        Icon(
                          Icons.auto_awesome,
                          color: AppTheme.primary,
                          size: 32,
                        ),
                        SizedBox(width: 8),
                        Text(
                          'MindFlow',
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            letterSpacing: -0.5,
                          ),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        _CircleIconButton(icon: Icons.search, onTap: () {}),
                        const SizedBox(width: 12),
                        _CircleIconButton(
                          icon: Icons.menu,
                          onTap: () {
                            Scaffold.of(context).openDrawer();
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24.0),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppTheme.surface.withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppTheme.border),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.search, color: Colors.white38),
                      SizedBox(width: 12),
                      Text(
                        'Search your refined thoughts...',
                        style: TextStyle(color: Colors.white38, fontSize: 14),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
                child: Row(
                  children: [
                    _FilterChip(
                      label: 'All Notes',
                      isActive: true,
                      onTap: () {},
                    ),
                    _FilterChip(label: 'Personal', onTap: () {}),
                    _FilterChip(label: 'Project Genesis', onTap: () {}),
                    _FilterChip(label: 'Deep Work', onTap: () {}),
                  ],
                ),
              ),
            ),
            notesAsync.when(
              data: (notes) => SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final note = notes[index];
                      return NoteCard(
                        title: note.title,
                        content: note.refinedText ?? note.originalText,
                        originalContent: note.originalText,
                        time: 'Just now',
                        aiStatus: _normalizedStatus(note.aiStatus),
                        aiError: note.aiError,
                        tags: note.tags?.split(',') ?? const [],
                        onDelete: () => repo.deleteNote(note.id),
                        onEdit: () => _showEditNoteDialog(context, ref, note),
                        onRetry: note.aiStatus == AiNoteStatus.failed
                            ? () => _retryAiRefinement(ref, note)
                            : null,
                      );
                    },
                    childCount: notes.length,
                  ),
                ),
              ),
              loading: () => const SliverFillRemaining(
                child: Center(
                  child: CircularProgressIndicator(color: AppTheme.primary),
                ),
              ),
              error: (err, stack) => SliverFillRemaining(
                child: Center(child: Text('Error: $err')),
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 100)),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showAddNoteDialog(context, ref),
        shape: const CircleBorder(),
        child: const Icon(Icons.add, size: 32),
      ),
    );
  }

  void _showEditNoteDialog(BuildContext context, WidgetRef ref, Note note) {
    final titleController = TextEditingController(text: note.title);
    final contentController = TextEditingController(text: note.originalText);

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppTheme.surface,
        title:
            const Text('Edit Note', style: TextStyle(color: AppTheme.primary)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleController,
              decoration: const InputDecoration(
                hintText: 'Title',
                hintStyle: TextStyle(color: Colors.white24),
              ),
              style: const TextStyle(color: Colors.white),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: contentController,
              maxLines: 5,
              decoration: const InputDecoration(
                hintText: 'Type your messy thoughts...',
                hintStyle: TextStyle(color: Colors.white24),
              ),
              style: const TextStyle(color: Colors.white),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child:
                const Text('CANCEL', style: TextStyle(color: Colors.white38)),
          ),
          ElevatedButton(
            onPressed: () async {
              final titleText = titleController.text.trim();
              final content = contentController.text.trim();
              if (content.isEmpty) return;

              final requestedTitle = _resolvedTitle(titleText);
              Navigator.pop(context);

              final repo = ref.read(notesRepositoryProvider);
              final updatedNote = note.copyWith(
                title: requestedTitle,
                originalText: content,
                refinedText: const Value(null),
                aiStatus: AiNoteStatus.queued,
                aiError: const Value(null),
              );
              await repo.updateNote(updatedNote);

              unawaited(
                _runAiRefinement(
                  ref,
                  noteId: note.id,
                  content: content,
                  requestedTitle: requestedTitle,
                ),
              );
            },
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primary),
            child: const Text(
              'SAVE',
              style: TextStyle(
                color: Colors.black,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showAddNoteDialog(BuildContext context, WidgetRef ref) {
    final titleController = TextEditingController();
    final contentController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppTheme.surface,
        title: const Text(
          'New Refinement',
          style: TextStyle(color: AppTheme.primary),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleController,
              decoration: const InputDecoration(
                hintText: 'Title',
                hintStyle: TextStyle(color: Colors.white24),
              ),
              style: const TextStyle(color: Colors.white),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: contentController,
              maxLines: 5,
              decoration: const InputDecoration(
                hintText: 'Type your messy thoughts...',
                hintStyle: TextStyle(color: Colors.white24),
              ),
              style: const TextStyle(color: Colors.white),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                _CircleIconButton(
                  icon: Icons.camera_alt,
                  onTap: () {},
                ),
                const SizedBox(width: 8),
                _CircleIconButton(
                  icon: Icons.photo_library,
                  onTap: () {},
                ),
                const Spacer(),
                const Text(
                  'Optional: Add context',
                  style: TextStyle(color: Colors.white38, fontSize: 12),
                ),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child:
                const Text('CANCEL', style: TextStyle(color: Colors.white38)),
          ),
          ElevatedButton(
            onPressed: () async {
              final titleText = titleController.text.trim();
              final content = contentController.text.trim();
              if (content.isEmpty) return;

              final requestedTitle = _resolvedTitle(titleText);
              Navigator.pop(context);

              final repo = ref.read(notesRepositoryProvider);
              final id = await repo.addNote(
                requestedTitle,
                content,
                aiStatus: AiNoteStatus.queued,
              );

              unawaited(
                _runAiRefinement(
                  ref,
                  noteId: id,
                  content: content,
                  requestedTitle: requestedTitle,
                ),
              );
            },
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primary),
            child: const Text(
              'DONE',
              style: TextStyle(
                color: Colors.black,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

Future<void> _retryAiRefinement(WidgetRef ref, Note note) async {
  final repo = ref.read(notesRepositoryProvider);
  final currentNote = await repo.getNoteById(note.id);
  if (currentNote == null) return;

  await repo.updateNote(
    currentNote.copyWith(
      refinedText: const Value(null),
      aiStatus: AiNoteStatus.queued,
      aiError: const Value(null),
    ),
  );

  await _runAiRefinement(
    ref,
    noteId: note.id,
    content: currentNote.originalText,
    requestedTitle: currentNote.title,
  );
}

Future<void> _runAiRefinement(
  WidgetRef ref, {
  required int noteId,
  required String content,
  required String requestedTitle,
}) async {
  final repo = ref.read(notesRepositoryProvider);
  final ai = ref.read(aiOrchestratorProvider);

  final queuedNote = await repo.getNoteById(noteId);
  if (queuedNote == null) {
    return;
  }

  await repo.updateNote(
    queuedNote.copyWith(
      aiStatus: AiNoteStatus.processing,
      aiError: const Value(null),
    ),
  );

  final aiResult = await ai.processNote(content);
  final latestNote = await repo.getNoteById(noteId);
  if (latestNote == null) {
    return;
  }

  if (aiResult.isSuccess) {
    await repo.updateNote(
      latestNote.copyWith(
        title: _shouldAdoptAiTitle(requestedTitle, aiResult)
            ? aiResult.title!
            : requestedTitle,
        refinedText: Value(aiResult.cleaned),
        aiStatus: AiNoteStatus.succeeded,
        aiError: const Value(null),
      ),
    );
    return;
  }

  await repo.updateNote(
    latestNote.copyWith(
      title: requestedTitle,
      refinedText: const Value(null),
      aiStatus: AiNoteStatus.failed,
      aiError: Value(aiResult.error ?? 'AI refinement failed.'),
    ),
  );
}

String _resolvedTitle(String titleText) {
  return titleText.isEmpty ? _defaultNewNoteTitle : titleText;
}

bool _shouldAdoptAiTitle(String requestedTitle, AiProcessResult result) {
  return (requestedTitle.isEmpty || requestedTitle == _defaultNewNoteTitle) &&
      result.title != null &&
      result.title!.isNotEmpty;
}

String _normalizedStatus(String status) {
  return AiNoteStatus.isValid(status) ? status : AiNoteStatus.queued;
}

class _CircleIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const _CircleIconButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: AppTheme.surface,
        shape: BoxShape.circle,
        border: Border.all(color: AppTheme.border),
      ),
      child: IconButton(
        icon: Icon(icon, size: 20),
        onPressed: onTap,
        padding: EdgeInsets.zero,
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final bool isActive;
  final VoidCallback onTap;

  const _FilterChip({
    required this.label,
    this.isActive = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(right: 12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          decoration: BoxDecoration(
            color: isActive ? AppTheme.primary : AppTheme.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isActive ? AppTheme.primary : AppTheme.border,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: isActive ? Colors.black : Colors.white38,
              fontSize: 13,
              fontWeight: isActive ? FontWeight.bold : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}
