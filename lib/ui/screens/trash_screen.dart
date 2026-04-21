import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/notes_repository.dart';
import 'package:mind_flow/theme/app_theme.dart';
import 'package:mind_flow/ui/components/app_dialog_shell.dart';
import 'package:mind_flow/ui/components/app_search_bar.dart';

final trashedNotesProvider = StreamProvider.autoDispose<List<Note>>((ref) {
  return ref.watch(notesRepositoryProvider).watchTrashedNotes();
});

final archivedNotesProvider = StreamProvider.autoDispose<List<Note>>((ref) {
  return ref.watch(notesRepositoryProvider).watchArchivedNotes();
});

class TrashScreen extends ConsumerStatefulWidget {
  const TrashScreen({super.key});

  @override
  ConsumerState<TrashScreen> createState() => _TrashScreenState();
}

class _TrashScreenState extends ConsumerState<TrashScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.pageBackgroundColor(context),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: _StoredNotesBody(
            searchController: _searchController,
            query: _query,
            onQueryChanged: (value) => setState(() => _query = value.trim()),
            title: 'TRASH',
            icon: Icons.delete_outline_rounded,
            notesAsync: ref.watch(trashedNotesProvider),
            emptyTitle: 'Trash is empty',
            emptySubtitle:
                'Notes moved to trash will stay here until you permanently remove them.',
            dateForNote: (note) => note.trashedAt ?? note.updatedAt,
            primaryActionLabel: 'Restore',
            onPrimaryAction: (note) =>
                ref.read(notesRepositoryProvider).restoreFromTrash(note.id),
            onSecondaryAction: (note) async {
              await ref
                  .read(notesRepositoryProvider)
                  .permanentlyDeleteNote(note.id);
            },
          ),
        ),
      ),
    );
  }
}

class TrashNotesDialog extends ConsumerStatefulWidget {
  const TrashNotesDialog({super.key});

  @override
  ConsumerState<TrashNotesDialog> createState() => _TrashNotesDialogState();
}

class _TrashNotesDialogState extends ConsumerState<TrashNotesDialog> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppDialogShell(
      title: 'TRASH',
      icon: Icons.delete_outline_rounded,
      maxWidth: 1100,
      maxHeight: 780,
      actions: [
        IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.close_rounded),
        ),
      ],
      child: _StoredNotesBody(
        searchController: _searchController,
        query: _query,
        onQueryChanged: (value) => setState(() => _query = value.trim()),
        title: 'TRASH',
        icon: Icons.delete_outline_rounded,
        notesAsync: ref.watch(trashedNotesProvider),
        emptyTitle: 'Trash is empty',
        emptySubtitle:
            'Notes moved to trash will stay here until you permanently remove them.',
        dateForNote: (note) => note.trashedAt ?? note.updatedAt,
        primaryActionLabel: 'Restore',
        onPrimaryAction: (note) =>
            ref.read(notesRepositoryProvider).restoreFromTrash(note.id),
        onSecondaryAction: (note) async {
          await ref
              .read(notesRepositoryProvider)
              .permanentlyDeleteNote(note.id);
        },
      ),
    );
  }
}

class ArchiveNotesDialog extends ConsumerStatefulWidget {
  const ArchiveNotesDialog({super.key});

  @override
  ConsumerState<ArchiveNotesDialog> createState() => _ArchiveNotesDialogState();
}

class _ArchiveNotesDialogState extends ConsumerState<ArchiveNotesDialog> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppDialogShell(
      title: 'ARCHIVE',
      icon: Icons.archive_outlined,
      maxWidth: 1100,
      maxHeight: 780,
      actions: [
        IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.close_rounded),
        ),
      ],
      child: _StoredNotesBody(
        searchController: _searchController,
        query: _query,
        onQueryChanged: (value) => setState(() => _query = value.trim()),
        title: 'ARCHIVE',
        icon: Icons.archive_outlined,
        notesAsync: ref.watch(archivedNotesProvider),
        emptyTitle: 'Archive is empty',
        emptySubtitle:
            'Archived notes live here until you bring them back to the Notes page.',
        dateForNote: (note) => note.updatedAt,
        primaryActionLabel: 'Restore',
        onPrimaryAction: (note) =>
            ref.read(notesRepositoryProvider).restoreArchivedNote(note.id),
        onSecondaryAction: (note) =>
            ref.read(notesRepositoryProvider).moveToTrash(note.id),
        secondaryActionLabel: 'Trash',
      ),
    );
  }
}

class _StoredNotesBody extends StatelessWidget {
  const _StoredNotesBody({
    required this.searchController,
    required this.query,
    required this.onQueryChanged,
    required this.title,
    required this.icon,
    required this.notesAsync,
    required this.emptyTitle,
    required this.emptySubtitle,
    required this.dateForNote,
    required this.primaryActionLabel,
    required this.onPrimaryAction,
    required this.onSecondaryAction,
    this.secondaryActionLabel = 'Delete',
  });

  final TextEditingController searchController;
  final String query;
  final ValueChanged<String> onQueryChanged;
  final String title;
  final IconData icon;
  final AsyncValue<List<Note>> notesAsync;
  final String emptyTitle;
  final String emptySubtitle;
  final DateTime Function(Note note) dateForNote;
  final String primaryActionLabel;
  final String secondaryActionLabel;
  final Future<void> Function(Note note) onPrimaryAction;
  final Future<void> Function(Note note) onSecondaryAction;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        AppSearchBar(
          controller: searchController,
          hintText: 'Search ${title.toLowerCase()}...',
          onChanged: onQueryChanged,
        ),
        const SizedBox(height: 20),
        Expanded(
          child: notesAsync.when(
            data: (notes) {
              final filtered = notes.where((note) {
                final q = query.toLowerCase();
                if (q.isEmpty) return true;
                return note.title.toLowerCase().contains(q) ||
                    note.originalText.toLowerCase().contains(q) ||
                    (note.refinedText?.toLowerCase().contains(q) ?? false);
              }).toList(growable: false);

              if (filtered.isEmpty) {
                return _StoredNotesEmptyState(
                  title: emptyTitle,
                  subtitle: emptySubtitle,
                  icon: icon,
                );
              }

              return ListView.separated(
                itemCount: filtered.length,
                separatorBuilder: (_, __) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  final note = filtered[index];
                  return _StoredNoteRow(
                    note: note,
                    dateText:
                        DateFormat('yyyy-MM-dd').format(dateForNote(note)),
                    primaryActionLabel: primaryActionLabel,
                    secondaryActionLabel: secondaryActionLabel,
                    onPrimaryAction: () => onPrimaryAction(note),
                    onSecondaryAction: () => onSecondaryAction(note),
                  );
                },
              );
            },
            loading: () => const Center(
              child: CircularProgressIndicator(color: AppTheme.primary),
            ),
            error: (error, _) => Center(child: Text('Error: $error')),
          ),
        ),
      ],
    );
  }
}

class _StoredNoteRow extends StatelessWidget {
  const _StoredNoteRow({
    required this.note,
    required this.dateText,
    required this.primaryActionLabel,
    required this.secondaryActionLabel,
    required this.onPrimaryAction,
    required this.onSecondaryAction,
  });

  final Note note;
  final String dateText;
  final String primaryActionLabel;
  final String secondaryActionLabel;
  final Future<void> Function() onPrimaryAction;
  final Future<void> Function() onSecondaryAction;

  @override
  Widget build(BuildContext context) {
    final preview = (note.refinedText?.trim().isNotEmpty == true
            ? note.refinedText!
            : note.originalText)
        .trim();

    return Material(
      color: AppTheme.cardSurfaceColor(context),
      borderRadius: BorderRadius.circular(24),
      child: InkWell(
        onTap: () => showDialog<void>(
          context: context,
          builder: (_) => _StoredNotePreviewDialog(note: note),
        ),
        borderRadius: BorderRadius.circular(24),
        child: Container(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: AppTheme.borderColorFor(context, opacity: 0.92),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      note.title,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Text(
                    dateText,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color:
                              AppTheme.mutedTextColor(context, opacity: 0.92),
                        ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                preview,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      color: AppTheme.mutedTextColor(context, opacity: 0.96),
                      height: 1.5,
                    ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  FilledButton(
                    onPressed: () => onPrimaryAction(),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTheme.primary,
                      foregroundColor: Colors.black,
                    ),
                    child: Text(primaryActionLabel),
                  ),
                  const SizedBox(width: 10),
                  TextButton(
                    onPressed: () => onSecondaryAction(),
                    style: TextButton.styleFrom(
                      foregroundColor: secondaryActionLabel == 'Delete'
                          ? Colors.redAccent
                          : AppTheme.mutedTextColor(context, opacity: 0.94),
                    ),
                    child: Text(secondaryActionLabel),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StoredNotePreviewDialog extends StatelessWidget {
  const _StoredNotePreviewDialog({
    required this.note,
  });

  final Note note;

  @override
  Widget build(BuildContext context) {
    final content = (note.refinedText?.trim().isNotEmpty == true
            ? note.refinedText!
            : note.originalText)
        .trim();

    return AppDialogShell(
      title: note.title,
      icon: Icons.sticky_note_2_outlined,
      maxWidth: 760,
      maxHeight: 620,
      actions: [
        IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.close_rounded),
        ),
      ],
      child: SingleChildScrollView(
        child: Text(
          content.isEmpty ? 'This note has no text content.' : content,
          style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                color: Theme.of(context).colorScheme.onSurface,
                height: 1.6,
              ),
        ),
      ),
    );
  }
}

class _StoredNotesEmptyState extends StatelessWidget {
  const _StoredNotesEmptyState({
    required this.title,
    required this.subtitle,
    required this.icon,
  });

  final String title;
  final String subtitle;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 44,
              color: AppTheme.mutedTextColor(context, opacity: 0.68),
            ),
            const SizedBox(height: 12),
            Text(
              title,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 8),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    color: AppTheme.mutedTextColor(context, opacity: 0.94),
                  ),
            ),
          ],
        ),
      ),
    );
  }
}
