import 'package:mind_flow/l10n/app_l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:mind_flow/database/ai_repository.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/notes_repository.dart';
import 'package:mind_flow/database/routines_repository.dart';
import 'package:mind_flow/database/tasks_repository.dart';
import 'package:mind_flow/theme/app_theme.dart';
import 'package:mind_flow/ui/components/app_dialog_shell.dart';
import 'package:mind_flow/ui/components/app_search_bar.dart';

final trashedNotesProvider = StreamProvider.autoDispose<List<Note>>((ref) {
  return ref.watch(notesRepositoryProvider).watchTrashedNotes();
});

final archivedNotesProvider = StreamProvider.autoDispose<List<Note>>((ref) {
  return ref.watch(notesRepositoryProvider).watchArchivedNotes();
});

final trashedTasksProvider = StreamProvider.autoDispose<List<Task>>((ref) {
  return ref.watch(tasksRepositoryProvider).watchTrashedTasks();
});

final trashedRoutinesProvider =
    StreamProvider.autoDispose<List<RoutineItem>>((ref) {
  return ref.watch(routinesRepositoryProvider).watchTrashedRoutines();
});

final trashedSuggestionsProvider =
    StreamProvider.autoDispose<List<AiSuggestionEntry>>((ref) {
  return ref.watch(aiRepositoryProvider).watchDirectlyTrashedSuggestions();
});

class TrashScreen extends ConsumerStatefulWidget {
  const TrashScreen({super.key});

  @override
  ConsumerState<TrashScreen> createState() => _TrashScreenState();
}

class _TrashScreenState extends ConsumerState<TrashScreen> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.pageBackgroundColor(context),
      body: const SafeArea(
        child: Padding(
          padding: EdgeInsets.all(20),
          child: _TrashSectionsBody(),
        ),
      ),
    );
  }
}

class TrashDialog extends StatelessWidget {
  const TrashDialog({super.key});

  @override
  Widget build(BuildContext context) {
    return AppDialogShell(
      title: _trashText(context, 'TRASH'),
      icon: Icons.delete_outline_rounded,
      maxWidth: 1100,
      maxHeight: 780,
      actions: [
        IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.close_rounded),
        ),
      ],
      child: const _TrashSectionsBody(),
    );
  }
}

class _TrashSectionsBody extends ConsumerStatefulWidget {
  const _TrashSectionsBody();

  @override
  ConsumerState<_TrashSectionsBody> createState() => _TrashSectionsBodyState();
}

class _TrashSectionsBodyState extends ConsumerState<_TrashSectionsBody> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        AppSearchBar(
          controller: _searchController,
          hintText: _trashText(context, 'Search trash...'),
          onChanged: (value) => setState(() => _query = value.trim()),
        ),
        const SizedBox(height: 20),
        Expanded(
          child: DefaultTabController(
            length: 4,
            child: Column(
              children: [
                TabBar(
                  tabs: [
                    Tab(text: _trashText(context, 'Notes')),
                    Tab(text: _trashText(context, 'Tasks')),
                    Tab(text: _trashText(context, 'Routines')),
                    Tab(text: _trashText(context, 'Suggestions')),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  _trashText(context, 'Items in Trash are permanently deleted after 30 days.'),
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: AppTheme.mutedTextColor(context, opacity: 0.9),
                      ),
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: TabBarView(
                    children: [
                      _buildNotesTrash(context),
                      _buildTasksTrash(context),
                      _buildRoutinesTrash(context),
                      _buildSuggestionsTrash(context),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildNotesTrash(BuildContext context) {
    return _StoredNotesBody(
      searchController: _searchController,
      query: _query,
      onQueryChanged: (value) => setState(() => _query = value.trim()),
      showSearch: false,
      title: _trashText(context, 'TRASH'),
      icon: Icons.delete_outline_rounded,
      notesAsync: ref.watch(trashedNotesProvider),
      emptyTitle: _trashText(context, 'Trash is empty'),
      emptySubtitle:
          _trashText(context, 'Notes moved to trash will stay here until you permanently remove them.'),
      dateForNote: (note) => note.trashedAt ?? note.updatedAt,
      primaryActionLabel: _trashText(context, 'Restore'),
      secondaryActionLabel: _trashText(context, 'Delete forever'),
      onPrimaryAction: (note) =>
          ref.read(notesRepositoryProvider).restoreFromTrash(note.id),
      onSecondaryAction: (note) async {
        if (!await _confirmDeleteForeverDialog(context)) return;
        await ref.read(notesRepositoryProvider).permanentlyDeleteNote(note.id);
      },
    );
  }

  Widget _buildTasksTrash(BuildContext context) {
    return ref.watch(trashedTasksProvider).when(
          data: (tasks) => _buildEntityList<Task>(
            context,
            items: tasks,
            titleFor: (task) => task.title,
            subtitleFor: (task) => task.details ?? '',
            dateFor: (task) => task.trashedAt,
            onRestore: (task) =>
                ref.read(tasksRepositoryProvider).restoreTaskFromTrash(task.id),
            onDeleteForever: (task) async {
              if (!await _confirmDeleteForever(context)) return;
              await ref
                  .read(tasksRepositoryProvider)
                  .permanentlyDeleteTask(task.id);
            },
          ),
          loading: () => const Center(
            child: CircularProgressIndicator(color: AppTheme.primary),
          ),
          error: (error, _) => Center(child: Text(_trashText(context, 'Unable to load items.'))),
        );
  }

  Widget _buildRoutinesTrash(BuildContext context) {
    return ref.watch(trashedRoutinesProvider).when(
          data: (routines) => _buildEntityList<RoutineItem>(
            context,
            items: routines,
            titleFor: (routine) => routine.title,
            subtitleFor: (routine) => routine.details ?? '',
            dateFor: (routine) => routine.trashedAt,
            onRestore: (routine) => ref
                .read(routinesRepositoryProvider)
                .restoreRoutineFromTrash(routine.id),
            onDeleteForever: (routine) async {
              if (!await _confirmDeleteForever(context)) return;
              await ref
                  .read(routinesRepositoryProvider)
                  .permanentlyDeleteRoutine(routine.id);
            },
          ),
          loading: () => const Center(
            child: CircularProgressIndicator(color: AppTheme.primary),
          ),
          error: (error, _) => Center(child: Text(_trashText(context, 'Unable to load items.'))),
        );
  }

  Widget _buildSuggestionsTrash(BuildContext context) {
    return ref.watch(trashedSuggestionsProvider).when(
          data: (suggestions) => _buildEntityList<AiSuggestionEntry>(
            context,
            items: suggestions,
            titleFor: (suggestion) => suggestion.title,
            subtitleFor: (suggestion) => suggestion.details ?? suggestion.kind,
            dateFor: (suggestion) => suggestion.trashedAt,
            onRestore: (suggestion) => ref
                .read(aiRepositoryProvider)
                .restoreTrashedSuggestion(suggestion.id),
            onDeleteForever: (suggestion) async {
              if (!await _confirmDeleteForever(context)) return;
              await ref
                  .read(aiRepositoryProvider)
                  .permanentlyDeleteSuggestion(suggestion.id);
            },
          ),
          loading: () => const Center(
            child: CircularProgressIndicator(color: AppTheme.primary),
          ),
          error: (error, _) => Center(child: Text(_trashText(context, 'Unable to load items.'))),
        );
  }

  Widget _buildEntityList<T>(
    BuildContext context, {
    required List<T> items,
    required String Function(T item) titleFor,
    required String Function(T item) subtitleFor,
    required DateTime? Function(T item) dateFor,
    required Future<void> Function(T item) onRestore,
    required Future<void> Function(T item) onDeleteForever,
  }) {
    final filtered = items.where((item) {
      final q = _query.toLowerCase();
      if (q.isEmpty) return true;
      return titleFor(item).toLowerCase().contains(q) ||
          subtitleFor(item).toLowerCase().contains(q);
    }).toList(growable: false);

    if (filtered.isEmpty) {
      return _StoredNotesEmptyState(
        title: _trashText(context, 'Nothing here'),
        subtitle:
            _trashText(context, 'Deleted items will appear here until you restore or remove them forever.'),
        icon: Icons.delete_outline_rounded,
      );
    }

    return ListView.separated(
      itemCount: filtered.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final item = filtered[index];
        return _TrashEntityRow(
          title: titleFor(item),
          subtitle: subtitleFor(item),
          dateText:
              DateFormat('yyyy-MM-dd').format(dateFor(item) ?? DateTime.now()),
          onRestore: () => onRestore(item),
          onDeleteForever: () => onDeleteForever(item),
        );
      },
    );
  }

  Future<bool> _confirmDeleteForever(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(_trashText(context, 'Delete forever?')),
        content:
            Text(_trashText(context, 'This permanently removes the item from this device.')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(_trashText(context, 'Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(_trashText(context, 'Delete forever')),
          ),
        ],
      ),
    );
    return confirmed == true;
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
      title: _trashText(context, 'ARCHIVE'),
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
        title: _trashText(context, 'ARCHIVE'),
        icon: Icons.archive_outlined,
        notesAsync: ref.watch(archivedNotesProvider),
        emptyTitle: _trashText(context, 'Archive is empty'),
        emptySubtitle:
            _trashText(context, 'Archived notes live here until you bring them back to the Notes page.'),
        dateForNote: (note) => note.updatedAt,
        primaryActionLabel: _trashText(context, 'Restore'),
        onPrimaryAction: (note) =>
            ref.read(notesRepositoryProvider).restoreArchivedNote(note.id),
        onSecondaryAction: (note) =>
            ref.read(notesRepositoryProvider).moveToTrash(note.id),
        secondaryActionLabel: _trashText(context, 'Trash'),
      ),
    );
  }
}

class _StoredNotesBody extends StatelessWidget {
  const _StoredNotesBody({
    required this.searchController,
    required this.query,
    required this.onQueryChanged,
    this.showSearch = true,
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
  final bool showSearch;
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
        if (showSearch) ...[
          AppSearchBar(
            controller: searchController,
            hintText: _trashText(context, title == _trashText(context, 'ARCHIVE') ? 'Search archive...' : 'Search trash...'),
            onChanged: onQueryChanged,
          ),
          const SizedBox(height: 20),
        ],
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
            error: (error, _) => Center(child: Text(_trashText(context, 'Unable to load items.'))),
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
                      foregroundColor: secondaryActionLabel == 'Delete' ||
                              secondaryActionLabel == _trashText(context, 'Delete forever')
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

Future<bool> _confirmDeleteForeverDialog(BuildContext context) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(_trashText(context, 'Delete forever?')),
      content:
          Text(_trashText(context, 'This permanently removes the item from this device.')),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: Text(_trashText(context, 'Cancel')),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialogContext, true),
          child: Text(_trashText(context, 'Delete forever')),
        ),
      ],
    ),
  );
  return confirmed == true;
}

class _TrashEntityRow extends StatelessWidget {
  const _TrashEntityRow({
    required this.title,
    required this.subtitle,
    required this.dateText,
    required this.onRestore,
    required this.onDeleteForever,
  });

  final String title;
  final String subtitle;
  final String dateText;
  final Future<void> Function() onRestore;
  final Future<void> Function() onDeleteForever;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppTheme.cardSurfaceColor(context),
      borderRadius: BorderRadius.circular(22),
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: AppTheme.borderColorFor(context, opacity: 0.8),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ),
                const SizedBox(width: 12),
                Text(dateText),
              ],
            ),
            if (subtitle.trim().isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                FilledButton(
                  onPressed: () => onRestore(),
                  child: Text(_trashText(context, 'Restore')),
                ),
                const SizedBox(width: 8),
                TextButton(
                  onPressed: () => onDeleteForever(),
                  child: Text(
                    _trashText(context, 'Delete forever'),
                    style: const TextStyle(color: Colors.redAccent),
                  ),
                ),
              ],
            ),
          ],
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
          content.isEmpty ? _trashText(context, 'This note has no text content.') : content,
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

String _trashText(BuildContext context, String text) {
  return switch (text) {
    "TRASH" => localizedText(context, en: "TRASH", ar: "المحذوفات", de: "PAPIERKORB", ru: "КОРЗИНА"),
    "ARCHIVE" => localizedText(context, en: "ARCHIVE", ar: "الأرشيف", de: "ARCHIV", ru: "АРХИВ"),
    "Search trash..." => localizedText(context, en: "Search trash...", ar: "البحث في المحذوفات...", de: "Papierkorb durchsuchen...", ru: "Поиск в корзине..."),
    "Notes" => localizedText(context, en: "Notes", ar: "الملاحظات", de: "Notizen", ru: "Заметки"),
    "Tasks" => localizedText(context, en: "Tasks", ar: "المهام", de: "Aufgaben", ru: "Задачи"),
    "Routines" => localizedText(context, en: "Routines", ar: "الروتينات", de: "Routinen", ru: "Рутины"),
    "Suggestions" => localizedText(context, en: "Suggestions", ar: "الاقتراحات", de: "Vorschläge", ru: "Предложения"),
    "Items in Trash are permanently deleted after 30 days." => localizedText(context, en: "Items in Trash are permanently deleted after 30 days.", ar: "تُحذف العناصر في المحذوفات نهائيًا بعد 30 يومًا.", de: "Elemente im Papierkorb werden nach 30 Tagen endgültig gelöscht.", ru: "Элементы корзины удаляются навсегда через 30 дней."),
    "Trash is empty" => localizedText(context, en: "Trash is empty", ar: "المحذوفات فارغة", de: "Der Papierkorb ist leer", ru: "Корзина пуста"),
    "Notes moved to trash will stay here until you permanently remove them." => localizedText(context, en: "Notes moved to trash will stay here until you permanently remove them.", ar: "تبقى الملاحظات المحذوفة هنا حتى حذفها نهائيًا.", de: "Gelöschte Notizen bleiben hier bis zur endgültigen Löschung.", ru: "Удалённые заметки остаются здесь до окончательного удаления."),
    "Restore" => localizedText(context, en: "Restore", ar: "استعادة", de: "Wiederherstellen", ru: "Восстановить"),
    "Delete forever" => localizedText(context, en: "Delete forever", ar: "حذف نهائي", de: "Endgültig löschen", ru: "Удалить навсегда"),
    "Nothing here" => localizedText(context, en: "Nothing here", ar: "لا توجد عناصر", de: "Keine Elemente", ru: "Здесь пусто"),
    "Deleted items will appear here until you restore or remove them forever." => localizedText(context, en: "Deleted items will appear here until you restore or remove them forever.", ar: "تظهر العناصر المحذوفة هنا حتى استعادتها أو حذفها نهائيًا.", de: "Gelöschte Elemente bleiben hier, bis du sie wiederherstellst oder endgültig entfernst.", ru: "Удалённые элементы остаются здесь до восстановления или окончательного удаления."),
    "Delete forever?" => localizedText(context, en: "Delete forever?", ar: "حذف نهائي؟", de: "Endgültig löschen?", ru: "Удалить навсегда?"),
    "This permanently removes the item from this device." => localizedText(context, en: "This permanently removes the item from this device.", ar: "سيُحذف هذا العنصر نهائيًا من هذا الجهاز.", de: "Das Element wird endgültig von diesem Gerät entfernt.", ru: "Элемент будет навсегда удалён с этого устройства."),
    "Cancel" => localizedText(context, en: "Cancel", ar: "إلغاء", de: "Abbrechen", ru: "Отмена"),
    "Archive is empty" => localizedText(context, en: "Archive is empty", ar: "الأرشيف فارغ", de: "Das Archiv ist leer", ru: "Архив пуст"),
    "Archived notes live here until you bring them back to the Notes page." => localizedText(context, en: "Archived notes live here until you bring them back to the Notes page.", ar: "تبقى الملاحظات المؤرشفة هنا حتى إعادتها إلى صفحة الملاحظات.", de: "Archivierte Notizen bleiben hier, bis du sie zurück zu den Notizen holst.", ru: "Архивные заметки остаются здесь до возвращения на страницу заметок."),
    "Trash" => localizedText(context, en: "Trash", ar: "المحذوفات", de: "Papierkorb", ru: "Корзина"),
    "This note has no text content." => localizedText(context, en: "This note has no text content.", ar: "لا تحتوي هذه الملاحظة على نص.", de: "Diese Notiz enthält keinen Text.", ru: "В этой заметке нет текста."),
    "Search archive..." => localizedText(context, en: "Search archive...", ar: "البحث في الأرشيف...", de: "Archiv durchsuchen...", ru: "Поиск в архиве..."),
    "Unable to load items." => localizedText(context, en: "Unable to load items.", ar: "تعذر تحميل العناصر.", de: "Elemente konnten nicht geladen werden.", ru: "Не удалось загрузить элементы."),
    _ => text,
  };
}
