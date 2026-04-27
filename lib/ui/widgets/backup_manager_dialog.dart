import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:mind_flow/platform/platform_share_service.dart';
import 'package:mind_flow/services/backup_service.dart';
import 'package:mind_flow/theme/app_theme.dart';
import 'package:mind_flow/ui/components/app_dialog_shell.dart';

class BackupManagerDialog extends ConsumerStatefulWidget {
  const BackupManagerDialog({super.key});

  @override
  ConsumerState<BackupManagerDialog> createState() =>
      _BackupManagerDialogState();
}

class _BackupManagerDialogState extends ConsumerState<BackupManagerDialog> {
  bool _busy = false;
  String? _statusLabel;

  @override
  Widget build(BuildContext context) {
    final backupsAsync = ref.watch(localBackupsProvider);

    return AppDialogShell(
      title: 'LOCAL BACKUPS',
      icon: Icons.backup_outlined,
      maxWidth: 760,
      maxHeight: 760,
      actions: [
        IconButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
          icon: const Icon(Icons.close_rounded),
        ),
      ],
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Create a full app backup, restore one of the local zip files, or explicitly share a backup to Telegram through the system share sheet.',
                  style: TextStyle(
                    color: Theme.of(context)
                        .colorScheme
                        .onSurface
                        .withValues(alpha: 0.7),
                    height: 1.45,
                  ),
                ),
              ),
              const SizedBox(width: 16),
              FilledButton.icon(
                onPressed: _busy ? null : _createBackup,
                style: FilledButton.styleFrom(
                  backgroundColor: AppTheme.primary,
                  foregroundColor: Colors.black,
                ),
                icon: _busy && _statusLabel == 'create'
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.add_rounded),
                label: const Text('Create backup'),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Expanded(
            child: backupsAsync.when(
              data: (backups) {
                if (backups.isEmpty) {
                  return Center(
                    child: Text(
                      'No backups yet. Create one from this dialog.',
                      style: TextStyle(
                        color: Theme.of(context)
                            .colorScheme
                            .onSurface
                            .withValues(alpha: 0.56),
                      ),
                    ),
                  );
                }

                return ListView.separated(
                  itemCount: backups.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final backup = backups[index];
                    return DecoratedBox(
                      decoration: BoxDecoration(
                        color: Theme.of(context)
                            .colorScheme
                            .surfaceContainerHighest
                            .withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(
                          color:
                              AppTheme.borderColorFor(context, opacity: 0.88),
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              backup.fileName,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '${DateFormat('yyyy-MM-dd HH:mm').format(backup.createdAt)}  •  ${_formatBytes(backup.sizeBytes)}',
                              style: TextStyle(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurface
                                    .withValues(alpha: 0.6),
                              ),
                            ),
                            const SizedBox(height: 14),
                            Wrap(
                              spacing: 10,
                              runSpacing: 10,
                              children: [
                                OutlinedButton.icon(
                                  onPressed: _busy
                                      ? null
                                      : () => _restoreBackup(backup),
                                  icon: const Icon(Icons.restore_rounded),
                                  label: const Text('Restore'),
                                ),
                                OutlinedButton.icon(
                                  onPressed:
                                      _busy ? null : () => _shareBackup(backup),
                                  icon: const Icon(Icons.telegram_rounded),
                                  label: const Text('Share to Telegram'),
                                ),
                                OutlinedButton.icon(
                                  onPressed: _busy
                                      ? null
                                      : () => _deleteBackup(backup),
                                  icon:
                                      const Icon(Icons.delete_outline_rounded),
                                  label: const Text('Delete'),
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
              loading: () => const Center(
                child: CircularProgressIndicator(color: AppTheme.primary),
              ),
              error: (error, _) => Center(child: Text('Error: $error')),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _createBackup() async {
    setState(() {
      _busy = true;
      _statusLabel = 'create';
    });
    try {
      final backup = await ref.read(backupServiceProvider).createBackup();
      _refreshBackups();
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Backup created: ${backup.fileName}'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _statusLabel = null;
        });
      }
    }
  }

  Future<void> _restoreBackup(LocalBackupSummary backup) async {
    final confirmed = await showDialog<bool>(
          context: context,
          builder: (context) {
            return AlertDialog(
              title: const Text('Restore backup?'),
              content: Text(
                'This replaces the current app data with ${backup.fileName}.',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () => Navigator.of(context).pop(true),
                  child: const Text('Restore'),
                ),
              ],
            );
          },
        ) ??
        false;
    if (!confirmed) {
      return;
    }

    setState(() {
      _busy = true;
      _statusLabel = 'restore';
    });
    try {
      final summary =
          await ref.read(backupServiceProvider).restoreBackup(backup.filePath);
      _refreshBackups();
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Restored ${summary.notes} notes, ${summary.tasks} tasks, and ${summary.routines} routines.',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _statusLabel = null;
        });
      }
    }
  }

  Future<void> _shareBackup(LocalBackupSummary backup) async {
    setState(() {
      _busy = true;
      _statusLabel = 'share';
    });
    try {
      final shared = await ref.read(platformShareServiceProvider).shareFile(
            filePath: backup.filePath,
            mimeType: 'application/zip',
            subject: backup.fileName,
            text: 'QtO backup export',
            chooserTitle: 'Share backup to Telegram',
          );
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            shared
                ? 'Share sheet opened. Choose Telegram if you want to send it there.'
                : 'Share is unavailable on this platform.',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _statusLabel = null;
        });
      }
    }
  }

  Future<void> _deleteBackup(LocalBackupSummary backup) async {
    final confirmed = await showDialog<bool>(
          context: context,
          builder: (context) {
            return AlertDialog(
              title: const Text('Delete backup?'),
              content: Text('Remove ${backup.fileName} from local storage?'),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () => Navigator.of(context).pop(true),
                  child: const Text('Delete'),
                ),
              ],
            );
          },
        ) ??
        false;
    if (!confirmed) {
      return;
    }

    setState(() {
      _busy = true;
      _statusLabel = 'delete';
    });
    try {
      await ref.read(backupServiceProvider).deleteBackup(backup.filePath);
      _refreshBackups();
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${backup.fileName} deleted.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _statusLabel = null;
        });
      }
    }
  }

  void _refreshBackups() {
    ref.read(backupRefreshTickProvider.notifier).state++;
  }

  String _formatBytes(int bytes) {
    if (bytes < 1024) {
      return '$bytes B';
    }
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}
