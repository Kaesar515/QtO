import 'dart:async';

import 'package:drift/drift.dart' hide Column;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:mind_flow/ai/ai_note_status.dart';
import 'package:mind_flow/ai/application/ai_note_processor.dart';
import 'package:mind_flow/database/ai_repository.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/notes_repository.dart';
import 'package:mind_flow/theme/app_theme.dart';
import 'package:mind_flow/ui/widgets/ai_note_review_sheet.dart';
import 'package:mind_flow/ui/widgets/note_card.dart';

final activeNotesProvider = StreamProvider((ref) {
  return ref.watch(notesRepositoryProvider).watchActiveNotes();
});
final pendingSuggestionCountsProvider = StreamProvider((ref) {
  return ref.watch(aiRepositoryProvider).watchPendingSuggestionCountsByNote();
});

const _defaultNewNoteTitle = 'New Note';
const _logoAsset = 'assets/logo/resolve_logo_transparent.svg';

enum _NotesViewMode { grid, list }

enum _NotesSortMode { modified, created, manual }

extension _NotesSortModeLabel on _NotesSortMode {
  String get label {
    switch (this) {
      case _NotesSortMode.created:
        return 'Date created';
      case _NotesSortMode.modified:
        return 'Date modified';
      case _NotesSortMode.manual:
        return 'Custom order';
    }
  }
}

class NotesScreen extends ConsumerStatefulWidget {
  const NotesScreen({super.key});

  @override
  ConsumerState<NotesScreen> createState() => _NotesScreenState();
}

class _NotesScreenState extends ConsumerState<NotesScreen> {
  final _searchController = TextEditingController();

  _NotesViewMode _viewMode = _NotesViewMode.grid;
  _NotesSortMode _sortMode = _NotesSortMode.modified;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final notesAsync = ref.watch(activeNotesProvider);
    final suggestionCountsAsync = ref.watch(pendingSuggestionCountsProvider);
    final query = ref.watch(searchQueryProvider);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                child: _buildTopBar(context),
              ),
            ),
            notesAsync.when(
              data: (notes) {
                final suggestionCounts = suggestionCountsAsync.asData?.value ?? const <int, int>{};
                final visibleNotes = _filterNotes(notes, query);
                final orderedNotes = _sortNotes(visibleNotes);
                final pinnedNotes =
                    orderedNotes.where((note) => note.isPinned).toList();
                final regularNotes =
                    orderedNotes.where((note) => !note.isPinned).toList();

                if (visibleNotes.isEmpty) {
                  return SliverFillRemaining(
                    hasScrollBody: false,
                    child: _EmptyNotesState(
                      query: query,
                      onCreate: () => _showAddNoteDialog(context, ref),
                    ),
                  );
                }

                return SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 110),
                    child: Column(
                      children: [
                        if (pinnedNotes.isNotEmpty)
                          _buildNoteSection(
                            context: context,
                            allActiveNotes: notes,
                            sectionNotes: pinnedNotes,
                            pendingSuggestionCounts: suggestionCounts,
                          ),
                        if (pinnedNotes.isNotEmpty && regularNotes.isNotEmpty)
                          const _PinnedDivider(),
                        if (regularNotes.isNotEmpty)
                          _buildNoteSection(
                            context: context,
                            allActiveNotes: notes,
                            sectionNotes: regularNotes,
                            pendingSuggestionCounts: suggestionCounts,
                          ),
                      ],
                    ),
                  ),
                );
              },
              loading: () => const SliverFillRemaining(
                child: Center(
                  child: CircularProgressIndicator(color: AppTheme.primary),
                ),
              ),
              error: (err, _) => SliverFillRemaining(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text('Error loading notes: $err'),
                  ),
                ),
              ),
            ),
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

  Widget _buildTopBar(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final borderColor = isDark
        ? AppTheme.border.withValues(alpha: 0.95)
        : Colors.black.withValues(alpha: 0.08);
    final shellColor =
        isDark ? const Color(0xFF090C14) : Colors.white.withValues(alpha: 0.96);

    return Row(
      children: [
        SizedBox(
          width: 58,
          height: 58,
          child: SvgPicture.asset(
            _logoAsset,
            fit: BoxFit.contain,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Container(
            height: 56,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: shellColor,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: borderColor),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.search_rounded,
                  size: 20,
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.36),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    decoration: InputDecoration(
                      hintText: 'Search MindFlow',
                      hintStyle: TextStyle(
                        color:
                            theme.colorScheme.onSurface.withValues(alpha: 0.34),
                        fontSize: 16,
                      ),
                      border: InputBorder.none,
                    ),
                    style: TextStyle(
                      color: theme.colorScheme.onSurface,
                      fontSize: 16,
                    ),
                    onChanged: (value) {
                      ref.read(searchQueryProvider.notifier).state = value;
                    },
                  ),
                ),
                _ToolbarIconButton(
                  icon: _viewMode == _NotesViewMode.grid
                      ? Icons.grid_view_rounded
                      : Icons.view_agenda_rounded,
                  onTap: () {
                    setState(() {
                      _viewMode = _viewMode == _NotesViewMode.grid
                          ? _NotesViewMode.list
                          : _NotesViewMode.grid;
                    });
                  },
                ),
                const SizedBox(width: 2),
                _ToolbarIconButton(
                  icon: Icons.sort_rounded,
                  isHighlighted: _sortMode == _NotesSortMode.manual,
                  onTap: () => _showSortSheet(context),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 8),
        Builder(
          builder: (context) {
            return _ToolbarIconButton(
              icon: Icons.menu_rounded,
              buttonSize: 46,
              iconSize: 26,
              onTap: () => Scaffold.of(context).openDrawer(),
            );
          },
        ),
      ],
    );
  }

  Widget _buildNoteSection({
    required BuildContext context,
    required List<Note> allActiveNotes,
    required List<Note> sectionNotes,
    required Map<int, int> pendingSuggestionCounts,
  }) {
    if (_viewMode == _NotesViewMode.list) {
      return Column(
        children: [
          for (final note in sectionNotes) ...[
            NoteCard(
              title: note.title,
              content: note.refinedText ?? note.originalText,
              originalContent: note.originalText,
              isPinned: note.isPinned,
              viewMode: NoteCardViewMode.list,
              onTap: () => _showEditNoteDialog(context, ref, note),
              onLongPress: () =>
                  _showNoteActionsSheet(
                    context,
                    note,
                    allActiveNotes,
                    pendingSuggestionCounts[note.id] ?? 0,
                  ),
              onCopy: () => _copyNote(note),
              onDelete: () => _deleteNote(context, note),
              onSend: () => _sendNote(note),
              onPin: () => _togglePin(note.id),
              onReviewAi: () => _showAiReviewSheet(context, note),
              onAiStatusTap: () => _handleAiStatusTap(context, note),
              aiStatus: note.aiStatus,
              aiError: note.aiError,
              pendingSuggestionCount: pendingSuggestionCounts[note.id] ?? 0,
              hasAiFailure: note.aiStatus == AiNoteStatus.failed,
            ),
            if (note != sectionNotes.last) const SizedBox(height: 10),
          ],
        ],
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final columns = width >= 860 ? 3 : 2;
        const gap = 12.0;
        final itemWidth = (width - (gap * (columns - 1))) / columns;
        final childAspectRatio = itemWidth / 228;

        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: sectionNotes.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            crossAxisSpacing: gap,
            mainAxisSpacing: gap,
            childAspectRatio: childAspectRatio,
          ),
          itemBuilder: (context, index) {
            final note = sectionNotes[index];
            return NoteCard(
              title: note.title,
              content: note.refinedText ?? note.originalText,
              originalContent: note.originalText,
              isPinned: note.isPinned,
              viewMode: NoteCardViewMode.grid,
              onTap: () => _showEditNoteDialog(context, ref, note),
              onLongPress: () =>
                  _showNoteActionsSheet(
                    context,
                    note,
                    allActiveNotes,
                    pendingSuggestionCounts[note.id] ?? 0,
                  ),
              onCopy: () => _copyNote(note),
              onDelete: () => _deleteNote(context, note),
              onSend: () => _sendNote(note),
              onPin: () => _togglePin(note.id),
              onReviewAi: () => _showAiReviewSheet(context, note),
              onAiStatusTap: () => _handleAiStatusTap(context, note),
              aiStatus: note.aiStatus,
              aiError: note.aiError,
              pendingSuggestionCount: pendingSuggestionCounts[note.id] ?? 0,
              hasAiFailure: note.aiStatus == AiNoteStatus.failed,
            );
          },
        );
      },
    );
  }

  List<Note> _filterNotes(List<Note> notes, String rawQuery) {
    final query = rawQuery.toLowerCase().trim();
    if (query.isEmpty) return notes;

    return notes.where((note) {
      final title = note.title.toLowerCase();
      final original = note.originalText.toLowerCase();
      final refined = (note.refinedText ?? '').toLowerCase();
      return title.contains(query) ||
          original.contains(query) ||
          refined.contains(query);
    }).toList();
  }

  List<Note> _sortNotes(List<Note> visibleNotes) {
    final sorted = [...visibleNotes];

    switch (_sortMode) {
      case _NotesSortMode.created:
        sorted.sort((a, b) => b.createdAt.compareTo(a.createdAt));
        break;
      case _NotesSortMode.modified:
        sorted.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
        break;
      case _NotesSortMode.manual:
        sorted.sort((a, b) => a.manualOrder.compareTo(b.manualOrder));
        break;
    }

    return sorted;
  }

  Future<void> _showSortSheet(BuildContext context) async {
    final selected = await showModalBottomSheet<_NotesSortMode>(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 18),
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
                const SizedBox(height: 12),
                for (final mode in _NotesSortMode.values)
                  ListTile(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                    leading: Icon(
                      _sortIcon(mode),
                      color: mode == _sortMode
                          ? AppTheme.primary
                          : Theme.of(context)
                              .colorScheme
                              .onSurface
                              .withValues(alpha: 0.7),
                    ),
                    title: Text(mode.label),
                    trailing: mode == _sortMode
                        ? const Icon(Icons.check_rounded,
                            color: AppTheme.primary)
                        : null,
                    onTap: () => Navigator.pop(context, mode),
                  ),
              ],
            ),
          ),
        );
      },
    );

    if (selected == null || !mounted) return;

    setState(() {
      _sortMode = selected;
    });
  }

  Future<void> _showNoteActionsSheet(
    BuildContext context,
    Note note,
    List<Note> allActiveNotes,
    int pendingSuggestionCount,
  ) async {
    HapticFeedback.mediumImpact();

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetContext) {
        final sectionNotes = _sortNotes(
          allActiveNotes
              .where((item) => item.isPinned == note.isPinned)
              .toList(),
        );

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Theme.of(sheetContext)
                        .colorScheme
                        .onSurface
                        .withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  note.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(sheetContext).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 10),
                _NoteActionTile(
                  icon: Icons.edit_outlined,
                  label: 'Open note',
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _showEditNoteDialog(context, ref, note);
                  },
                ),
                _NoteActionTile(
                  icon:
                      note.isPinned ? Icons.push_pin : Icons.push_pin_outlined,
                  label: note.isPinned ? 'Unpin note' : 'Pin note',
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _togglePin(note.id);
                  },
                ),
                _NoteActionTile(
                  icon: Icons.auto_awesome_rounded,
                  label: pendingSuggestionCount > 0
                      ? 'Review AI suggestions'
                      : 'Review AI state',
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _showAiReviewSheet(context, note);
                  },
                ),
                _NoteActionTile(
                  icon: Icons.copy_outlined,
                  label: 'Duplicate note',
                  onTap: () {
                    Navigator.pop(sheetContext);
                    ref.read(notesRepositoryProvider).duplicateNote(note.id);
                    _showSnack('Note duplicated.');
                  },
                ),
                _NoteActionTile(
                  icon: Icons.archive_outlined,
                  label: 'Archive note',
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _archiveNote(note.id);
                  },
                ),
                if (note.aiStatus == AiNoteStatus.failed)
                  _NoteActionTile(
                    icon: Icons.refresh_rounded,
                    label: 'Retry AI refinement',
                    onTap: () {
                      Navigator.pop(sheetContext);
                      _queueAiProcessing(note.id);
                    },
                  ),
                if (_sortMode == _NotesSortMode.manual) ...[
                  _NoteActionTile(
                    icon: Icons.vertical_align_top_rounded,
                    label: 'Move to top',
                    onTap: () {
                      Navigator.pop(sheetContext);
                      _moveNoteInManualOrder(
                        note: note,
                        allActiveNotes: allActiveNotes,
                        sectionNotes: sectionNotes,
                        moveToTop: true,
                      );
                    },
                  ),
                  _NoteActionTile(
                    icon: Icons.vertical_align_bottom_rounded,
                    label: 'Move to bottom',
                    onTap: () {
                      Navigator.pop(sheetContext);
                      _moveNoteInManualOrder(
                        note: note,
                        allActiveNotes: allActiveNotes,
                        sectionNotes: sectionNotes,
                        moveToTop: false,
                      );
                    },
                  ),
                ],
                _NoteActionTile(
                  icon: Icons.delete_outline_rounded,
                  label: 'Delete note',
                  destructive: true,
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _deleteNote(context, note);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _moveNoteInManualOrder({
    required Note note,
    required List<Note> allActiveNotes,
    required List<Note> sectionNotes,
    required bool moveToTop,
  }) async {
    final visibleIds = sectionNotes.map((item) => item.id).toSet();
    final updatedSection = sectionNotes.map((item) => item.id).toList();

    updatedSection.remove(note.id);
    if (moveToTop) {
      updatedSection.insert(0, note.id);
    } else {
      updatedSection.add(note.id);
    }

    final currentOrder = _sortNotes(allActiveNotes)
        .map((item) => item.id)
        .toList();
    final rebuiltOrder = <int>[];
    var inserted = false;

    for (final id in currentOrder) {
      if (visibleIds.contains(id)) {
        if (!inserted) {
          rebuiltOrder.addAll(updatedSection);
          inserted = true;
        }
      } else {
        rebuiltOrder.add(id);
      }
    }

    if (!inserted) {
      rebuiltOrder.addAll(updatedSection);
    }

    await ref.read(notesRepositoryProvider).replaceManualOrder(rebuiltOrder);

    _showSnack(
      moveToTop ? 'Note moved to the top.' : 'Note moved to the bottom.',
    );
  }

  Future<void> _copyNote(Note note) async {
    await Clipboard.setData(
      ClipboardData(
        text: '${note.title}\n\n${note.refinedText ?? note.originalText}',
      ),
    );
    _showSnack('Note copied to clipboard.');
  }

  void _sendNote(Note _) {
    _showSnack('Send flow will be attached when the share backend is ready.');
  }

  void _togglePin(int id) {
    ref.read(notesRepositoryProvider).togglePin(id);
  }

  void _archiveNote(int id) {
    ref.read(notesRepositoryProvider).toggleArchive(id);
    _showSnack('Note archived.');
  }

  void _deleteNote(BuildContext context, Note note) {
    final repo = ref.read(notesRepositoryProvider);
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
              aiRevision: note.aiRevision,
              aiPrimaryKind: note.aiPrimaryKind,
              aiPrimaryCategory: note.aiPrimaryCategory,
              aiConfidence: note.aiConfidence,
              aiIntentClass: note.aiIntentClass,
              aiDecisionReason: note.aiDecisionReason,
              lastAiProcessedAt: note.lastAiProcessedAt,
              manualOrder: note.manualOrder,
              isPinned: note.isPinned,
              isArchived: note.isArchived,
              createdAt: note.createdAt,
              updatedAt: note.updatedAt,
            );
          },
        ),
      ),
    );
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _showEditNoteDialog(BuildContext context, WidgetRef ref, Note note) {
    final titleController = TextEditingController(text: note.title);
    final contentController = TextEditingController(text: note.originalText);

    showDialog(
      context: context,
      builder: (context) {
        final theme = Theme.of(context);
        return AlertDialog(
          backgroundColor: theme.colorScheme.surface,
          title: const Text(
            'Edit Note',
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
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.3),
                  ),
                ),
                style: TextStyle(color: theme.colorScheme.onSurface),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: contentController,
                maxLines: 5,
                decoration: InputDecoration(
                  hintText: 'Type your note...',
                  hintStyle: TextStyle(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.3),
                  ),
                ),
                style: TextStyle(color: theme.colorScheme.onSurface),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(
                'CANCEL',
                style: TextStyle(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.4),
                ),
              ),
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
                  aiIntentClass: const Value(null),
                  aiDecisionReason: const Value(null),
                );
                await repo.updateNote(updatedNote);

                unawaited(
                  ref.read(aiNoteProcessorProvider).queueAndProcess(note.id),
                );
              },
              style:
                  ElevatedButton.styleFrom(backgroundColor: AppTheme.primary),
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
            'New Note',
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
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.3),
                  ),
                ),
                style: TextStyle(color: theme.colorScheme.onSurface),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: contentController,
                maxLines: 5,
                decoration: InputDecoration(
                  hintText: 'Write your note...',
                  hintStyle: TextStyle(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.3),
                  ),
                ),
                style: TextStyle(color: theme.colorScheme.onSurface),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  _ToolbarIconButton(
                    icon: Icons.camera_alt_outlined,
                    onTap: () {},
                  ),
                  const SizedBox(width: 8),
                  _ToolbarIconButton(
                    icon: Icons.photo_library_outlined,
                    onTap: () {},
                  ),
                  const Spacer(),
                  Text(
                    'Optional attachments later',
                    style: TextStyle(
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.4),
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(
                'CANCEL',
                style: TextStyle(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.4),
                ),
              ),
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
                  ref.read(aiNoteProcessorProvider).queueAndProcess(id),
                );
              },
              style:
                  ElevatedButton.styleFrom(backgroundColor: AppTheme.primary),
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

  IconData _sortIcon(_NotesSortMode mode) {
    switch (mode) {
      case _NotesSortMode.modified:
        return Icons.schedule_rounded;
      case _NotesSortMode.created:
        return Icons.event_available_rounded;
      case _NotesSortMode.manual:
        return Icons.swap_vert_rounded;
    }
  }

  Future<void> _showAiReviewSheet(BuildContext context, Note note) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (context) => FractionallySizedBox(
        heightFactor: 0.92,
        child: AiNoteReviewSheet(note: note),
      ),
    );
  }

  Future<void> _handleAiStatusTap(BuildContext context, Note note) async {
    switch (note.aiStatus) {
      case AiNoteStatus.failed:
        await _showAiFailureSheet(context, note);
        return;
      case AiNoteStatus.queued:
      case AiNoteStatus.processing:
      case AiNoteStatus.retrying:
        _showSnack(
          note.aiError?.trim().isNotEmpty == true
              ? note.aiError!.trim()
              : 'AI is still working on this note.',
        );
        return;
      case AiNoteStatus.succeeded:
        if ((note.refinedText ?? '').trim().isNotEmpty &&
            note.refinedText!.trim() != note.originalText.trim()) {
          _showSnack('Green icon means AI refinement is ready. Tap it to switch view.');
        } else if (note.aiDecisionReason?.trim().isNotEmpty == true) {
          _showSnack(note.aiDecisionReason!.trim());
        } else {
          _showSnack('AI finished this note and kept it close to the original.');
        }
        return;
      default:
        return;
    }
  }

  Future<void> _showAiFailureSheet(BuildContext context, Note note) async {
    final theme = Theme.of(context);
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: theme.colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (context) {
        final message = note.aiError?.trim().isNotEmpty == true
            ? note.aiError!.trim()
            : 'AI could not finish this note.';
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 44,
                    height: 4,
                    decoration: BoxDecoration(
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    const Icon(
                      Icons.error_outline_rounded,
                      color: Colors.redAccent,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'AI needs another try',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  message,
                  style: theme.textTheme.bodyMedium?.copyWith(height: 1.45),
                ),
                const SizedBox(height: 18),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.redAccent.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: Colors.redAccent.withValues(alpha: 0.18),
                    ),
                  ),
                  child: Text(
                    'If the note is very short, very mixed, or missing a clear command, try rewriting it more directly.',
                    style: theme.textTheme.bodySmall?.copyWith(height: 1.45),
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Close'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () {
                          Navigator.pop(context);
                          _queueAiProcessing(note.id);
                          _showSnack('Retrying AI for "${note.title}".');
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.primary,
                          foregroundColor: Colors.black,
                        ),
                        child: const Text('Retry AI'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _queueAiProcessing(int noteId) {
    unawaited(ref.read(aiNoteProcessorProvider).queueAndProcess(noteId));
  }
}

String _resolvedTitle(String titleText) {
  return titleText.isEmpty ? _defaultNewNoteTitle : titleText;
}

class _ToolbarIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final bool isHighlighted;
  final double buttonSize;
  final double iconSize;

  const _ToolbarIconButton({
    required this.icon,
    required this.onTap,
    this.isHighlighted = false,
    this.buttonSize = 40,
    this.iconSize = 20,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        width: buttonSize,
        height: buttonSize,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          color: isHighlighted
              ? AppTheme.primary.withValues(alpha: 0.14)
              : Colors.transparent,
        ),
        child: Icon(
          icon,
          size: iconSize,
          color: isHighlighted
              ? AppTheme.primary
              : theme.colorScheme.onSurface
                  .withValues(alpha: isDark ? 0.65 : 0.6),
        ),
      ),
    );
  }
}

class _PinnedDivider extends StatelessWidget {
  const _PinnedDivider();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 18),
      child: Center(
        child: Container(
          width: 56,
          height: 1,
          color:
              Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.18),
        ),
      ),
    );
  }
}

class _NoteActionTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool destructive;

  const _NoteActionTile({
    required this.icon,
    required this.label,
    required this.onTap,
    this.destructive = false,
  });

  @override
  Widget build(BuildContext context) {
    final color = destructive
        ? Colors.redAccent
        : Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.82);

    return ListTile(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      leading: Icon(icon, color: color),
      title: Text(label, style: TextStyle(color: color)),
      onTap: onTap,
    );
  }
}

class _EmptyNotesState extends StatelessWidget {
  final String query;
  final VoidCallback onCreate;

  const _EmptyNotesState({
    required this.query,
    required this.onCreate,
  });

  @override
  Widget build(BuildContext context) {
    final hasQuery = query.trim().isNotEmpty;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              hasQuery
                  ? Icons.search_off_rounded
                  : Icons.sticky_note_2_outlined,
              size: 58,
              color: Theme.of(context)
                  .colorScheme
                  .onSurface
                  .withValues(alpha: 0.22),
            ),
            const SizedBox(height: 14),
            Text(
              hasQuery ? 'No notes match this search' : 'No notes yet',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: Theme.of(context)
                        .colorScheme
                        .onSurface
                        .withValues(alpha: 0.82),
                  ),
            ),
            const SizedBox(height: 8),
            Text(
              hasQuery
                  ? 'Try a different title or keyword.'
                  : 'Tap + to capture your first note.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                color: Theme.of(context)
                    .colorScheme
                    .onSurface
                    .withValues(alpha: 0.52),
              ),
            ),
            if (!hasQuery) ...[
              const SizedBox(height: 20),
              FilledButton(
                onPressed: onCreate,
                style: FilledButton.styleFrom(
                  backgroundColor: AppTheme.primary,
                  foregroundColor: Colors.black,
                ),
                child: const Text('Create note'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
