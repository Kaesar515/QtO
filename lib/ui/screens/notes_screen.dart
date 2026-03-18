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

// --- Providers ---

final activeNotesProvider = StreamProvider((ref) {
  return ref.watch(notesRepositoryProvider).watchActiveNotes();
});

final labelsProvider = StreamProvider((ref) {
  return ref.watch(notesRepositoryProvider).watchLabels();
});

/// Derived provider: filters activeNotes by search query and selected label.
final filteredNotesProvider = Provider<AsyncValue<List<Note>>>((ref) {
  final notesAsync = ref.watch(activeNotesProvider);
  final query = ref.watch(searchQueryProvider).toLowerCase().trim();
  final label = ref.watch(selectedLabelProvider);

  return notesAsync.whenData((notes) {
    var filtered = notes;

    // Filter by search query
    if (query.isNotEmpty) {
      filtered = filtered.where((n) {
        final title = n.title.toLowerCase();
        final original = n.originalText.toLowerCase();
        final refined = (n.refinedText ?? '').toLowerCase();
        return title.contains(query) ||
            original.contains(query) ||
            refined.contains(query);
      }).toList();
    }

    // Filter by label
    if (label != null) {
      filtered = filtered.where((n) {
        final tags = n.tags?.split(',').map((t) => t.trim()).toList() ?? [];
        return tags.contains(label);
      }).toList();
    }

    return filtered;
  });
});

const _defaultNewNoteTitle = 'New Note';

class NotesScreen extends ConsumerStatefulWidget {
  const NotesScreen({super.key});

  @override
  ConsumerState<NotesScreen> createState() => _NotesScreenState();
}

class _NotesScreenState extends ConsumerState<NotesScreen> {
  final _searchController = TextEditingController();
  bool _searchExpanded = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final notesAsync = ref.watch(filteredNotesProvider);
    final labelsAsync = ref.watch(labelsProvider);
    final repo = ref.watch(notesRepositoryProvider);
    final selectedLabel = ref.watch(selectedLabelProvider);

    return Scaffold(
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            // --- Header ---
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
                        _CircleIconButton(
                          icon: _searchExpanded ? Icons.close : Icons.search,
                          onTap: () {
                            setState(() {
                              _searchExpanded = !_searchExpanded;
                              if (!_searchExpanded) {
                                _searchController.clear();
                                ref.read(searchQueryProvider.notifier).state = '';
                              }
                            });
                          },
                        ),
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

            // --- Search Bar (expandable) ---
            if (_searchExpanded)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24.0),
                  child: Builder(
                    builder: (context) {
                      final theme = Theme.of(context);
                      final isDark = theme.brightness == Brightness.dark;
                      return Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        decoration: BoxDecoration(
                          color: isDark
                              ? AppTheme.surface.withValues(alpha: 0.5)
                              : Colors.white.withValues(alpha: 0.8),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: isDark
                                ? AppTheme.border
                                : Colors.black.withValues(alpha: 0.08),
                          ),
                        ),
                        child: TextField(
                          controller: _searchController,
                          autofocus: true,
                          decoration: InputDecoration(
                            hintText: 'Search your refined thoughts...',
                            hintStyle: TextStyle(
                              color: theme.colorScheme.onSurface
                                  .withValues(alpha: 0.3),
                              fontSize: 14,
                            ),
                            border: InputBorder.none,
                            icon: Icon(Icons.search,
                                color: theme.colorScheme.onSurface
                                    .withValues(alpha: 0.3)),
                          ),
                          style: TextStyle(
                              color: theme.colorScheme.onSurface),
                          onChanged: (value) {
                            ref.read(searchQueryProvider.notifier).state =
                                value;
                          },
                        ),
                      );
                    },
                  ),
                ),
              ),

            // --- Filter Chips (dynamic from labels) ---
            SliverToBoxAdapter(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                child: Row(
                  children: [
                    _FilterChip(
                      label: 'All Notes',
                      isActive: selectedLabel == null,
                      onTap: () {
                        ref.read(selectedLabelProvider.notifier).state = null;
                      },
                    ),
                    ...labelsAsync.when(
                      data: (labels) => labels.map(
                        (label) => _FilterChip(
                          label: label,
                          isActive: selectedLabel == label,
                          onTap: () {
                            final current =
                                ref.read(selectedLabelProvider);
                            ref.read(selectedLabelProvider.notifier).state =
                                current == label ? null : label;
                          },
                        ),
                      ),
                      loading: () => const [],
                      error: (_, __) => const [],
                    ),
                  ],
                ),
              ),
            ),

            // --- Notes List with Swipe Gestures ---
            notesAsync.when(
              data: (notes) {
                if (notes.isEmpty) {
                  return SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.all(48.0),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.note_alt_outlined,
                                size: 64,
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurface
                                    .withValues(alpha: 0.2)),
                            const SizedBox(height: 16),
                            Text(
                              'No notes yet',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurface
                                    .withValues(alpha: 0.3),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Tap + to capture your first thought',
                              style: TextStyle(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurface
                                    .withValues(alpha: 0.3),
                                fontSize: 14,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }

                return SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  sliver: SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        final note = notes[index];
                        return _buildSwipeableNoteCard(context, ref, note);
                      },
                      childCount: notes.length,
                    ),
                  ),
                );
              },
              loading: () => const SliverFillRemaining(
                child: Center(
                  child:
                      CircularProgressIndicator(color: AppTheme.primary),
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

  // --- Swipeable Note Card (3C) ---
  Widget _buildSwipeableNoteCard(
      BuildContext context, WidgetRef ref, Note note) {
    final repo = ref.read(notesRepositoryProvider);

    return Dismissible(
      key: ValueKey('note_${note.id}'),
      // Swipe left = delete
      background: Container(
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.only(left: 24),
        margin: const EdgeInsets.only(bottom: 16),
        decoration: BoxDecoration(
          color: AppTheme.primary.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(24),
        ),
        child: Icon(
          note.isPinned ? Icons.push_pin : Icons.push_pin_outlined,
          color: AppTheme.primary,
        ),
      ),
      secondaryBackground: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 24),
        margin: const EdgeInsets.only(bottom: 16),
        decoration: BoxDecoration(
          color: Colors.redAccent.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(24),
        ),
        child: const Icon(Icons.delete, color: Colors.redAccent),
      ),
      confirmDismiss: (direction) async {
        if (direction == DismissDirection.startToEnd) {
          // Pin/Unpin — don't actually dismiss
          await repo.togglePin(note.id);
          return false;
        } else {
          // Delete — confirm via snackbar with undo
          return true;
        }
      },
      onDismissed: (direction) {
        repo.deleteNote(note.id);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Note "${note.title}" deleted'),
            behavior: SnackBarBehavior.floating,
            action: SnackBarAction(
              label: 'UNDO',
              textColor: AppTheme.primary,
              onPressed: () {
                // Re-insert the note
                repo.addNote(
                  note.title,
                  note.originalText,
                  refinedText: note.refinedText,
                  tags: note.tags,
                  aiStatus: note.aiStatus,
                  aiError: note.aiError,
                );
              },
            ),
          ),
        );
      },
      child: NoteCard(
        title: note.title,
        content: note.refinedText ?? note.originalText,
        originalContent: note.originalText,
        time: _formatRelativeTime(note.updatedAt),
        aiStatus: _normalizedStatus(note.aiStatus),
        aiError: note.aiError,
        tags: note.tags?.split(',') ?? const [],
        isPinned: note.isPinned,
        onEdit: () => _showEditNoteDialog(context, ref, note),
        onPin: () => repo.togglePin(note.id),
        onArchive: () {
          repo.toggleArchive(note.id);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text('Note archived'),
              behavior: SnackBarBehavior.floating,
              action: SnackBarAction(
                label: 'UNDO',
                textColor: AppTheme.primary,
                onPressed: () => repo.toggleArchive(note.id),
              ),
            ),
          );
        },
        onDuplicate: () => repo.duplicateNote(note.id),
        onDelete: () {
          repo.deleteNote(note.id);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Note "${note.title}" deleted'),
              behavior: SnackBarBehavior.floating,
              action: SnackBarAction(
                label: 'UNDO',
                textColor: AppTheme.primary,
                onPressed: () {
                  repo.addNote(
                    note.title,
                    note.originalText,
                    refinedText: note.refinedText,
                    tags: note.tags,
                    aiStatus: note.aiStatus,
                    aiError: note.aiError,
                  );
                },
              ),
            ),
          );
        },
        onRetry: note.aiStatus == AiNoteStatus.failed
            ? () => _retryAiRefinement(ref, note)
            : null,
      ),
    );
  }

  // --- Dialogs ---

  void _showEditNoteDialog(BuildContext context, WidgetRef ref, Note note) {
    final titleController = TextEditingController(text: note.title);
    final contentController = TextEditingController(text: note.originalText);

    showDialog(
      context: context,
      builder: (context) {
        final theme = Theme.of(context);
        return AlertDialog(
          backgroundColor: theme.colorScheme.surface,
          title: const Text('Edit Note',
              style: TextStyle(color: AppTheme.primary)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleController,
                decoration: InputDecoration(
                  hintText: 'Title',
                  hintStyle: TextStyle(
                      color: theme.colorScheme.onSurface
                          .withValues(alpha: 0.3)),
                ),
                style: TextStyle(color: theme.colorScheme.onSurface),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: contentController,
                maxLines: 5,
                decoration: InputDecoration(
                  hintText: 'Type your messy thoughts...',
                  hintStyle: TextStyle(
                      color: theme.colorScheme.onSurface
                          .withValues(alpha: 0.3)),
                ),
                style: TextStyle(color: theme.colorScheme.onSurface),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('CANCEL',
                  style: TextStyle(
                      color: theme.colorScheme.onSurface
                          .withValues(alpha: 0.4))),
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
              style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primary),
              child: const Text(
                'SAVE',
                style: TextStyle(
                  color: Colors.black,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  void _showAddNoteDialog(BuildContext context, WidgetRef ref) {
    final titleController = TextEditingController();
    final contentController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) {
        final theme = Theme.of(context);
        return AlertDialog(
          backgroundColor: theme.colorScheme.surface,
          title: const Text(
            'New Refinement',
            style: TextStyle(color: AppTheme.primary),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleController,
                decoration: InputDecoration(
                  hintText: 'Title',
                  hintStyle: TextStyle(
                      color: theme.colorScheme.onSurface
                          .withValues(alpha: 0.3)),
                ),
                style: TextStyle(color: theme.colorScheme.onSurface),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: contentController,
                maxLines: 5,
                decoration: InputDecoration(
                  hintText: 'Type your messy thoughts...',
                  hintStyle: TextStyle(
                      color: theme.colorScheme.onSurface
                          .withValues(alpha: 0.3)),
                ),
                style: TextStyle(color: theme.colorScheme.onSurface),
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
                  Text(
                    'Optional: Add context',
                    style: TextStyle(
                        color: theme.colorScheme.onSurface
                            .withValues(alpha: 0.4),
                        fontSize: 12),
                  ),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('CANCEL',
                  style: TextStyle(
                      color: theme.colorScheme.onSurface
                          .withValues(alpha: 0.4))),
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
              style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primary),
              child: const Text(
                'DONE',
                style: TextStyle(
                  color: Colors.black,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  // --- Helpers ---

  String _formatRelativeTime(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return '${dt.day}/${dt.month}/${dt.year}';
  }
}

// --- Top-level helper functions for AI ---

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
  if (queuedNote == null) return;

  await repo.updateNote(
    queuedNote.copyWith(
      aiStatus: AiNoteStatus.processing,
      aiError: const Value(null),
    ),
  );

  final aiResult = await ai.processNote(content);
  final latestNote = await repo.getNoteById(noteId);
  if (latestNote == null) return;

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

// --- Reusable Widgets ---

class _CircleIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const _CircleIconButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: isDark ? AppTheme.surface : Colors.white,
        shape: BoxShape.circle,
        border: Border.all(
          color: isDark
              ? AppTheme.border
              : Colors.black.withValues(alpha: 0.1),
        ),
      ),
      child: IconButton(
        icon: Icon(icon,
            size: 20,
            color: theme.colorScheme.onSurface.withValues(alpha: 0.6)),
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
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Container(
      margin: const EdgeInsets.only(right: 12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding:
              const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          decoration: BoxDecoration(
            color: isActive
                ? AppTheme.primary
                : (isDark ? AppTheme.surface : Colors.white),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isActive
                  ? AppTheme.primary
                  : (isDark
                      ? AppTheme.border
                      : Colors.black.withValues(alpha: 0.1)),
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: isActive
                  ? Colors.black
                  : theme.colorScheme.onSurface.withValues(alpha: 0.5),
              fontSize: 13,
              fontWeight: isActive ? FontWeight.bold : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}
