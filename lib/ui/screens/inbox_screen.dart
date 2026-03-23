import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mind_flow/ai/application/ai_suggestion_executor.dart';
import 'package:mind_flow/ai/application/ai_chat_service.dart';
import 'package:mind_flow/database/ai_repository.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/notes_repository.dart';
import 'package:mind_flow/theme/app_theme.dart';
import 'package:mind_flow/ui/components/glass_card.dart';
import 'package:mind_flow/ui/widgets/ai_chat_sheet.dart';
import 'package:mind_flow/ui/widgets/ai_note_review_sheet.dart';

final pendingSuggestionsProvider =
    StreamProvider.autoDispose<List<AiSuggestionEntry>>((ref) {
  return ref.watch(aiRepositoryProvider).watchPendingSuggestions();
});

final inboxNotesProvider = StreamProvider.autoDispose<List<Note>>((ref) {
  return ref.watch(notesRepositoryProvider).watchActiveNotes();
});

class InboxScreen extends ConsumerWidget {
  const InboxScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final suggestionsAsync = ref.watch(pendingSuggestionsProvider);
    final notesAsync = ref.watch(inboxNotesProvider);

    return Scaffold(
      body: SafeArea(
        child: suggestionsAsync.when(
          data: (suggestions) => notesAsync.when(
            data: (notes) => _buildContent(context, ref, suggestions, notes),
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
  ) {
    final notesById = {for (final note in notes) note.id: note};
    final grouped = <int, List<AiSuggestionEntry>>{};
    for (final suggestion in suggestions) {
      grouped.putIfAbsent(suggestion.sourceNoteId, () => []).add(suggestion);
    }

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'AI Inbox',
                  style: TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.bold,
                    letterSpacing: -0.5,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppTheme.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: AppTheme.primary.withValues(alpha: 0.2),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.auto_awesome,
                        color: AppTheme.primary,
                        size: 14,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '${suggestions.length} Pending',
                        style: const TextStyle(
                          color: AppTheme.primary,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Text(
              'Review AI-detected tasks, routines, labels, and calendar handoffs before they change your workflow.',
              style: TextStyle(
                fontSize: 15,
                color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.56),
                height: 1.5,
              ),
            ),
          ),
        ),
        if (grouped.isEmpty)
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
                      color: Theme.of(context)
                          .colorScheme
                          .onSurface
                          .withValues(alpha: 0.24),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'All clear!',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            color: Theme.of(context)
                                .colorScheme
                                .onSurface
                                .withValues(alpha: 0.4),
                          ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Write a note and the AI will queue suggestions here for review.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Theme.of(context)
                            .colorScheme
                            .onSurface
                            .withValues(alpha: 0.36),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.all(24),
            sliver: SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, index) {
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
                                  onPressed: () => _openReviewSheet(context, note),
                                  child: const Text('Review note'),
                                ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          for (final suggestion in noteSuggestions) ...[
                            _SuggestionRow(
                              suggestion: suggestion,
                              onConfirm: () => _confirmSuggestion(context, ref, suggestion),
                              onReject: () => _rejectSuggestion(ref, suggestion.id),
                            ),
                            if (suggestion != noteSuggestions.last)
                              Divider(
                                height: 20,
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurface
                                    .withValues(alpha: 0.08),
                              ),
                          ],
                        ],
                      ),
                    ),
                  );
                },
                childCount: grouped.length,
              ),
            ),
          ),
        const SliverToBoxAdapter(child: SizedBox(height: 100)),
      ],
    );
  }

  Future<void> _confirmSuggestion(
    BuildContext context,
    WidgetRef ref,
    AiSuggestionEntry suggestion,
  ) async {
    final result =
        await ref.read(aiSuggestionExecutorProvider).applySuggestion(suggestion);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(result.message),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _rejectSuggestion(WidgetRef ref, int suggestionId) {
    return ref.read(aiRepositoryProvider).rejectSuggestions([suggestionId]);
  }

  Future<void> _openReviewSheet(BuildContext context, Note note) {
    return showModalBottomSheet<void>(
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

  Future<void> _openChatSheet(BuildContext context, WidgetRef ref) async {
    final conversationId =
        await ref.read(aiChatServiceProvider).createConversation();
    if (!context.mounted) return;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (context) => FractionallySizedBox(
        heightFactor: 0.92,
        child: AiChatSheet(initialConversationId: conversationId),
      ),
    );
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
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _KindChip(text: suggestion.kind),
                      if (suggestion.category != null)
                        _KindChip(text: suggestion.category!),
                      _KindChip(text: suggestion.strength),
                      if (suggestion.surfaceState == 'note_only')
                        const _KindChip(text: 'note first'),
                      if (suggestion.commandIntent != null &&
                          suggestion.commandIntent != 'none')
                        _KindChip(text: suggestion.commandIntent!),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        if (suggestion.details != null && suggestion.details!.trim().isNotEmpty) ...[
          const SizedBox(height: 10),
          Text(
            suggestion.details!,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7),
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
