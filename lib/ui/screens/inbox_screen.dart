import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mind_flow/ai/ai_note_status.dart';
import 'package:mind_flow/ai/application/ai_suggestion_executor.dart';
import 'package:mind_flow/ai/application/ai_chat_service.dart';
import 'package:mind_flow/ai/application/ai_note_processor.dart';
import 'package:mind_flow/database/ai_repository.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/notes_repository.dart';
import 'package:mind_flow/diagnostics/app_diagnostics.dart';
import 'package:mind_flow/theme/app_theme.dart';
import 'package:mind_flow/ui/components/glass_card.dart';
import 'package:mind_flow/ui/widgets/ai_chat_sheet.dart';
import 'package:mind_flow/ui/widgets/ai_note_review_sheet.dart';
import 'package:mind_flow/ui/widgets/slow_pulse_indicator.dart';

final pendingSuggestionsProvider =
    StreamProvider.autoDispose<List<AiSuggestionEntry>>((ref) {
  return ref.watch(aiRepositoryProvider).watchPendingSuggestions();
});

final inboxNotesProvider = StreamProvider.autoDispose<List<Note>>((ref) {
  return ref.watch(notesRepositoryProvider).watchActiveNotes();
});

typedef CreateAiChatConversation = Future<int> Function();
typedef AiChatSheetBuilder = Widget Function(int conversationId);

final createAiChatConversationProvider = Provider<CreateAiChatConversation>((
  ref,
) {
  return ref.watch(aiChatServiceProvider).createConversation;
});

final aiChatSheetBuilderProvider = Provider<AiChatSheetBuilder>((ref) {
  return (conversationId) => AiChatSheet(initialConversationId: conversationId);
});

class InboxScreen extends ConsumerStatefulWidget {
  const InboxScreen({super.key, this.initialNoteId, this.initialNoteRevision});

  final int? initialNoteId;
  final int? initialNoteRevision;

  @override
  ConsumerState<InboxScreen> createState() => _InboxScreenState();
}

class _InboxScreenState extends ConsumerState<InboxScreen> {
  bool _handledInitialReview = false;

  @override
  Widget build(BuildContext context) {
    final ref = this.ref;
    final suggestionsAsync = ref.watch(pendingSuggestionsProvider);
    final notesAsync = ref.watch(inboxNotesProvider);
    final queueStatus = ref.watch(aiNoteQueueStatusProvider).valueOrNull;

    return Scaffold(
      body: SafeArea(
        child: suggestionsAsync.when(
          data: (suggestions) => notesAsync.when(
            data: (notes) =>
                _buildContent(context, ref, suggestions, notes, queueStatus),
            loading: () => const Center(
              child: CircularProgressIndicator(color: AppTheme.primary),
            ),
            error: (error, _) => Center(child: Text('Error: $error')),
          ),
          loading: () => const Center(
            child: CircularProgressIndicator(color: AppTheme.primary),
          ),
          error: (error, _) => Center(child: Text('Error: $error')),
        ),
      ),
      floatingActionButton: FloatingActionButton(
        heroTag: 'inbox-chat-fab',
        onPressed: () => _openChatSheet(context, ref),
        shape: const CircleBorder(),
        child: const Icon(Icons.chat_bubble_rounded, size: 28),
      ),
    );
  }

  Widget _buildContent(
    BuildContext context,
    WidgetRef ref,
    List<AiSuggestionEntry> suggestions,
    List<Note> notes,
    AiNoteQueueStatus? queueStatus,
  ) {
    final notesById = {for (final note in notes) note.id: note};
    final grouped = <int, List<AiSuggestionEntry>>{};
    for (final suggestion in suggestions) {
      grouped.putIfAbsent(suggestion.sourceNoteId, () => []).add(suggestion);
    }
    final activeAiNotes = notes
        .where(
          (note) =>
              _isInboxActivityStatus(note.aiStatus) &&
              !grouped.containsKey(note.id),
        )
        .toList(growable: false)
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    final retryableAiNotes = activeAiNotes
        .where(
          (note) =>
              note.aiStatus == AiNoteStatus.failed ||
              note.aiStatus == AiNoteStatus.retrying,
        )
        .length;
    _maybeOpenInitialReview(context, notesById);

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'AI Inbox',
                  style: TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.bold,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    _HeaderBadge(
                      icon: Icons.auto_awesome,
                      label: '${suggestions.length} Pending',
                      color: AppTheme.primary,
                    ),
                    if (activeAiNotes.isNotEmpty)
                      const _HeaderBadge(
                        icon: Icons.hourglass_top_rounded,
                        label: 'AI Active',
                        color: Colors.cyanAccent,
                      ),
                    if ((queueStatus?.queuedCount ?? 0) > 0 ||
                        (queueStatus?.activeCount ?? 0) > 0)
                      _HeaderBadge(
                        icon: Icons.queue_rounded,
                        label: _queueHeaderLabel(queueStatus),
                        color: Colors.cyanAccent,
                      ),
                    if (retryableAiNotes > 0)
                      _HeaderBadge(
                        icon: Icons.error_outline_rounded,
                        label: '$retryableAiNotes retryable',
                        color: Colors.redAccent,
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Text(
              'Review AI-detected tasks, routines, labels, and calendar handoffs before they change your workflow. Live note processing appears here too.',
              style: TextStyle(
                fontSize: 15,
                color: Theme.of(
                  context,
                ).colorScheme.onSurface.withValues(alpha: 0.56),
                height: 1.5,
              ),
            ),
          ),
        ),
        if ((queueStatus?.queuedCount ?? 0) > 0 ||
            (queueStatus?.activeCount ?? 0) > 0 ||
            retryableAiNotes > 0)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 14, 24, 0),
              child: _AiQueueStatusPanel(
                queueStatus: queueStatus,
                failedCount: retryableAiNotes,
              ),
            ),
          ),
        if (activeAiNotes.isEmpty && grouped.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(48),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.inbox_outlined,
                      size: 64,
                      color: Theme.of(
                        context,
                      ).colorScheme.onSurface.withValues(alpha: 0.24),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'All clear!',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurface.withValues(alpha: 0.4),
                          ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Write a note and the AI will queue live progress and suggestions here for review.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Theme.of(
                          context,
                        ).colorScheme.onSurface.withValues(alpha: 0.36),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          )
        else ...[
          if (activeAiNotes.isNotEmpty)
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(24, 22, 24, 0),
                child: _InboxSectionHeader(
                  icon: Icons.hourglass_top_rounded,
                  title: 'AI Activity',
                  subtitle:
                      'Queued, processing, retrying, and failed notes appear here directly.',
                ),
              ),
            ),
          if (activeAiNotes.isNotEmpty)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(24, 14, 24, 8),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate((context, index) {
                  final note = activeAiNotes[index];
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: _AiActivityCard(
                      note: note,
                      onOpenStatus: () => _openReviewSheet(context, ref, note),
                      onRetry: note.aiStatus == AiNoteStatus.failed ||
                              note.aiStatus == AiNoteStatus.retrying
                          ? () => _retryNoteAi(context, ref, note)
                          : null,
                      onDismiss: note.aiStatus == AiNoteStatus.failed ||
                              note.aiStatus == AiNoteStatus.retrying
                          ? () => _dismissNoteAiFailure(context, ref, note)
                          : null,
                    ),
                  );
                }, childCount: activeAiNotes.length),
              ),
            ),
          if (grouped.isNotEmpty)
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(24, 10, 24, 0),
                child: _InboxSectionHeader(
                  icon: Icons.pending_actions_rounded,
                  title: 'Pending Suggestions',
                  subtitle:
                      'Review AI-detected actions before they change your workflow.',
                ),
              ),
            ),
          if (grouped.isNotEmpty)
            SliverPadding(
              padding: const EdgeInsets.all(24),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate((context, index) {
                  final noteId = grouped.keys.elementAt(index);
                  final noteSuggestions = grouped[noteId]!;
                  final note = notesById[noteId];

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: GlassCard(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      note?.title ?? 'Note #$noteId',
                                      style: const TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '${noteSuggestions.length} pending suggestion${noteSuggestions.length == 1 ? '' : 's'}',
                                      style: TextStyle(
                                        color: Theme.of(context)
                                            .colorScheme
                                            .onSurface
                                            .withValues(alpha: 0.56),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (note != null)
                                TextButton(
                                  onPressed: () =>
                                      _openReviewSheet(context, ref, note),
                                  child: const Text('Review note'),
                                ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          for (final suggestion in noteSuggestions) ...[
                            _SuggestionRow(
                              suggestion: suggestion,
                              onConfirm: () =>
                                  _confirmSuggestion(context, ref, suggestion),
                              onReject: () =>
                                  _rejectSuggestion(ref, suggestion),
                            ),
                            if (suggestion != noteSuggestions.last)
                              Divider(
                                height: 20,
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurface.withValues(alpha: 0.08),
                              ),
                          ],
                        ],
                      ),
                    ),
                  );
                }, childCount: grouped.length),
              ),
            ),
        ],
        const SliverToBoxAdapter(child: SizedBox(height: 100)),
      ],
    );
  }

  Future<void> _confirmSuggestion(
    BuildContext context,
    WidgetRef ref,
    AiSuggestionEntry suggestion,
  ) async {
    final result = await ref
        .read(aiSuggestionExecutorProvider)
        .applySuggestion(suggestion);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(result.message),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _rejectSuggestion(
    WidgetRef ref,
    AiSuggestionEntry suggestion,
  ) async {
    await ref.read(aiRepositoryProvider).rejectSuggestions([suggestion.id]);
  }

  Future<void> _retryNoteAi(
    BuildContext context,
    WidgetRef ref,
    Note note,
  ) async {
    unawaited(
      ref.read(appDiagnosticsServiceProvider).logEvent(
        scope: 'ui.inbox',
        event: 'retry_note_ai',
        data: <String, Object?>{
          'noteId': note.id,
          'noteRevision': note.aiRevision,
          'titleChars': note.title.length,
        },
      ),
    );
    await ref.read(queueNoteAiProvider)(note.id);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('AI retry queued for "${note.title}"'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _dismissNoteAiFailure(
    BuildContext context,
    WidgetRef ref,
    Note note,
  ) async {
    unawaited(
      ref.read(appDiagnosticsServiceProvider).logEvent(
        scope: 'ui.inbox',
        event: 'dismiss_note_ai_failure',
        data: <String, Object?>{
          'noteId': note.id,
          'noteRevision': note.aiRevision,
          'titleChars': note.title.length,
        },
      ),
    );
    await ref.read(dismissNoteActivityProvider)(
      noteId: note.id,
      expectedRevision: note.aiRevision,
    );
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Dismissed AI activity for "${note.title}"'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _openReviewSheet(
    BuildContext context,
    WidgetRef ref,
    Note note, {
    int? noteRevisionOverride,
  }) {
    unawaited(
      ref.read(appDiagnosticsServiceProvider).logEvent(
        scope: 'ui.inbox',
        event: 'open_ai_review',
        data: <String, Object?>{
          'noteId': note.id,
          'noteRevision': noteRevisionOverride ?? note.aiRevision,
          'titleChars': note.title.length,
        },
      ),
    );
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (context) => FractionallySizedBox(
        heightFactor: 0.92,
        child: AiNoteReviewSheet(
          note: note,
          noteRevisionOverride: noteRevisionOverride,
        ),
      ),
    );
  }

  Future<void> _openChatSheet(BuildContext context, WidgetRef ref) async {
    final rememberedConversationId = ref.read(
      lastActiveChatConversationIdProvider,
    );
    final conversationId = rememberedConversationId ??
        await ref.read(createAiChatConversationProvider)();
    if (rememberedConversationId == null) {
      ref.read(lastActiveChatConversationIdProvider.notifier).state =
          conversationId;
    }
    if (!context.mounted) return;

    ref.read(aiChatSheetOpenProvider.notifier).state = true;
    await showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (context) => FractionallySizedBox(
        heightFactor: 0.92,
        child: ref.read(aiChatSheetBuilderProvider)(conversationId),
      ),
    );
    ref.read(aiChatSheetOpenProvider.notifier).state = false;
  }

  void _maybeOpenInitialReview(BuildContext context, Map<int, Note> notesById) {
    if (_handledInitialReview || widget.initialNoteId == null) {
      return;
    }
    final note = notesById[widget.initialNoteId!];
    _handledInitialReview = true;
    if (note == null) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      _openReviewSheet(
        context,
        ref,
        note,
        noteRevisionOverride: widget.initialNoteRevision,
      );
    });
  }
}

bool _isInboxActivityStatus(String status) {
  return status == AiNoteStatus.queued ||
      status == AiNoteStatus.processing ||
      status == AiNoteStatus.retrying ||
      status == AiNoteStatus.failed;
}

String _queueHeaderLabel(AiNoteQueueStatus? status) {
  final activeCount = status?.activeCount ?? 0;
  final queuedCount = status?.queuedCount ?? 0;
  final stage = _queueStageLabel(status?.activeStage);
  if (activeCount > 0 && stage.isNotEmpty) {
    return '$stage, queued $queuedCount';
  }
  if (activeCount > 0) {
    return 'Processing $activeCount, queued $queuedCount';
  }
  return 'Queued $queuedCount';
}

String _queueStageLabel(String? stage) {
  final normalized = stage?.trim();
  if (normalized == null || normalized.isEmpty) {
    return '';
  }
  return normalized
      .split('_')
      .where((part) => part.isNotEmpty)
      .map((part) => '${part[0].toUpperCase()}${part.substring(1)}')
      .join(' ');
}

String _queueElapsedLabel(int? elapsedMs) {
  if (elapsedMs == null || elapsedMs < 0) {
    return '';
  }
  final seconds = elapsedMs ~/ 1000;
  if (seconds < 60) {
    return '${seconds}s';
  }
  final minutes = seconds ~/ 60;
  final remainingSeconds = seconds % 60;
  return '${minutes}m ${remainingSeconds}s';
}

class _AiQueueStatusPanel extends StatelessWidget {
  const _AiQueueStatusPanel({
    required this.queueStatus,
    required this.failedCount,
  });

  final AiNoteQueueStatus? queueStatus;
  final int failedCount;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final processing = queueStatus?.activeCount ?? 0;
    final queued = queueStatus?.queuedCount ?? 0;
    final maxQueued = queueStatus?.maxQueuedCount ?? 0;
    final pauseReason = queueStatus?.pauseReason?.trim();
    final activeNoteId = queueStatus?.activeNoteId;
    final activeStage = _queueStageLabel(queueStatus?.activeStage);
    final elapsed = _queueElapsedLabel(queueStatus?.activeElapsedMs);
    final activeAttempt = queueStatus?.activeAttempt;
    final activeModel =
        queueStatus?.activeModelDisplayName?.trim().isNotEmpty == true
            ? queueStatus!.activeModelDisplayName!.trim()
            : queueStatus?.activeModelFileName?.trim();
    final queuedIds = queueStatus?.queuedNoteIds ?? const <int>[];
    final nextIds = queuedIds.take(4).map((id) => '#$id').join(', ');
    final statusText = [
      'Processing $processing',
      'queued $queued${maxQueued > 0 ? '/$maxQueued' : ''}',
      if (failedCount > 0) '$failedCount retryable',
    ].join(' | ');

    return GlassCard(
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.memory_rounded, color: AppTheme.primary, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'AI note queue',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  statusText,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.74),
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (activeNoteId != null) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _QueueDetailChip(
                        label:
                            'Active #$activeNoteId${activeStage.isNotEmpty ? ' - $activeStage' : ''}',
                      ),
                      if (activeAttempt != null)
                        _QueueDetailChip(label: 'Attempt ${activeAttempt + 1}'),
                      if (elapsed.isNotEmpty)
                        _QueueDetailChip(label: 'Elapsed $elapsed'),
                    ],
                  ),
                ],
                if (activeModel != null && activeModel.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    'Model: $activeModel',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurface.withValues(
                        alpha: 0.58,
                      ),
                    ),
                  ),
                ],
                if (nextIds.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Next: $nextIds${queuedIds.length > 4 ? '...' : ''}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurface.withValues(
                        alpha: 0.58,
                      ),
                    ),
                  ),
                ],
                if (pauseReason != null && pauseReason.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Paused for: $pauseReason',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurface.withValues(
                        alpha: 0.58,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _QueueDetailChip extends StatelessWidget {
  const _QueueDetailChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: AppTheme.primary.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppTheme.primary.withValues(alpha: 0.2)),
      ),
      child: Text(
        label,
        style: theme.textTheme.labelSmall?.copyWith(
          color: theme.colorScheme.onSurface.withValues(alpha: 0.82),
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _HeaderBadge extends StatelessWidget {
  const _HeaderBadge({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.22)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 14),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}

class _InboxSectionHeader extends StatelessWidget {
  const _InboxSectionHeader({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 18, color: AppTheme.primary),
            const SizedBox(width: 10),
            Text(
              title,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          subtitle,
          style: TextStyle(
            color: Theme.of(
              context,
            ).colorScheme.onSurface.withValues(alpha: 0.6),
            height: 1.45,
          ),
        ),
      ],
    );
  }
}

class _AiActivityCard extends StatelessWidget {
  const _AiActivityCard({
    required this.note,
    required this.onOpenStatus,
    this.onRetry,
    this.onDismiss,
  });

  final Note note;
  final VoidCallback onOpenStatus;
  final VoidCallback? onRetry;
  final VoidCallback? onDismiss;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isFailure = note.aiStatus == AiNoteStatus.failed;
    final isRetryable = isFailure || note.aiStatus == AiNoteStatus.retrying;
    final isWorking = note.aiStatus == AiNoteStatus.processing ||
        note.aiStatus == AiNoteStatus.queued;
    final accent = isRetryable
        ? Colors.redAccent
        : isWorking
            ? AppTheme.primary
            : theme.colorScheme.onSurface;
    final statusTitle = switch (note.aiStatus) {
      AiNoteStatus.failed => 'AI needs another try',
      AiNoteStatus.retrying => 'AI is waiting for retry',
      AiNoteStatus.processing => 'AI is working on this note',
      AiNoteStatus.queued => 'AI is queued',
      _ => 'AI status',
    };
    final message = note.aiError?.trim().isNotEmpty == true
        ? note.aiError!.trim()
        : isFailure
            ? 'AI could not finish this note.'
            : 'This note is still being processed in the background.';
    final preview = _previewText(note);

    return GlassCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: isWorking
                    ? SlowPulseIndicator(color: accent, size: 8, haloSize: 18)
                    : Icon(
                        Icons.error_outline_rounded,
                        color: accent,
                        size: 20,
                      ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      note.title,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      statusTitle,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: accent,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            message,
            style: theme.textTheme.bodyMedium?.copyWith(height: 1.45),
          ),
          if (preview != null) ...[
            const SizedBox(height: 12),
            Text(
              preview,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.66),
                height: 1.5,
              ),
            ),
          ],
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(onPressed: onOpenStatus, child: const Text('Review')),
              if (onDismiss != null) ...[
                const SizedBox(width: 8),
                TextButton(onPressed: onDismiss, child: const Text('Dismiss')),
              ],
              if (onRetry != null) ...[
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: onRetry,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.redAccent,
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('Retry AI'),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  String? _previewText(Note note) {
    final candidate = (note.refinedText?.trim().isNotEmpty == true
            ? note.refinedText!.trim()
            : note.originalText.trim())
        .replaceAll('\n', ' ')
        .trim();
    if (candidate.isEmpty) {
      return null;
    }
    return candidate;
  }
}

class _SuggestionRow extends StatelessWidget {
  final AiSuggestionEntry suggestion;
  final VoidCallback onConfirm;
  final VoidCallback onReject;

  const _SuggestionRow({
    required this.suggestion,
    required this.onConfirm,
    required this.onReject,
  });

  @override
  Widget build(BuildContext context) {
    final isEvent = suggestion.kind == 'event';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: (isEvent ? Colors.blueAccent : AppTheme.primary)
                    .withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(
                isEvent ? Icons.event_outlined : Icons.check_circle_outline,
                size: 18,
                color: isEvent ? Colors.blueAccent : AppTheme.primary,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    suggestion.title,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _KindChip(text: suggestion.kind),
                      if (suggestion.category != null)
                        _KindChip(text: suggestion.category!),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        if (suggestion.details != null &&
            suggestion.details!.trim().isNotEmpty) ...[
          const SizedBox(height: 10),
          Text(
            suggestion.details!,
            style: TextStyle(
              color: Theme.of(
                context,
              ).colorScheme.onSurface.withValues(alpha: 0.7),
            ),
          ),
        ],
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            TextButton(onPressed: onReject, child: const Text('Reject')),
            const SizedBox(width: 8),
            ElevatedButton(
              onPressed: onConfirm,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primary,
                foregroundColor: Colors.black,
              ),
              child: const Text('Confirm'),
            ),
          ],
        ),
      ],
    );
  }
}

class _KindChip extends StatelessWidget {
  final String text;

  const _KindChip({required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        color: AppTheme.primary.withValues(alpha: 0.12),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: AppTheme.primary,
          fontWeight: FontWeight.w700,
          fontSize: 12,
        ),
      ),
    );
  }
}
