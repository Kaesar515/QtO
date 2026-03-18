import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:drift/drift.dart' hide Column;
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/notes_repository.dart';
import 'package:mind_flow/database/tasks_repository.dart';
import 'package:mind_flow/theme/app_theme.dart';
import 'package:mind_flow/ui/components/glass_card.dart';

// --- Providers ---

final pendingSuggestionsProvider = StreamProvider.autoDispose<List<EventSuggestion>>((ref) {
  final db = ref.read(databaseProvider);
  return (db.select(db.eventSuggestions)
        ..where((t) => t.confirmedToCalendar.equals(false))
        ..orderBy([(t) => OrderingTerm.desc(t.id)]))
      .watch();
});

class InboxScreen extends ConsumerWidget {
  const InboxScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final suggestionsAsync = ref.watch(pendingSuggestionsProvider);

    return Scaffold(
      body: SafeArea(
        child: suggestionsAsync.when(
          data: (suggestions) => _buildContent(context, ref, suggestions),
          loading: () => const Center(child: CircularProgressIndicator(color: AppTheme.primary)),
          error: (e, _) => Center(child: Text('Error: $e')),
        ),
      ),
    );
  }

  Widget _buildContent(BuildContext context, WidgetRef ref, List<EventSuggestion> suggestions) {
    return CustomScrollView(
      slivers: [
        // --- Header ---
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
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
                    border: Border.all(color: AppTheme.primary.withValues(alpha: 0.2)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.auto_awesome, color: AppTheme.primary, size: 14),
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

        // --- Description ---
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 8),
            child: Text(
              'The AI engine has extracted actionable items from your notes. Review and confirm them.',
              style: TextStyle(fontSize: 15, color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.5), height: 1.5),
            ),
          ),
        ),

        // --- Empty State ---
        if (suggestions.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(48.0),
                child: Builder(builder: (context) {
                  final dimColor = Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.3);
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.inbox_outlined, size: 64, color: dimColor),
                      const SizedBox(height: 16),
                      Text(
                        'All clear!',
                        style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: dimColor),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'No pending AI suggestions. Write a note and the AI will extract tasks and events for you.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: dimColor, fontSize: 14),
                      ),
                    ],
                  );
                }),
              ),
            ),
          ),

        // --- Suggestion Cards ---
        if (suggestions.isNotEmpty)
          SliverPadding(
            padding: const EdgeInsets.all(24),
            sliver: SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, index) {
                  final suggestion = suggestions[index];
                  final isTask = suggestion.endAt == null;

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 16.0),
                    child: GlassCard(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Type badge
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: isTask
                                      ? AppTheme.primary.withValues(alpha: 0.1)
                                      : Colors.blueAccent.withValues(alpha: 0.1),
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  isTask ? Icons.check_circle_outline : Icons.event_outlined,
                                  color: isTask ? AppTheme.primary : Colors.blueAccent,
                                  size: 20,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Text(
                                isTask ? 'New Task Detected' : 'New Event Detected',
                                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),

                          // Title
                          Text(
                            '"${suggestion.title}"',
                            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 8),

                          // Date info
                          if (suggestion.startAt != null)
                            Text(
                              isTask
                                  ? 'Due: ${_formatDateTime(suggestion.startAt!)}'
                                  : 'Date: ${_formatDateTime(suggestion.startAt!)}${suggestion.endAt != null ? ' - ${_formatTime(suggestion.endAt!)}' : ''}',
                              style: TextStyle(fontSize: 14, color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.5)),
                            ),
                          const SizedBox(height: 16),

                          Divider(color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.1)),
                          const SizedBox(height: 8),

                          // Action buttons
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              TextButton(
                                onPressed: () => _discardSuggestion(ref, suggestion),
                                child: Text('DISCARD', style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.4))),
                              ),
                              const SizedBox(width: 12),
                              ElevatedButton(
                                onPressed: () => _confirmSuggestion(context, ref, suggestion),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppTheme.primary,
                                  foregroundColor: Colors.black,
                                  textStyle: const TextStyle(fontWeight: FontWeight.bold),
                                ),
                                child: const Text('CONFIRM'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
                childCount: suggestions.length,
              ),
            ),
          ),
        const SliverToBoxAdapter(child: SizedBox(height: 100)),
      ],
    );
  }

  void _confirmSuggestion(BuildContext context, WidgetRef ref, EventSuggestion suggestion) {
    // Create a real task from the suggestion
    ref.read(tasksRepositoryProvider).addTask(
      title: suggestion.title,
      dueAt: suggestion.startAt,
      sourceNoteId: suggestion.sourceNoteId,
      category: 'AI Suggested',
    );

    // Mark as confirmed so it disappears from the inbox
    final db = ref.read(databaseProvider);
    (db.update(db.eventSuggestions)..where((t) => t.id.equals(suggestion.id)))
        .write(const EventSuggestionsCompanion(confirmedToCalendar: Value(true)));

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Task "${suggestion.title}" created!'),
        backgroundColor: AppTheme.surface,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _discardSuggestion(WidgetRef ref, EventSuggestion suggestion) {
    // Delete the suggestion from the database
    final db = ref.read(databaseProvider);
    (db.delete(db.eventSuggestions)..where((t) => t.id.equals(suggestion.id))).go();
  }

  String _formatDateTime(DateTime dt) {
    final months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final now = DateTime.now();
    final isToday = dt.year == now.year && dt.month == now.month && dt.day == now.day;
    final dayLabel = isToday ? 'Today' : '${months[dt.month - 1]} ${dt.day}';
    return '$dayLabel, ${_formatTime(dt)}';
  }

  String _formatTime(DateTime dt) {
    final hour = dt.hour > 12 ? dt.hour - 12 : (dt.hour == 0 ? 12 : dt.hour);
    final period = dt.hour >= 12 ? 'PM' : 'AM';
    final minute = dt.minute.toString().padLeft(2, '0');
    return '$hour:$minute $period';
  }
}
