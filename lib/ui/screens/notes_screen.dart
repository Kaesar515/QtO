import 'package:flutter/material.dart';
import 'package:mind_flow/ai/ai_orchestrator.dart';
import 'package:mind_flow/database/notes_repository.dart';
import 'package:mind_flow/theme/app_theme.dart';
import 'package:mind_flow/ui/widgets/note_card.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:drift/drift.dart' hide Column;

final allNotesProvider = StreamProvider((ref) {
  return ref.watch(notesRepositoryProvider).watchAllNotes();
});

class NotesScreen extends ConsumerWidget {
  const NotesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notesAsync = ref.watch(allNotesProvider);
    final repo = ref.watch(notesRepositoryProvider);

    return Scaffold(
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            // Header
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.auto_awesome,
                            color: AppTheme.primary, size: 32),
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
                        _CircleIconButton(icon: Icons.search, onTap: () {}),
                        const SizedBox(width: 12),
                        _CircleIconButton(
                            icon: Icons.menu,
                            onTap: () {
                              Scaffold.of(context).openDrawer();
                            }),
                      ],
                    ),
                  ],
                ),
              ),
            ),
// ... truncated for replace_file_content ...

            // Search Bar Placeholder (as per design)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24.0),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppTheme.surface.withOpacity(0.5),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppTheme.border),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.search, color: Colors.white38),
                      SizedBox(width: 12),
                      Text(
                        'Search your refined thoughts...',
                        style: TextStyle(color: Colors.white38, fontSize: 14),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // Filters
            SliverToBoxAdapter(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
                child: Row(
                  children: [
                    _FilterChip(
                        label: 'All Notes', isActive: true, onTap: () {}),
                    _FilterChip(label: 'Personal', onTap: () {}),
                    _FilterChip(label: 'Project Genesis', onTap: () {}),
                    _FilterChip(label: 'Deep Work', onTap: () {}),
                  ],
                ),
              ),
            ),

            // Notes List
            notesAsync.when(
              data: (notes) => SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final note = notes[index];
                      return NoteCard(
                        title: note.title,
                        content: note.refinedText ?? 'Refining...',
                        originalContent: note.originalText,
                        time: 'Just now', // TODO: format date
                        tags: note.tags?.split(',') ?? [],
                        onDelete: () => repo.deleteNote(note.id),
                        onEdit: () => _showEditNoteDialog(context, ref, note),
                      );
                    },
                    childCount: notes.length,
                  ),
                ),
              ),
              loading: () => const SliverFillRemaining(
                child: Center(
                    child: CircularProgressIndicator(color: AppTheme.primary)),
              ),
              error: (err, stack) => SliverFillRemaining(
                child: Center(child: Text('Error: $err')),
              ),
            ),

            // Bottom Padding for FAB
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

  void _showEditNoteDialog(BuildContext context, WidgetRef ref, Note note) {
    final titleController = TextEditingController(text: note.title);
    final contentController = TextEditingController(text: note.originalText);

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppTheme.surface,
        title: const Text('Edit Note', style: TextStyle(color: AppTheme.primary)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleController,
              decoration: const InputDecoration(
                hintText: 'Title',
                hintStyle: TextStyle(color: Colors.white24),
              ),
              style: const TextStyle(color: Colors.white),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: contentController,
              maxLines: 5,
              decoration: const InputDecoration(
                hintText: 'Type your messy thoughts...',
                hintStyle: TextStyle(color: Colors.white24),
              ),
              style: const TextStyle(color: Colors.white),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('CANCEL', style: TextStyle(color: Colors.white38)),
          ),
          ElevatedButton(
            onPressed: () async {
              final titleText = titleController.text.trim();
              final content = contentController.text.trim();
              if (content.isEmpty) return;

              final title = titleText.isEmpty ? 'New Note' : titleText;
              Navigator.pop(context);

              final repo = ref.read(notesRepositoryProvider);
              final ai = ref.read(aiOrchestratorProvider);

              // 1. Update DB with new original content
              final updatedNote = note.copyWith(
                title: title,
                originalText: content,
                refinedText: const Value(null),
              );
              await repo.updateNote(updatedNote);

              // 2. Re-trigger AI refinement
              try {
                final aiResult = await ai.processNote(content);
                final refined = aiResult['cleaned'] ?? content;
                final aiTitle = aiResult['title'] ?? '';
                
                // Fetch latest state to ensure consistency
                final currentNote = await (repo.db.select(repo.db.notes)..where((t) => t.id.equals(note.id))).getSingle();

                await repo.updateNote(currentNote.copyWith(
                  title: (title == 'New Note' || title.isEmpty) && aiTitle.isNotEmpty 
                      ? aiTitle 
                      : title,
                  refinedText: Value(refined),
                ));
              } catch (e) {
                debugPrint('AI Error during edit: $e');
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primary),
            child: const Text('SAVE', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  void _showAddNoteDialog(BuildContext context, WidgetRef ref) {
    final titleController = TextEditingController();
    final contentController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppTheme.surface,
        title: const Text('New Refinement',
            style: TextStyle(color: AppTheme.primary)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleController,
              decoration: const InputDecoration(
                hintText: 'Title',
                hintStyle: TextStyle(color: Colors.white24),
              ),
              style: const TextStyle(color: Colors.white),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: contentController,
              maxLines: 5,
              decoration: const InputDecoration(
                hintText: 'Type your messy thoughts...',
                hintStyle: TextStyle(color: Colors.white24),
              ),
              style: const TextStyle(color: Colors.white),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                _CircleIconButton(
                    icon: Icons.camera_alt,
                    onTap: () {
                      // TODO: Implement camera
                    }),
                const SizedBox(width: 8),
                _CircleIconButton(
                    icon: Icons.photo_library,
                    onTap: () {
                      // TODO: Implement gallery
                    }),
                const Spacer(),
                const Text('Optional: Add context',
                    style: TextStyle(color: Colors.white38, fontSize: 12)),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child:
                const Text('CANCEL', style: TextStyle(color: Colors.white38)),
          ),
          ElevatedButton(
            onPressed: () async {
              final titleText = titleController.text.trim();
              final content = contentController.text.trim();
              
              if (content.isEmpty) return;

              // Fallback title if empty
              final title = titleText.isEmpty ? 'New Note' : titleText;

              Navigator.pop(context);

              final repo = ref.read(notesRepositoryProvider);
              final ai = ref.read(aiOrchestratorProvider);

              // 1. Save original to DB (refinedText is null initially)
              final id = await repo.addNote(title, content);

              // 2. Start AI refinement in background (Always trigger)
              try {
                final aiResult = await ai.processNote(content);
                final refined = aiResult['cleaned'] ?? content;
                final aiTitle = aiResult['title'] ?? '';

                // 3. Fetch the note directly from DB to avoid race conditions with Riverpod
                print("[DEBUG] Fetching note by ID: $id after insertion");
                final note = await (repo.db.select(repo.db.notes)..where((t) => t.id.equals(id))).getSingleOrNull();
                
                if (note != null) {
                  await repo.updateNote(note.copyWith(
                    title: (title == 'New Note' || title.isEmpty) && aiTitle.isNotEmpty 
                        ? aiTitle 
                        : title,
                    refinedText: Value(refined),
                  ));
                  print("[DEBUG] Note updated successfully with AI results.");
                } else {
                  print("[ERROR] Could not find note with ID $id to update with AI results.");
                }
              } catch (e) {
                print('[ERROR] AI Refinement failed: $e');
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primary),
            child: const Text('DONE',
                style: TextStyle(
                    color: Colors.black, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }
}

class _CircleIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  const _CircleIconButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: AppTheme.surface,
        shape: BoxShape.circle,
        border: Border.all(color: AppTheme.border),
      ),
      child: IconButton(
        icon: Icon(icon, size: 20),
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
    return Container(
      margin: const EdgeInsets.only(right: 12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          decoration: BoxDecoration(
            color: isActive ? AppTheme.primary : AppTheme.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
                color: isActive ? AppTheme.primary : AppTheme.border),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: isActive ? Colors.black : Colors.white38,
              fontSize: 13,
              fontWeight: isActive ? FontWeight.bold : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}
