import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mind_flow/services/backup_service.dart';
import 'package:mind_flow/theme/app_theme.dart';
import 'package:mind_flow/ui/components/app_dialog_shell.dart';

class NoteImportDialog extends ConsumerStatefulWidget {
  const NoteImportDialog({super.key});

  @override
  ConsumerState<NoteImportDialog> createState() => _NoteImportDialogState();
}

class _NoteImportDialogState extends ConsumerState<NoteImportDialog> {
  final TextEditingController _controller = TextEditingController();
  bool _isImporting = false;
  String? _errorText;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppDialogShell(
      title: 'IMPORT NOTE',
      icon: Icons.file_upload_outlined,
      maxWidth: 760,
      maxHeight: 720,
      actions: [
        IconButton(
          onPressed: _isImporting ? null : () => Navigator.of(context).pop(),
          icon: const Icon(Icons.close_rounded),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Paste plain text, a single note JSON object, or a JSON array of notes. Imported notes stay local and are added without replacing the rest of the app data.',
            style: TextStyle(
              color:
                  Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7),
              height: 1.45,
            ),
          ),
          const SizedBox(height: 18),
          Expanded(
            child: TextField(
              controller: _controller,
              maxLines: null,
              expands: true,
              textAlignVertical: TextAlignVertical.top,
              decoration: InputDecoration(
                hintText:
                    'Plain text\n\nor\n\n{"title":"Imported note","text":"..."}',
                errorText: _errorText,
                filled: true,
                fillColor: Theme.of(context)
                    .colorScheme
                    .surfaceContainerHighest
                    .withValues(alpha: 0.14),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(22),
                ),
              ),
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              TextButton(
                onPressed: _isImporting ? null : () => Navigator.of(context).pop(),
                child: const Text('Cancel'),
              ),
              const Spacer(),
              FilledButton.icon(
                onPressed: _isImporting ? null : _importNotes,
                style: FilledButton.styleFrom(
                  backgroundColor: AppTheme.primary,
                  foregroundColor: Colors.black,
                ),
                icon: _isImporting
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.file_upload_outlined),
                label: const Text('Import note'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _importNotes() async {
    setState(() {
      _isImporting = true;
      _errorText = null;
    });

    try {
      final summary = await ref
          .read(backupServiceProvider)
          .importNotesFromTextOrJson(_controller.text);
      if (!mounted) {
        return;
      }
      Navigator.of(context).pop(summary);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${summary.importedCount} note(s) imported.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } on FormatException catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _errorText = error.message;
      });
    } finally {
      if (mounted) {
        setState(() {
          _isImporting = false;
        });
      }
    }
  }
}
