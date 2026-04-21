import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/notes_repository.dart';
import 'package:mind_flow/theme/app_theme.dart';
import 'package:mind_flow/ui/components/app_dialog_shell.dart';
import 'package:mind_flow/ui/components/app_search_bar.dart';

enum LabelDialogMode { manage, pick }

final allLabelsProvider = StreamProvider.autoDispose<List<String>>((ref) {
  return ref.watch(notesRepositoryProvider).watchAllLabels();
});

final allLabelRecordsProvider = StreamProvider.autoDispose<List<AppLabel>>((ref) {
  return ref.watch(notesRepositoryProvider).watchAllLabelRecords();
});

final pinnedLabelsProvider = StreamProvider.autoDispose<List<String>>((ref) {
  return ref.watch(notesRepositoryProvider).watchPinnedLabels();
});

class LabelManagementDialog extends ConsumerStatefulWidget {
  const LabelManagementDialog.manage({super.key})
      : mode = LabelDialogMode.manage,
        initialSelection = const <String>{},
        title = 'EDIT LABELS';

  const LabelManagementDialog.pick({
    super.key,
    required this.initialSelection,
  })  : mode = LabelDialogMode.pick,
        title = 'NOTE LABELS';

  final LabelDialogMode mode;
  final Set<String> initialSelection;
  final String title;

  @override
  ConsumerState<LabelManagementDialog> createState() =>
      _LabelManagementDialogState();
}

class _LabelManagementDialogState extends ConsumerState<LabelManagementDialog> {
  final TextEditingController _controller = TextEditingController();
  late Set<String> _selectedLabels;
  String _query = '';

  bool get _canCreateQuery {
    final trimmed = _query.trim();
    if (trimmed.isEmpty) return false;
    final labels =
        ref.read(allLabelsProvider).asData?.value ?? const <String>[];
    return !labels.any((label) => label.toLowerCase() == trimmed.toLowerCase());
  }

  @override
  void initState() {
    super.initState();
    _selectedLabels = Set<String>.from(widget.initialSelection);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final labelsAsync = ref.watch(allLabelRecordsProvider);
    final pinnedAsync = ref.watch(pinnedLabelsProvider);

    return AppDialogShell(
      title: widget.title,
      icon: Icons.label_outline_rounded,
      maxWidth: 620,
      maxHeight: 760,
      actions: [
        IconButton(
          onPressed: _close,
          icon: const Icon(Icons.close_rounded),
        ),
      ],
      child: Column(
        children: [
          AppSearchBar(
            controller: _controller,
            hintText: widget.mode == LabelDialogMode.manage
                ? 'Search or create label...'
                : 'Search or apply label...',
            onChanged: (value) => setState(() => _query = value.trim()),
            trailing: [
              if (_canCreateQuery)
                _SmallActionButton(
                  icon: Icons.add_rounded,
                  active: true,
                  onTap: _createFromQuery,
                ),
            ],
          ),
          const SizedBox(height: 18),
          Expanded(
            child: labelsAsync.when(
              data: (labels) {
                final pinned = pinnedAsync.asData?.value ?? const <String>[];
                final filtered = labels
                    .where((label) =>
                        label.name.toLowerCase().contains(_query.toLowerCase()))
                    .toList(growable: false);

                if (filtered.isEmpty) {
                  return _EmptyLabelState(
                    query: _query,
                    canCreate: _canCreateQuery,
                    onCreate: _createFromQuery,
                  );
                }

                return ListView.separated(
                  itemCount: filtered.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final label = filtered[index];
                    final isPinned = pinned.any(
                      (item) => item.toLowerCase() == label.name.toLowerCase(),
                    );
                    final isSelected = _selectedLabels.any(
                      (item) => item.toLowerCase() == label.name.toLowerCase(),
                    );

                    return _LabelRow(
                      label: label.name,
                      defaultColorIndex: label.defaultColorIndex,
                      isPinned: isPinned,
                      isSelected: isSelected,
                      mode: widget.mode,
                      onTap: widget.mode == LabelDialogMode.pick
                          ? () => _toggleSelection(label.name)
                          : null,
                      onPin: widget.mode == LabelDialogMode.manage
                          ? () => _togglePinned(label.name)
                          : null,
                      onColor: widget.mode == LabelDialogMode.manage
                          ? () => _pickLabelColor(
                                label.name,
                                initialColorIndex: label.defaultColorIndex,
                              )
                          : null,
                      onEdit: widget.mode == LabelDialogMode.manage
                          ? () => _renameLabel(label.name)
                          : null,
                      onDelete: widget.mode == LabelDialogMode.manage
                          ? () => _confirmDelete(label.name)
                          : null,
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
          if (widget.mode == LabelDialogMode.pick) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel'),
                ),
                const Spacer(),
                FilledButton(
                  onPressed: _close,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppTheme.primary,
                    foregroundColor: Colors.black,
                  ),
                  child: const Text('Apply'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  void _close() {
    Navigator.pop(
      context,
      widget.mode == LabelDialogMode.pick
          ? _selectedLabels.toList(growable: false).toSet()
          : null,
    );
  }

  Future<void> _createFromQuery() async {
    final trimmed = _query.trim();
    if (trimmed.isEmpty) return;

    final label = await ref.read(notesRepositoryProvider).createLabel(trimmed);
    if (!mounted) return;

    if (widget.mode == LabelDialogMode.pick) {
      setState(() {
        _selectedLabels.add(label);
      });
    }

    _controller.clear();
    setState(() {
      _query = '';
    });
  }

  Future<void> _togglePinned(String label) {
    return ref.read(notesRepositoryProvider).togglePinnedLabel(label);
  }

  Future<void> _pickLabelColor(
    String label, {
    required int? initialColorIndex,
  }) async {
    final selection = await showDialog<int?>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Default color for $label'),
        content: Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            _ColorChoiceButton(
              color: AppTheme.cardSurfaceColor(context),
              selected: initialColorIndex == null || initialColorIndex == 0,
              outlined: true,
              onTap: () => Navigator.pop(context, -1),
            ),
            for (var index = 1; index < AppTheme.noteAccents.length; index++)
              _ColorChoiceButton(
                color: AppTheme.noteAccents[index],
                selected: initialColorIndex == index,
                onTap: () => Navigator.pop(context, index),
              ),
          ],
        ),
      ),
    );

    if (selection == null || !mounted) return;
    await ref.read(notesRepositoryProvider).setLabelDefaultColor(
          label,
          selection < 0 ? null : selection,
        );
  }

  Future<void> _renameLabel(String oldLabel) async {
    final controller = TextEditingController(text: oldLabel);
    final newLabel = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Rename Label'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'New name'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            style: FilledButton.styleFrom(
              backgroundColor: AppTheme.primary,
              foregroundColor: Colors.black,
            ),
            child: const Text('Rename'),
          ),
        ],
      ),
    );

    if (newLabel == null || newLabel.trim().isEmpty || !mounted) {
      return;
    }

    await ref.read(notesRepositoryProvider).renameLabel(oldLabel, newLabel);
  }

  Future<void> _confirmDelete(String label) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Label?'),
        content: Text(
          'This removes "$label" from all notes and from the pinned label row.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.redAccent),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      await ref.read(notesRepositoryProvider).deleteLabel(label);
    }
  }

  void _toggleSelection(String label) {
    setState(() {
      final existing = _selectedLabels
          .where((item) => item.toLowerCase() == label.toLowerCase())
          .toList(growable: false);
      if (existing.isNotEmpty) {
        _selectedLabels.remove(existing.first);
      } else {
        _selectedLabels.add(label);
      }
    });
  }
}

class _LabelRow extends StatelessWidget {
  const _LabelRow({
    required this.label,
    required this.defaultColorIndex,
    required this.isPinned,
    required this.isSelected,
    required this.mode,
    this.onTap,
    this.onPin,
    this.onColor,
    this.onEdit,
    this.onDelete,
  });

  final String label;
  final int? defaultColorIndex;
  final bool isPinned;
  final bool isSelected;
  final LabelDialogMode mode;
  final VoidCallback? onTap;
  final VoidCallback? onPin;
  final VoidCallback? onColor;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Material(
      color: isSelected
          ? AppTheme.primary.withValues(alpha: 0.12)
          : AppTheme.softSurfaceColor(context),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isSelected
                  ? AppTheme.primary.withValues(alpha: 0.7)
                  : AppTheme.borderColorFor(context, opacity: 0.9),
            ),
          ),
          child: Row(
            children: [
              Text(
                '#',
                style: TextStyle(
                  color: AppTheme.mutedTextColor(context, opacity: 0.86),
                  fontSize: 24,
                ),
              ),
              const SizedBox(width: 14),
              if (defaultColorIndex != null && defaultColorIndex! > 0) ...[
                Container(
                  width: 14,
                  height: 14,
                  decoration: BoxDecoration(
                    color: AppTheme.noteAccents[defaultColorIndex!],
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: Text(
                  label,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: theme.colorScheme.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (mode == LabelDialogMode.pick)
                Icon(
                  isSelected
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_unchecked_rounded,
                  color: isSelected
                      ? AppTheme.primary
                      : AppTheme.mutedTextColor(context, opacity: 0.72),
                )
              else ...[
                _SmallActionButton(
                  icon: isPinned
                      ? Icons.push_pin_rounded
                      : Icons.push_pin_outlined,
                  active: isPinned,
                  onTap: onPin,
                ),
                const SizedBox(width: 6),
                _SmallActionButton(
                  icon: Icons.palette_outlined,
                  active: defaultColorIndex != null && defaultColorIndex != 0,
                  onTap: onColor,
                ),
                const SizedBox(width: 6),
                _SmallActionButton(
                  icon: Icons.edit_outlined,
                  onTap: onEdit,
                ),
                const SizedBox(width: 6),
                _SmallActionButton(
                  icon: Icons.delete_outline_rounded,
                  onTap: onDelete,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ColorChoiceButton extends StatelessWidget {
  const _ColorChoiceButton({
    required this.color,
    required this.selected,
    required this.onTap,
    this.outlined = false,
  });

  final Color color;
  final bool selected;
  final bool outlined;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: outlined ? Colors.transparent : color,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected
                ? AppTheme.primary
                : outlined
                    ? AppTheme.borderColorFor(context, opacity: 0.88)
                    : color,
            width: selected ? 2 : 1.2,
          ),
        ),
      ),
    );
  }
}

class _SmallActionButton extends StatelessWidget {
  const _SmallActionButton({
    required this.icon,
    this.active = false,
    this.onTap,
  });

  final IconData icon;
  final bool active;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: active
              ? AppTheme.primary.withValues(alpha: 0.18)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Icon(
          icon,
          size: 20,
          color: active
              ? AppTheme.primary
              : AppTheme.mutedTextColor(context, opacity: 0.82),
        ),
      ),
    );
  }
}

class _EmptyLabelState extends StatelessWidget {
  const _EmptyLabelState({
    required this.query,
    required this.canCreate,
    required this.onCreate,
  });

  final String query;
  final bool canCreate;
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.label_outline_rounded,
            size: 44,
            color: AppTheme.mutedTextColor(context, opacity: 0.66),
          ),
          const SizedBox(height: 12),
          Text(
            query.isEmpty ? 'No labels yet' : 'No labels match "$query"',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
          if (canCreate) ...[
            const SizedBox(height: 12),
            FilledButton(
              onPressed: onCreate,
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.primary,
                foregroundColor: Colors.black,
              ),
              child: const Text('Create label'),
            ),
          ],
        ],
      ),
    );
  }
}
