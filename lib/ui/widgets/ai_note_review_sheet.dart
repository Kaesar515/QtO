import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mind_flow/ai/ai_note_status.dart';
import 'package:mind_flow/ai/application/ai_cooling_status.dart';
import 'package:mind_flow/ai/application/ai_note_processor.dart';
import 'package:mind_flow/ai/application/ai_runtime_control.dart';
import 'package:mind_flow/ai/application/ai_runtime_manager.dart';
import 'package:mind_flow/ai/application/ai_suggestion_executor.dart';
import 'package:mind_flow/ai/application/ai_work_scheduler.dart';
import 'package:mind_flow/ai/domain/entities/ai_category.dart';
import 'package:mind_flow/ai/domain/entities/ai_suggestion_draft.dart';
import 'package:mind_flow/database/ai_repository.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/diagnostics/app_diagnostics.dart';
import 'package:mind_flow/l10n/app_l10n.dart';
import 'package:mind_flow/l10n/app_localizations.dart';
import 'package:mind_flow/theme/app_theme.dart';
import 'package:mind_flow/ui/components/app_dialog_shell.dart';
import 'package:mind_flow/ui/components/app_top_notification.dart';
import 'package:mind_flow/ui/state/ai_note_activity_presentation.dart';
import 'package:mind_flow/ui/widgets/ai_content_report_dialog.dart';
import 'package:mind_flow/ui/widgets/ai_review_bulk_actions.dart';
import 'package:mind_flow/ui/widgets/slow_pulse_indicator.dart';

final noteSuggestionsProvider = StreamProvider.autoDispose
    .family<List<AiSuggestionEntry>, ({int noteId, int noteRevision})>(
        (ref, args) {
  return ref
      .watch(aiRepositoryProvider)
      .watchSuggestionsForNoteRevision(args.noteId, args.noteRevision);
});

class AiNoteReviewSheet extends ConsumerStatefulWidget {
  final Note note;
  final int? noteRevisionOverride;
  final ScrollController? scrollController;

  const AiNoteReviewSheet({
    super.key,
    required this.note,
    this.noteRevisionOverride,
    this.scrollController,
  });

  @override
  ConsumerState<AiNoteReviewSheet> createState() => _AiNoteReviewSheetState();
}

class _AiNoteReviewSheetState extends ConsumerState<AiNoteReviewSheet> {
  final Set<int> _selectedIds = <int>{};
  bool _showOriginal = false;
  bool _isSubmitting = false;

  @override
  Widget build(BuildContext context) {
    final suggestionsAsync = ref.watch(
      noteSuggestionsProvider(
        (
          noteId: widget.note.id,
          noteRevision: widget.noteRevisionOverride ?? widget.note.aiRevision,
        ),
      ),
    );
    final theme = Theme.of(context);
    final l10n = appL10n(context);
    final coolingStatus = ref.watch(aiCoolingStatusProvider);
    final queueStatus = ref.watch(aiNoteQueueStatusProvider).valueOrNull;
    final workStatus = ref.watch(aiRuntimeWorkStatusProvider).valueOrNull;
    final runtimeControlStatus =
        ref.watch(aiRuntimeControlStatusProvider).valueOrNull ??
            const AiRuntimeControlStatus(
              residency: AiRuntimeResidency.loaded,
              backgroundQueuePaused: false,
            );

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        child: suggestionsAsync.when(
          data: (suggestions) {
            final shouldShowStatusBanner =
                widget.note.aiStatus == AiNoteStatus.failed ||
                    widget.note.aiStatus == AiNoteStatus.queued ||
                    widget.note.aiStatus == AiNoteStatus.processing ||
                    widget.note.aiStatus == AiNoteStatus.retrying;
            _selectedIds.removeWhere(
              (id) => !suggestions.any((item) => item.id == id),
            );
            final hasSuggestions = suggestions.isNotEmpty;
            final allSelected =
                hasSuggestions && _selectedIds.length == suggestions.length;
            final canSubmit = _selectedIds.isNotEmpty && !_isSubmitting;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: CustomScrollView(
                    controller: widget.scrollController,
                    slivers: [
                      SliverToBoxAdapter(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Center(
                              child: Container(
                                width: 44,
                                height: 4,
                                decoration: BoxDecoration(
                                  color: theme.colorScheme.onSurface.withValues(
                                    alpha: 0.12,
                                  ),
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
                            if (shouldShowStatusBanner) ...[
                              _buildAiStatusBanner(
                                context,
                                coolingStatus: coolingStatus,
                                runtimeControlStatus: runtimeControlStatus,
                                queueStatus: queueStatus,
                                workStatus: workStatus,
                              ),
                              const SizedBox(height: 12),
                            ],
                            _buildNoteBlock(
                              context,
                              label: _showOriginal
                                  ? l10n.aiReviewOriginalNote
                                  : l10n.aiReviewRefinedNote,
                              content: _showOriginal ||
                                      widget.note.refinedText == null
                                  ? widget.note.originalText
                                  : widget.note.refinedText!,
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (widget.note.refinedText
                                          ?.trim()
                                          .isNotEmpty ==
                                      true)
                                    IconButton(
                                      key: const ValueKey(
                                        'ai-note-review-report',
                                      ),
                                      onPressed: _reportRefinedNoteOutput,
                                      tooltip: localizedText(
                                        context,
                                        en: 'Report AI output',
                                        ar: 'الإبلاغ عن مخرجات الذكاء الاصطناعي',
                                        de: 'KI-Ausgabe melden',
                                        ru: 'Пожаловаться на ответ ИИ',
                                      ),
                                      icon: const Icon(Icons.flag_outlined),
                                    ),
                                  IconButton(
                                    onPressed: widget.note.refinedText == null
                                        ? null
                                        : () => setState(
                                              () => _showOriginal =
                                                  !_showOriginal,
                                            ),
                                    tooltip: _showOriginal
                                        ? l10n.aiReviewShowRefinedNote
                                        : l10n.aiReviewShowOriginalNote,
                                    icon: Icon(
                                      _showOriginal
                                          ? Icons.visibility_off_outlined
                                          : Icons.visibility_outlined,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                if (widget.note.aiPrimaryCategory != null)
                                  _TagPill(
                                      text: widget.note.aiPrimaryCategory!),
                                const Spacer(),
                                Text(
                                  suggestions.isEmpty
                                      ? l10n.aiReviewNoSuggestions
                                      : l10n.aiReviewSuggestionCount(
                                          suggestions.length,
                                        ),
                                  style: theme.textTheme.bodySmall,
                                ),
                              ],
                            ),
                            if (hasSuggestions) ...[
                              const SizedBox(height: 10),
                              LayoutBuilder(
                                builder: (context, constraints) {
                                  final selectionPill = _selectedIds
                                              .isNotEmpty ||
                                          allSelected
                                      ? Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 6,
                                          ),
                                          decoration: BoxDecoration(
                                            color: AppTheme.primary.withValues(
                                              alpha: 0.08,
                                            ),
                                            borderRadius:
                                                BorderRadius.circular(999),
                                            border: Border.all(
                                              color: AppTheme.primary
                                                  .withValues(alpha: 0.18),
                                            ),
                                          ),
                                          child: Text(
                                            allSelected
                                                ? l10n.aiReviewAllSelected
                                                : l10n.aiReviewSelectedCount(
                                                    _selectedIds.length,
                                                  ),
                                            style: theme.textTheme.bodySmall
                                                ?.copyWith(
                                              color: theme.colorScheme.onSurface
                                                  .withValues(alpha: 0.72),
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        )
                                      : null;
                                  final controlRow = Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      InkWell(
                                        key: const ValueKey(
                                          'review-select-all-checkbox',
                                        ),
                                        onTap: _isSubmitting
                                            ? null
                                            : () => _toggleAllSuggestions(
                                                  suggestions,
                                                ),
                                        borderRadius: BorderRadius.circular(12),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Checkbox(
                                              value: allSelected,
                                              onChanged: _isSubmitting
                                                  ? null
                                                  : (_) =>
                                                      _toggleAllSuggestions(
                                                        suggestions,
                                                      ),
                                              activeColor: AppTheme.primary,
                                            ),
                                            Text(
                                              l10n.aiReviewReviewAll,
                                              style: theme.textTheme.bodyMedium
                                                  ?.copyWith(
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      IconButton(
                                        key: const ValueKey(
                                          'review-clear-selection-button',
                                        ),
                                        tooltip: l10n.aiReviewClearSelection,
                                        onPressed: _selectedIds.isEmpty ||
                                                _isSubmitting
                                            ? null
                                            : _clearSelection,
                                        icon: const Icon(
                                          Icons.deselect_rounded,
                                        ),
                                      ),
                                    ],
                                  );
                                  final useStackedLayout =
                                      constraints.maxWidth < 380 &&
                                          selectionPill != null;
                                  if (useStackedLayout) {
                                    return Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        controlRow,
                                        const SizedBox(height: 8),
                                        Align(
                                          alignment: Alignment.centerRight,
                                          child: selectionPill,
                                        ),
                                      ],
                                    );
                                  }
                                  return Row(
                                    children: [
                                      Expanded(child: controlRow),
                                      if (selectionPill != null) ...[
                                        const SizedBox(width: 8),
                                        selectionPill,
                                      ],
                                    ],
                                  );
                                },
                              ),
                            ],
                            if (widget.note.aiDecisionReason
                                    ?.trim()
                                    .isNotEmpty ==
                                true) ...[
                              const SizedBox(height: 10),
                              DecoratedBox(
                                decoration: BoxDecoration(
                                  color:
                                      AppTheme.primary.withValues(alpha: 0.08),
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: AppTheme.primary
                                        .withValues(alpha: 0.18),
                                  ),
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.all(12),
                                  child: Text(
                                    widget.note.aiDecisionReason!.trim(),
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      height: 1.45,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                            const SizedBox(height: 14),
                            if (suggestions.isEmpty)
                              Center(
                                child: Padding(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 24),
                                  child: Text(
                                    widget.note.aiDecisionReason
                                                ?.trim()
                                                .isNotEmpty ==
                                            true
                                        ? widget.note.aiDecisionReason!.trim()
                                        : l10n.aiReviewNoActiveSuggestions,
                                    textAlign: TextAlign.center,
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      color: theme.colorScheme.onSurface
                                          .withValues(alpha: 0.56),
                                    ),
                                  ),
                                ),
                              )
                            else
                              Column(
                                children: [
                                  for (var index = 0;
                                      index < suggestions.length;
                                      index++) ...[
                                    if (index > 0) const SizedBox(height: 10),
                                    _buildSuggestionCard(
                                      context,
                                      theme: theme,
                                      l10n: l10n,
                                      suggestion: suggestions[index],
                                      isSelected: _selectedIds.contains(
                                        suggestions[index].id,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            const SizedBox(height: 16),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                AiReviewBulkActions(
                  isSubmitting: _isSubmitting,
                  canSubmit: canSubmit,
                  onDelete: () => _rejectSuggestions(_selectedIds.toList()),
                  onAddSelected: () => _confirmSelected(suggestions),
                  onAddAndClearRest: () =>
                      _confirmSelectedAndDismissRest(suggestions),
                ),
              ],
            );
          },
          loading: () => const Center(
            child: CircularProgressIndicator(color: AppTheme.primary),
          ),
          error: (error, _) => Center(
            child: Text(
              l10n.aiReviewErrorLoadingSuggestions(error.toString()),
            ),
          ),
        ),
      ),
    );
  }

  bool _suggestionWasRecovered(AiSuggestionEntry suggestion) {
    final metadata = AiSuggestionDraft.decodeMetadataJson(
      suggestion.metadataJson,
    );
    return metadata['recovered_action_suggestions'] == true;
  }

  Future<void> _reportRefinedNoteOutput() async {
    final output = widget.note.refinedText?.trim();
    if (output == null || output.isEmpty) return;

    final revision = widget.noteRevisionOverride ?? widget.note.aiRevision;
    final job = await ref.read(aiRepositoryProvider).getJobForNoteRevision(
          noteId: widget.note.id,
          noteRevision: revision,
        );
    if (!mounted) return;
    final recordedModel = job?.modelName?.trim();
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AiContentReportDialog(
        aiOutput: output,
        modelName: recordedModel?.isNotEmpty == true
            ? recordedModel!
            : 'not_recorded_per_note',
      ),
    );
  }

  Widget _buildSuggestionCard(
    BuildContext context, {
    required ThemeData theme,
    required AppLocalizations l10n,
    required AiSuggestionEntry suggestion,
    required bool isSelected,
  }) {
    final recoveredSuggestion = _suggestionWasRecovered(suggestion);
    final languageCode = Localizations.localeOf(context).languageCode;
    final localizedTitle = localizedAiSuggestionTitle(
      suggestion.title,
      kind: suggestion.kind,
      category: suggestion.category,
      languageCode: languageCode,
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isSelected
              ? AppTheme.primary.withValues(alpha: 0.5)
              : theme.colorScheme.outline.withValues(alpha: 0.22),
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
                        localizedTitle,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _TagPill(
                            text: localizedAiSuggestionDescriptor(
                              suggestion.kind,
                              languageCode: languageCode,
                            ),
                          ),
                          if (suggestion.category != null)
                            _TagPill(
                              text: localizedAiSuggestionDescriptor(
                                suggestion.category!,
                                languageCode: languageCode,
                              ),
                            ),
                          if (recoveredSuggestion)
                            _TagPill(text: l10n.aiReviewRecovered),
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
                          _formatSchedule(l10n, suggestion),
                          style: theme.textTheme.bodySmall?.copyWith(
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
                IconButton(
                  key: ValueKey('review-dismiss-${suggestion.id}'),
                  tooltip: l10n.aiReviewDismissSuggestion,
                  onPressed: () => _rejectSuggestions([suggestion.id]),
                  icon: const Icon(Icons.delete_outline_rounded),
                ),
                const SizedBox(width: 4),
                IconButton(
                  key: ValueKey('review-edit-${suggestion.id}'),
                  tooltip: l10n.aiReviewEditSuggestion,
                  onPressed: () => _showEditSuggestionSheet(
                    context,
                    suggestion,
                  ),
                  icon: const Icon(Icons.edit_outlined),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAiStatusBanner(
    BuildContext context, {
    required AiCoolingStatus coolingStatus,
    required AiRuntimeControlStatus runtimeControlStatus,
    required AiNoteQueueStatus? queueStatus,
    required AiWorkSchedulerStatus? workStatus,
  }) {
    final theme = Theme.of(context);
    final l10n = appL10n(context);
    final presentation = deriveAiNoteActivityPresentation(
      context,
      note: widget.note,
      coolingStatus: coolingStatus,
      runtimeControlStatus: runtimeControlStatus,
      queueStatus: queueStatus,
      workStatus: workStatus,
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        color: presentation.accent.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: presentation.accent.withValues(alpha: 0.24)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (presentation.showPulse)
                  SlowPulseIndicator(
                    color: presentation.accent,
                    size: 8,
                    haloSize: 18,
                  )
                else
                  Icon(
                    presentation.icon,
                    color: presentation.accent,
                    size: 18,
                  ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    presentation.title,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: presentation.accent,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              presentation.message,
              style: theme.textTheme.bodyMedium?.copyWith(height: 1.45),
            ),
            if (presentation.showsFailureActions) ...[
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () async {
                      unawaited(
                        AppDiagnosticsService.instance.logEvent(
                          scope: 'ui.ai_review',
                          event: 'dismiss_note_ai_failure',
                          data: <String, Object?>{
                            'noteId': widget.note.id,
                            'noteRevision': widget.note.aiRevision,
                            'titleChars': widget.note.title.length,
                          },
                        ),
                      );
                      await ref.read(aiRepositoryProvider).dismissNoteActivity(
                            noteId: widget.note.id,
                            expectedRevision: widget.note.aiRevision,
                          );
                      if (!mounted) return;
                      Navigator.of(this.context).pop();
                    },
                    child: Text(l10n.aiReviewDismiss),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    onPressed: () async {
                      unawaited(
                        AppDiagnosticsService.instance.logEvent(
                          scope: 'ui.ai_review',
                          event: 'retry_note_ai',
                          data: <String, Object?>{
                            'noteId': widget.note.id,
                            'noteRevision': widget.note.aiRevision,
                            'titleChars': widget.note.title.length,
                          },
                        ),
                      );
                      await ref
                          .read(aiNoteProcessorProvider)
                          .queueAndProcess(widget.note.id);
                      if (!mounted) return;
                      AppTopNotification.show(
                        this.context,
                        message: l10n.aiReviewRetryingNote,
                        tone: AppTopNotificationTone.info,
                      );
                      Navigator.of(this.context).pop();
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primary,
                      foregroundColor: Colors.black,
                    ),
                    child: Text(l10n.aiReviewRetryAi),
                  ),
                ],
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
        border:
            Border.all(color: theme.colorScheme.outline.withValues(alpha: 0.2)),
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
              content.trim().isEmpty
                  ? appL10n(context).aiReviewNoTextAvailable
                  : content.trim(),
              style: theme.textTheme.bodyMedium?.copyWith(height: 1.45),
            ),
          ],
        ),
      ),
    );
  }

  void _selectAllSuggestions(List<AiSuggestionEntry> suggestions) {
    setState(() {
      _selectedIds
        ..clear()
        ..addAll(suggestions.map((item) => item.id));
    });
  }

  void _toggleAllSuggestions(List<AiSuggestionEntry> suggestions) {
    final allSelected =
        suggestions.isNotEmpty && _selectedIds.length == suggestions.length;
    if (allSelected) {
      _clearSelection();
      return;
    }
    _selectAllSuggestions(suggestions);
  }

  void _clearSelection() {
    setState(_selectedIds.clear);
  }

  Future<void> _confirmSelected(
    List<AiSuggestionEntry> suggestions, {
    bool dismissRest = false,
  }) async {
    final selectedSuggestions = suggestions
        .where((suggestion) => _selectedIds.contains(suggestion.id))
        .toList(growable: false);
    final rejectedSuggestionIds = dismissRest
        ? suggestions
            .where((suggestion) => !_selectedIds.contains(suggestion.id))
            .map((suggestion) => suggestion.id)
            .toList(growable: false)
        : const <int>[];
    unawaited(
      AppDiagnosticsService.instance.logEvent(
        scope: 'ui.ai_review',
        event: 'confirm_selected_suggestions',
        data: <String, Object?>{
          'noteId': widget.note.id,
          'noteRevision': widget.noteRevisionOverride ?? widget.note.aiRevision,
          'selectedSuggestionIds': selectedSuggestions
              .map((item) => item.id)
              .toList(growable: false),
          'selectedKinds': selectedSuggestions
              .map((item) => item.kind)
              .toList(growable: false),
          'dismissRest': dismissRest,
          'dismissedSuggestionIds': rejectedSuggestionIds,
        },
      ),
    );
    setState(() => _isSubmitting = true);
    final executor = ref.read(aiSuggestionExecutorProvider);
    var appliedCount = 0;
    final l10n = appL10n(context);
    var lastMessage = l10n.aiReviewSuggestionsUpdated;

    for (final suggestion in selectedSuggestions) {
      if (!_selectedIds.contains(suggestion.id)) continue;
      final result = await executor.applySuggestion(suggestion);
      if (result.applied) appliedCount++;
      lastMessage = result.message;
    }

    if (dismissRest && rejectedSuggestionIds.isNotEmpty) {
      await ref
          .read(aiRepositoryProvider)
          .trashSuggestions(rejectedSuggestionIds);
    }

    if (!mounted) return;
    setState(() {
      _isSubmitting = false;
      _selectedIds.clear();
    });
    AppTopNotification.show(
      context,
      message: appliedCount > 0
          ? l10n.aiReviewAppliedMessage(
              appliedCount,
              lastMessage,
            )
          : lastMessage,
      tone: AppTopNotificationTone.success,
    );
  }

  Future<void> _confirmSelectedAndDismissRest(
    List<AiSuggestionEntry> suggestions,
  ) {
    return _confirmSelected(
      suggestions,
      dismissRest: true,
    );
  }

  Future<void> _rejectSuggestions(List<int> ids) async {
    unawaited(
      AppDiagnosticsService.instance.logEvent(
        scope: 'ui.ai_review',
        event: 'dismiss_suggestions',
        data: <String, Object?>{
          'noteId': widget.note.id,
          'noteRevision': widget.noteRevisionOverride ?? widget.note.aiRevision,
          'suggestionIds': ids,
        },
      ),
    );
    await ref.read(aiRepositoryProvider).trashSuggestions(ids);
    if (!mounted) return;
    setState(() {
      _selectedIds.removeAll(ids);
    });
    AppTopNotification.show(
      context,
      message: appL10n(context).aiReviewSuggestionsRejected,
      tone: AppTopNotificationTone.info,
      actionLabel: localizedText(
        context,
        en: 'Undo',
        ar: 'تراجع',
        de: 'Rückgängig',
        ru: 'Отменить',
      ),
      onActionPressed: () {
        for (final id in ids) {
          ref.read(aiRepositoryProvider).restoreTrashedSuggestion(id);
        }
      },
    );
  }

  Future<void> _showEditSuggestionSheet(
    BuildContext context,
    AiSuggestionEntry suggestion,
  ) async {
    unawaited(
      AppDiagnosticsService.instance.logEvent(
        scope: 'ui.ai_review',
        event: 'open_edit_suggestion',
        data: <String, Object?>{
          'noteId': widget.note.id,
          'noteRevision': widget.noteRevisionOverride ?? widget.note.aiRevision,
          'suggestionId': suggestion.id,
          'kind': suggestion.kind,
          'titleChars': suggestion.title.length,
          'detailsChars': suggestion.details?.length,
        },
      ),
    );
    final titleController = TextEditingController(text: suggestion.title);
    final detailsController =
        TextEditingController(text: suggestion.details ?? '');
    final categoryController =
        TextEditingController(text: suggestion.category ?? '');
    var dueAt = suggestion.dueAt;
    var startAt = suggestion.startAt;
    var endAt = suggestion.endAt;

    try {
      await showDialog<void>(
        context: context,
        builder: (dialogContext) {
          return StatefulBuilder(
            builder: (context, setDialogState) {
              return AppDialogShell(
                title: appL10n(context).aiReviewEditSuggestionTitle,
                icon: Icons.edit_outlined,
                maxWidth: 560,
                maxHeight: 680,
                child: SingleChildScrollView(
                  padding: EdgeInsets.only(
                    bottom: MediaQuery.viewInsetsOf(context).bottom,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextField(
                        controller: titleController,
                        decoration: InputDecoration(
                          labelText: appL10n(context).aiReviewFieldTitle,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: detailsController,
                        decoration: InputDecoration(
                          labelText: appL10n(context).aiReviewFieldDetails,
                        ),
                        maxLines: 2,
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: categoryController,
                        decoration: InputDecoration(
                          labelText: appL10n(context).aiReviewFieldCategory,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _DateChip(
                            label: dueAt == null
                                ? appL10n(context).aiReviewSetDueDate
                                : _formatDateTime(dueAt),
                            onTap: () async {
                              final picked =
                                  await _pickDateTime(context, dueAt);
                              if (picked != null) {
                                setDialogState(() => dueAt = picked);
                              }
                            },
                          ),
                          _DateChip(
                            label: startAt == null
                                ? appL10n(context).aiReviewSetStart
                                : _formatDateTime(startAt),
                            onTap: () async {
                              final picked =
                                  await _pickDateTime(context, startAt);
                              if (picked != null) {
                                setDialogState(() => startAt = picked);
                              }
                            },
                          ),
                          _DateChip(
                            label: endAt == null
                                ? appL10n(context).aiReviewSetEnd
                                : _formatDateTime(endAt),
                            onTap: () async {
                              final picked =
                                  await _pickDateTime(context, endAt);
                              if (picked != null) {
                                setDialogState(() => endAt = picked);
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
                            onPressed: () => Navigator.pop(dialogContext),
                            child: Text(appL10n(context).commonCancel),
                          ),
                          const SizedBox(width: 8),
                          FilledButton(
                            onPressed: () async {
                              await ref
                                  .read(aiRepositoryProvider)
                                  .updateSuggestionDraft(
                                    suggestionId: suggestion.id,
                                    title: titleController.text.trim(),
                                    details:
                                        detailsController.text.trim().isEmpty
                                            ? null
                                            : detailsController.text.trim(),
                                    category:
                                        categoryController.text.trim().isEmpty
                                            ? null
                                            : categoryController.text.trim(),
                                    dueAt: dueAt,
                                    startAt: startAt,
                                    endAt: endAt,
                                  );
                              if (!dialogContext.mounted) return;
                              Navigator.of(dialogContext).pop();
                            },
                            style: FilledButton.styleFrom(
                              backgroundColor: AppTheme.primary,
                              foregroundColor: Colors.black,
                            ),
                            child: Text(appL10n(context).commonSave),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      );
    } finally {
      titleController.dispose();
      detailsController.dispose();
      categoryController.dispose();
    }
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

  String _formatSchedule(
    AppLocalizations l10n,
    AiSuggestionEntry suggestion,
  ) {
    if (suggestion.startAt != null && suggestion.endAt != null) {
      return l10n.aiReviewDateRange(
        _formatDateTime(suggestion.startAt),
        _formatDateTime(suggestion.endAt),
      );
    }
    if (suggestion.startAt != null) {
      return l10n.aiReviewStartsAt(_formatDateTime(suggestion.startAt));
    }
    if (suggestion.dueAt != null) {
      return l10n.aiReviewDueAt(_formatDateTime(suggestion.dueAt));
    }
    return '';
  }

  static String _formatDateTime(DateTime? dateTime) {
    if (dateTime == null) return '';
    final date =
        '${dateTime.year}-${dateTime.month.toString().padLeft(2, '0')}-${dateTime.day.toString().padLeft(2, '0')}';
    final time =
        '${dateTime.hour.toString().padLeft(2, '0')}:${dateTime.minute.toString().padLeft(2, '0')}';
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
            color:
                Theme.of(context).colorScheme.outline.withValues(alpha: 0.24),
          ),
        ),
        child: Text(label),
      ),
    );
  }
}
