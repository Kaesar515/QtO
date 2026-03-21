import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mind_flow/ai/ai_note_status.dart';
import 'package:mind_flow/ai/application/ai_note_processor.dart';
import 'package:mind_flow/ai/application/ai_suggestion_executor.dart';
import 'package:mind_flow/database/ai_repository.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/theme/app_theme.dart';

final noteSuggestionsProvider = StreamProvider.autoDispose
    .family<List<AiSuggestionEntry>, ({int noteId, int noteRevision})>((ref, args) {
  return ref
      .watch(aiRepositoryProvider)
      .watchSuggestionsForNoteRevision(args.noteId, args.noteRevision);
});

class AiNoteReviewSheet extends ConsumerStatefulWidget {
  final Note note;

  const AiNoteReviewSheet({
    super.key,
    required this.note,
  });

  @override
  ConsumerState<AiNoteReviewSheet> createState() => _AiNoteReviewSheetState();
}

class _AiNoteReviewSheetState extends ConsumerState<AiNoteReviewSheet> {
  final Set<int> _selectedIds = <int>{};
  bool _showOriginal = true;
  bool _isSubmitting = false;

  @override
  Widget build(BuildContext context) {
    final suggestionsAsync = ref.watch(
      noteSuggestionsProvider(
        (noteId: widget.note.id, noteRevision: widget.note.aiRevision),
      ),
    );
    final theme = Theme.of(context);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        child: suggestionsAsync.when(
          data: (suggestions) {
            _selectedIds.removeWhere(
              (id) => !suggestions.any((item) => item.id == id),
            );
            return Column(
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
                const SizedBox(height: 16),
                Text(
                  widget.note.title,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                if (widget.note.aiStatus != AiNoteStatus.succeeded) ...[
                  _buildAiStatusBanner(context),
                  const SizedBox(height: 12),
                ],
                _buildNoteBlock(
                  context,
                  label: _showOriginal ? 'Original note' : 'Refined note',
                  content: _showOriginal || widget.note.refinedText == null
                      ? widget.note.originalText
                      : widget.note.refinedText!,
                  trailing: TextButton(
                    onPressed: widget.note.refinedText == null
                        ? null
                        : () => setState(() => _showOriginal = !_showOriginal),
                    child: Text(_showOriginal ? 'Show refined' : 'Show original'),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    if (widget.note.aiIntentClass != null)
                      _TagPill(text: widget.note.aiIntentClass!),
                    if (widget.note.aiPrimaryCategory != null)
                      Padding(
                        padding: EdgeInsets.only(
                          left: widget.note.aiIntentClass != null ? 8 : 0,
                        ),
                        child: _TagPill(text: widget.note.aiPrimaryCategory!),
                      ),
                    if (widget.note.aiPrimaryKind != null) ...[
                      const SizedBox(width: 8),
                      _TagPill(text: widget.note.aiPrimaryKind!),
                    ],
                    const Spacer(),
                    Text(
                      '${suggestions.length} suggestion${suggestions.length == 1 ? '' : 's'}',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
                if (widget.note.aiDecisionReason?.trim().isNotEmpty == true) ...[
                  const SizedBox(height: 10),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: AppTheme.primary.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: AppTheme.primary.withValues(alpha: 0.18),
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(
                        widget.note.aiDecisionReason!.trim(),
                        style: theme.textTheme.bodySmall?.copyWith(height: 1.45),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                Flexible(
                  child: suggestions.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 24),
                            child: Text(
                              widget.note.aiDecisionReason?.trim().isNotEmpty == true
                                  ? widget.note.aiDecisionReason!.trim()
                                  : 'No active suggestions for this note.',
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color:
                                    theme.colorScheme.onSurface.withValues(alpha: 0.56),
                              ),
                            ),
                          ),
                        )
                      : ListView.separated(
                          shrinkWrap: true,
                          itemCount: suggestions.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 10),
                          itemBuilder: (context, index) {
                            final suggestion = suggestions[index];
                            final isSelected = _selectedIds.contains(suggestion.id);
                            return DecoratedBox(
                              decoration: BoxDecoration(
                                color: theme.colorScheme.surface,
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(
                                  color: isSelected
                                      ? AppTheme.primary.withValues(alpha: 0.5)
                                      : theme.colorScheme.outline
                                          .withValues(alpha: 0.22),
                                ),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Checkbox(
                                          value: isSelected,
                                          activeColor: AppTheme.primary,
                                          onChanged: (_) {
                                            setState(() {
                                              if (isSelected) {
                                                _selectedIds.remove(suggestion.id);
                                              } else {
                                                _selectedIds.add(suggestion.id);
                                              }
                                            });
                                          },
                                        ),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                suggestion.title,
                                                style: theme.textTheme.titleMedium?.copyWith(
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                              const SizedBox(height: 4),
                                              Wrap(
                                                spacing: 8,
                                                runSpacing: 8,
                                                children: [
                                                  _TagPill(text: suggestion.kind),
                                                  if (suggestion.category != null)
                                                    _TagPill(text: suggestion.category!),
                                                  _TagPill(text: suggestion.strength),
                                                  if (suggestion.surfaceState == 'note_only')
                                                    const _TagPill(text: 'note first'),
                                                  if (suggestion.commandIntent != null &&
                                                      suggestion.commandIntent != 'none')
                                                    _TagPill(
                                                      text: suggestion.commandIntent!,
                                                    ),
                                                ],
                                              ),
                                              if (suggestion.details != null &&
                                                  suggestion.details!.trim().isNotEmpty) ...[
                                                const SizedBox(height: 8),
                                                Text(suggestion.details!),
                                              ],
                                              if (suggestion.dueAt != null ||
                                                  suggestion.startAt != null ||
                                                  suggestion.endAt != null) ...[
                                                const SizedBox(height: 8),
                                                Text(
                                                  _formatSchedule(suggestion),
                                                  style:
                                                      theme.textTheme.bodySmall?.copyWith(
                                                    color: AppTheme.primary,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                              ],
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.end,
                                      children: [
                                        TextButton(
                                          onPressed: () =>
                                              _showEditSuggestionSheet(context, suggestion),
                                          child: const Text('EDIT'),
                                        ),
                                        const SizedBox(width: 8),
                                        TextButton(
                                          onPressed: () => _rejectSuggestions([suggestion.id]),
                                          child: const Text('REJECT'),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _selectedIds.isEmpty || _isSubmitting
                            ? null
                            : () => _rejectSuggestions(_selectedIds.toList()),
                        child: const Text('Reject Selected'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: _selectedIds.isEmpty || _isSubmitting
                            ? null
                            : () => _confirmSelected(suggestions),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.primary,
                          foregroundColor: Colors.black,
                        ),
                        child: _isSubmitting
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Text('Confirm Selected'),
                      ),
                    ),
                  ],
                ),
              ],
            );
          },
          loading: () => const Center(
            child: CircularProgressIndicator(color: AppTheme.primary),
          ),
          error: (error, _) => Center(child: Text('Error loading suggestions: $error')),
        ),
      ),
    );
  }

  Widget _buildAiStatusBanner(BuildContext context) {
    final theme = Theme.of(context);
    final status = widget.note.aiStatus;
    final isFailure = status == AiNoteStatus.failed;
    final isWorking = status == AiNoteStatus.processing ||
        status == AiNoteStatus.queued ||
        status == AiNoteStatus.retrying;
    final accent = isFailure
        ? Colors.redAccent
        : isWorking
            ? AppTheme.primary
            : theme.colorScheme.onSurface;
    final title = switch (status) {
      AiNoteStatus.failed => 'AI needs another try',
      AiNoteStatus.retrying => 'AI is retrying once',
      AiNoteStatus.processing => 'AI is working on this note',
      AiNoteStatus.queued => 'AI is queued',
      _ => 'AI status',
    };
    final message = widget.note.aiError?.trim().isNotEmpty == true
        ? widget.note.aiError!.trim()
        : isFailure
            ? 'AI could not finish this note.'
            : 'This note is still being processed.';

    return DecoratedBox(
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: accent.withValues(alpha: 0.24)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (isWorking)
                  SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.1,
                      valueColor: AlwaysStoppedAnimation<Color>(accent),
                    ),
                  )
                else
                  Icon(Icons.error_outline_rounded, color: accent, size: 18),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    title,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: accent,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              message,
              style: theme.textTheme.bodyMedium?.copyWith(height: 1.45),
            ),
            if (isFailure) ...[
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerRight,
                child: ElevatedButton(
                  onPressed: () async {
                    await ref.read(aiNoteProcessorProvider).queueAndProcess(widget.note.id);
                    if (!mounted) return;
                    ScaffoldMessenger.of(this.context).showSnackBar(
                      const SnackBar(
                        content: Text('Retrying AI for this note.'),
                        behavior: SnackBarBehavior.floating,
                      ),
                    );
                    Navigator.of(this.context).pop();
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primary,
                    foregroundColor: Colors.black,
                  ),
                  child: const Text('Retry AI'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildNoteBlock(
    BuildContext context, {
    required String label,
    required String content,
    Widget? trailing,
  }) {
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: theme.colorScheme.outline.withValues(alpha: 0.2)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  label,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: AppTheme.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Spacer(),
                if (trailing != null) trailing,
              ],
            ),
            const SizedBox(height: 8),
            Text(
              content.trim().isEmpty ? 'No text available.' : content.trim(),
              style: theme.textTheme.bodyMedium?.copyWith(height: 1.45),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmSelected(List<AiSuggestionEntry> visibleSuggestions) async {
    setState(() => _isSubmitting = true);
    final executor = ref.read(aiSuggestionExecutorProvider);
    var appliedCount = 0;
    var lastMessage = 'Suggestions updated.';

    for (final suggestion in visibleSuggestions) {
      if (!_selectedIds.contains(suggestion.id)) continue;
      final result = await executor.applySuggestion(suggestion);
      if (result.applied) appliedCount++;
      lastMessage = result.message;
    }

    if (!mounted) return;
    setState(() {
      _isSubmitting = false;
      if (appliedCount > 0) {
        _selectedIds.clear();
      }
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(appliedCount > 0 ? '$appliedCount applied. $lastMessage' : lastMessage),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _rejectSuggestions(List<int> ids) async {
    await ref.read(aiRepositoryProvider).rejectSuggestions(ids);
    if (!mounted) return;
    setState(() {
      _selectedIds.removeAll(ids);
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Suggestions rejected.'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _showEditSuggestionSheet(
    BuildContext context,
    AiSuggestionEntry suggestion,
  ) async {
    final titleController = TextEditingController(text: suggestion.title);
    final detailsController = TextEditingController(text: suggestion.details ?? '');
    final categoryController =
        TextEditingController(text: suggestion.category ?? '');
    var dueAt = suggestion.dueAt;
    var startAt = suggestion.startAt;
    var endAt = suggestion.endAt;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                16,
                16,
                MediaQuery.of(context).viewInsets.bottom + 24,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Edit Suggestion',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: titleController,
                    decoration: const InputDecoration(labelText: 'Title'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: detailsController,
                    decoration: const InputDecoration(labelText: 'Details'),
                    maxLines: 2,
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: categoryController,
                    decoration: const InputDecoration(labelText: 'Category'),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _DateChip(
                        label: dueAt == null ? 'Set due date' : _formatDateTime(dueAt),
                        onTap: () async {
                          final picked = await _pickDateTime(context, dueAt);
                          if (picked != null) {
                            setSheetState(() => dueAt = picked);
                          }
                        },
                      ),
                      _DateChip(
                        label:
                            startAt == null ? 'Set start' : _formatDateTime(startAt),
                        onTap: () async {
                          final picked = await _pickDateTime(context, startAt);
                          if (picked != null) {
                            setSheetState(() => startAt = picked);
                          }
                        },
                      ),
                      _DateChip(
                        label: endAt == null ? 'Set end' : _formatDateTime(endAt),
                        onTap: () async {
                          final picked = await _pickDateTime(context, endAt);
                          if (picked != null) {
                            setSheetState(() => endAt = picked);
                          }
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Cancel'),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        onPressed: () async {
                          await ref.read(aiRepositoryProvider).updateSuggestionDraft(
                                suggestionId: suggestion.id,
                                title: titleController.text.trim(),
                                details: detailsController.text.trim().isEmpty
                                    ? null
                                    : detailsController.text.trim(),
                                category: categoryController.text.trim().isEmpty
                                    ? null
                                    : categoryController.text.trim(),
                                dueAt: dueAt,
                                startAt: startAt,
                                endAt: endAt,
                              );
                          if (!mounted) return;
                          Navigator.of(this.context).pop();
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.primary,
                          foregroundColor: Colors.black,
                        ),
                        child: const Text('Save'),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Future<DateTime?> _pickDateTime(
    BuildContext context,
    DateTime? initial,
  ) async {
    final now = initial ?? DateTime.now();
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (pickedDate == null || !mounted) return null;
    final pickedTime = await showTimePicker(
      context: this.context,
      initialTime: TimeOfDay.fromDateTime(now),
    );
    if (pickedTime == null) {
      return DateTime(pickedDate.year, pickedDate.month, pickedDate.day);
    }
    return DateTime(
      pickedDate.year,
      pickedDate.month,
      pickedDate.day,
      pickedTime.hour,
      pickedTime.minute,
    );
  }

  static String _formatSchedule(AiSuggestionEntry suggestion) {
    if (suggestion.startAt != null && suggestion.endAt != null) {
      return '${_formatDateTime(suggestion.startAt)} - ${_formatDateTime(suggestion.endAt)}';
    }
    if (suggestion.startAt != null) {
      return 'Starts ${_formatDateTime(suggestion.startAt)}';
    }
    if (suggestion.dueAt != null) {
      return 'Due ${_formatDateTime(suggestion.dueAt)}';
    }
    return '';
  }

  static String _formatDateTime(DateTime? dateTime) {
    if (dateTime == null) return '';
    final date = '${dateTime.year}-${dateTime.month.toString().padLeft(2, '0')}-${dateTime.day.toString().padLeft(2, '0')}';
    final time = '${dateTime.hour.toString().padLeft(2, '0')}:${dateTime.minute.toString().padLeft(2, '0')}';
    return '$date $time';
  }
}

class _TagPill extends StatelessWidget {
  final String text;

  const _TagPill({required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: AppTheme.primary.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: AppTheme.primary,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _DateChip extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _DateChip({
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.24),
          ),
        ),
        child: Text(label),
      ),
    );
  }
}
