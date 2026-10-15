import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:mind_flow/l10n/app_l10n.dart';
import 'package:mind_flow/l10n/app_localizations.dart';
import 'package:mind_flow/platform/platform_file_picker_service.dart';
import 'package:mind_flow/platform/platform_share_service.dart';
import 'package:mind_flow/services/backup_service.dart';
import 'package:mind_flow/theme/app_theme.dart';
import 'package:mind_flow/ui/components/app_dialog_shell.dart';
import 'package:mind_flow/ui/components/app_top_notification.dart';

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
    final l10n = appL10n(context);

    return AppDialogShell(
      title: l10n.backupManagerTitle,
      icon: Icons.backup_outlined,
      maxWidth: 760,
      maxHeight: 760,
      actions: [
        IconButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
          icon: const Icon(Icons.close_rounded),
        ),
      ],
      child: LayoutBuilder(
        builder: (context, constraints) {
          final textScale = MediaQuery.textScalerOf(context).scale(1);
          final compact =
              constraints.maxWidth < 460 ||
              constraints.maxHeight < 560 ||
              textScale > 1.3;
          final useWideLayout =
              constraints.maxWidth >= 700 &&
              constraints.maxHeight >= 520 &&
              textScale <= 1.15;
          final listMaxHeight = compact
              ? math.min(220.0, math.max(140.0, constraints.maxHeight * 0.38))
              : math.max(220.0, constraints.maxHeight * 0.5);
          final backupsList = backupsAsync.when(
            data: (backups) {
              if (backups.isEmpty) {
                return Padding(
                  padding: EdgeInsets.only(
                    top: compact ? 24 : 48,
                    bottom: 12,
                  ),
                  child: Center(
                    child: Text(
                      l10n.backupManagerEmptyState,
                      style: TextStyle(
                        color: Theme.of(context)
                            .colorScheme
                            .onSurface
                            .withValues(alpha: 0.56),
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                );
              }

              final listView = ListView.separated(
                padding: EdgeInsets.zero,
                itemCount: backups.length,
                separatorBuilder: (_, __) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  final backup = backups[index];
                  return _BackupEntryCard(
                    backup: backup,
                    busy: _busy,
                    compact: compact,
                    onRestore: () => _restoreBackup(backup),
                    onSaveCopy: () => _saveBackupCopy(backup),
                    onShare: () => _shareBackup(backup),
                    onDelete: () => _deleteBackup(backup),
                  );
                },
              );

              if (useWideLayout) {
                return listView;
              }

              return SizedBox(
                height: listMaxHeight,
                child: listView,
              );
            },
            loading: () => const Padding(
              padding: EdgeInsets.symmetric(vertical: 32),
              child: Center(
                child: CircularProgressIndicator(
                  color: AppTheme.primary,
                ),
              ),
            ),
            error: (error, _) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: Text(
                  l10n.genericErrorMessage(error.toString()),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          );

          return Column(
            children: [
              Expanded(
                child: useWideLayout
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            flex: 4,
                            child: ListView(
                              padding: EdgeInsets.zero,
                              children: [
                                _HeaderSection(
                                  compact: compact,
                                  busy: _busy,
                                  statusLabel: _statusLabel,
                                  description: l10n.backupManagerDescription,
                                  restoreLabel:
                                      l10n.backupManagerRestoreFromFileButton,
                                  createLabel: l10n.backupManagerCreateButton,
                                  onRestoreFromFile: _restoreBackupFromFile,
                                  onCreateBackup: _createBackup,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 18),
                          Expanded(flex: 6, child: backupsList),
                        ],
                      )
                    : ListView(
                        padding: EdgeInsets.zero,
                        children: [
                          _HeaderSection(
                            compact: compact,
                            busy: _busy,
                            statusLabel: _statusLabel,
                            description: l10n.backupManagerDescription,
                            restoreLabel:
                                l10n.backupManagerRestoreFromFileButton,
                            createLabel: l10n.backupManagerCreateButton,
                            onRestoreFromFile: _restoreBackupFromFile,
                            onCreateBackup: _createBackup,
                          ),
                          const SizedBox(height: 18),
                          backupsList,
                        ],
                      ),
              ),
            ],
          );
        },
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
      AppTopNotification.show(
        context,
        message: appL10n(context).backupManagerCreatedMessage(backup.fileName),
        tone: AppTopNotificationTone.success,
      );
    } catch (_) {
      if (mounted) {
        AppTopNotification.show(context,
          message: localizedText(context,
            en: 'The backup operation failed. Please check the file and try again.',
            de: 'Der Sicherungsvorgang ist fehlgeschlagen. Prüfe die Datei und versuche es erneut.',
            ar: 'فشلت عملية النسخ الاحتياطي. تحقق من الملف وحاول مرة أخرى.',
            ru: 'Операция резервного копирования не удалась. Проверьте файл и повторите попытку.'),
          tone: AppTopNotificationTone.error);
      }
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
          builder: (context) => _ConfirmationDialog(
            title: appL10n(context).backupManagerRestoreConfirmTitle,
            message: appL10n(context).backupManagerRestoreConfirmMessage(
              backup.fileName,
            ),
            confirmLabel: appL10n(context).backupManagerRestoreButton,
          ),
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
      AppTopNotification.show(
        context,
        message: appL10n(context).backupManagerRestoredMessage(
          summary.notes,
          summary.tasks,
          summary.routines,
        ),
        tone: AppTopNotificationTone.success,
      );
    } catch (_) {
      if (mounted) {
        AppTopNotification.show(context,
          message: localizedText(context,
            en: 'The backup operation failed. Please check the file and try again.',
            de: 'Der Sicherungsvorgang ist fehlgeschlagen. Prüfe die Datei und versuche es erneut.',
            ar: 'فشلت عملية النسخ الاحتياطي. تحقق من الملف وحاول مرة أخرى.',
            ru: 'Операция резервного копирования не удалась. Проверьте файл и повторите попытку.'),
          tone: AppTopNotificationTone.error);
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _statusLabel = null;
        });
      }
    }
  }

  Future<void> _restoreBackupFromFile() async {
    final picked = await ref
        .read(platformFilePickerServiceProvider)
        .pickBackupImportFile();
    if (!mounted || picked == null) {
      return;
    }

    final confirmed = await showDialog<bool>(
          context: context,
          builder: (context) => _ConfirmationDialog(
            title: appL10n(context).backupManagerRestoreConfirmTitle,
            message: appL10n(context).backupManagerRestoreConfirmMessage(
              picked.name,
            ),
            confirmLabel: appL10n(context).backupManagerRestoreButton,
          ),
        ) ??
        false;
    if (!confirmed) {
      return;
    }

    setState(() {
      _busy = true;
      _statusLabel = 'restore_file';
    });
    try {
      final summary =
          await ref.read(backupServiceProvider).restoreBackup(picked.path);
      _refreshBackups();
      if (!mounted) {
        return;
      }
      AppTopNotification.show(
        context,
        message: appL10n(context).backupManagerRestoredMessage(
          summary.notes,
          summary.tasks,
          summary.routines,
        ),
        tone: AppTopNotificationTone.success,
      );
    } catch (_) {
      if (mounted) {
        AppTopNotification.show(context,
          message: localizedText(context,
            en: 'The backup operation failed. Please check the file and try again.',
            de: 'Der Sicherungsvorgang ist fehlgeschlagen. Prüfe die Datei und versuche es erneut.',
            ar: 'فشلت عملية النسخ الاحتياطي. تحقق من الملف وحاول مرة أخرى.',
            ru: 'Операция резервного копирования не удалась. Проверьте файл и повторите попытку.'),
          tone: AppTopNotificationTone.error);
      }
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
      final l10n = appL10n(context);
      final shareResult =
          await ref.read(platformShareServiceProvider).shareFileDetailed(
                filePath: backup.filePath,
                mimeType: 'application/zip',
                subject: backup.fileName,
                text: l10n.backupManagerShareExportText,
                chooserTitle: l10n.backupManagerShareChooserTitle,
              );
      if (!mounted) {
        return;
      }
      AppTopNotification.show(
        context,
        message: shareResult.shared
            ? l10n.backupManagerShareOpenedMessage
            : _shareFailureMessage(l10n, shareResult),
        tone: shareResult.shared
            ? AppTopNotificationTone.success
            : AppTopNotificationTone.warning,
      );
    } catch (_) {
      if (mounted) {
        AppTopNotification.show(context,
          message: localizedText(context,
            en: 'The backup operation failed. Please check the file and try again.',
            de: 'Der Sicherungsvorgang ist fehlgeschlagen. Prüfe die Datei und versuche es erneut.',
            ar: 'فشلت عملية النسخ الاحتياطي. تحقق من الملف وحاول مرة أخرى.',
            ru: 'Операция резервного копирования не удалась. Проверьте файл и повторите попытку.'),
          tone: AppTopNotificationTone.error);
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _statusLabel = null;
        });
      }
    }
  }

  Future<void> _saveBackupCopy(LocalBackupSummary backup) async {
    setState(() {
      _busy = true;
      _statusLabel = 'save_copy';
    });
    try {
      final l10n = appL10n(context);
      final file = File(backup.filePath);
      if (!await file.exists()) {
        if (!mounted) {
          return;
        }
        AppTopNotification.show(
          context,
          message: l10n.backupManagerSaveUnavailableMessage,
          tone: AppTopNotificationTone.warning,
        );
        return;
      }

      final savedPath =
          await ref.read(platformFilePickerServiceProvider).saveFileCopy(
                dialogTitle: l10n.backupManagerSaveCopyChooserTitle,
                fileName: backup.fileName,
                allowedExtensions: const ['zip'],
                bytes: Uint8List.fromList(await file.readAsBytes()),
              );
      if (!mounted || savedPath == null) {
        return;
      }

      AppTopNotification.show(
        context,
        message: l10n.backupManagerSavedToDeviceMessage(backup.fileName),
        tone: AppTopNotificationTone.success,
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
          builder: (context) => _ConfirmationDialog(
            title: appL10n(context).backupManagerDeleteConfirmTitle,
            message: appL10n(context).backupManagerDeleteConfirmMessage(
              backup.fileName,
            ),
            confirmLabel: appL10n(context).backupManagerDeleteButton,
          ),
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
      AppTopNotification.show(
        context,
        message: appL10n(context).backupManagerDeletedMessage(backup.fileName),
        tone: AppTopNotificationTone.success,
      );
    } catch (_) {
      if (mounted) {
        AppTopNotification.show(context,
          message: localizedText(context,
            en: 'The backup operation failed. Please check the file and try again.',
            de: 'Der Sicherungsvorgang ist fehlgeschlagen. Prüfe die Datei und versuche es erneut.',
            ar: 'فشلت عملية النسخ الاحتياطي. تحقق من الملف وحاول مرة أخرى.',
            ru: 'Операция резервного копирования не удалась. Проверьте файл и повторите попытку.'),
          tone: AppTopNotificationTone.error);
      }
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

  String _shareFailureMessage(
    AppLocalizations l10n,
    PlatformShareResult result,
  ) {
    final detail = result.detail?.trim();
    switch (result.reason) {
      case 'missing_file':
        return 'Backup file is missing. Create a new backup and try again.';
      case 'no_share_targets':
        return 'No app is available to receive this backup file.';
      case 'security_exception':
        return detail == null || detail.isEmpty
            ? 'Share permission failed for this backup file.'
            : 'Share permission failed: $detail';
      case 'activity_not_found':
        return detail == null || detail.isEmpty
            ? 'No share activity was found for this backup file.'
            : 'No share activity was found: $detail';
      case 'unsupported_platform':
        return l10n.backupManagerShareUnavailableMessage;
      default:
        return detail == null || detail.isEmpty
            ? l10n.backupManagerShareUnavailableMessage
            : '${l10n.backupManagerShareUnavailableMessage} $detail';
    }
  }
}

class _HeaderSection extends StatelessWidget {
  const _HeaderSection({
    required this.compact,
    required this.busy,
    required this.statusLabel,
    required this.description,
    required this.restoreLabel,
    required this.createLabel,
    required this.onRestoreFromFile,
    required this.onCreateBackup,
  });

  final bool compact;
  final bool busy;
  final String? statusLabel;
  final String description;
  final String restoreLabel;
  final String createLabel;
  final VoidCallback onRestoreFromFile;
  final VoidCallback onCreateBackup;

  @override
  Widget build(BuildContext context) {
    final descriptionText = Text(
      description,
      style: TextStyle(
        color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7),
        height: 1.45,
      ),
    );

    final actions = Wrap(
      spacing: 10,
      runSpacing: 10,
      alignment: compact ? WrapAlignment.start : WrapAlignment.end,
      children: [
        OutlinedButton.icon(
          onPressed: busy ? null : onRestoreFromFile,
          icon: busy && statusLabel == 'restore_file'
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.upload_file_rounded),
          label: Text(restoreLabel),
        ),
        FilledButton.icon(
          onPressed: busy ? null : onCreateBackup,
          style: FilledButton.styleFrom(
            backgroundColor: AppTheme.primary,
            foregroundColor: Colors.black,
          ),
          icon: busy && statusLabel == 'create'
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.add_rounded),
          label: Text(createLabel),
        ),
      ],
    );

    if (compact) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          descriptionText,
          const SizedBox(height: 14),
          actions,
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: descriptionText),
        const SizedBox(width: 16),
        Flexible(child: actions),
      ],
    );
  }
}

class _BackupEntryCard extends StatelessWidget {
  const _BackupEntryCard({
    required this.backup,
    required this.busy,
    required this.compact,
    required this.onRestore,
    required this.onSaveCopy,
    required this.onShare,
    required this.onDelete,
  });

  final LocalBackupSummary backup;
  final bool busy;
  final bool compact;
  final VoidCallback onRestore;
  final VoidCallback onSaveCopy;
  final VoidCallback onShare;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = appL10n(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Theme.of(context)
            .colorScheme
            .surfaceContainerHighest
            .withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: AppTheme.borderColorFor(context, opacity: 0.88),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              backup.fileName,
              maxLines: compact ? 2 : 3,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Text(
              '${DateFormat('yyyy-MM-dd HH:mm').format(backup.createdAt)}  •  ${_formatBytes(backup.sizeBytes)}',
              maxLines: compact ? 2 : 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: Theme.of(
                  context,
                ).colorScheme.onSurface.withValues(alpha: 0.6),
              ),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                OutlinedButton.icon(
                  onPressed: busy ? null : onRestore,
                  icon: const Icon(Icons.restore_rounded),
                  label: Text(l10n.backupManagerRestoreButton),
                ),
                OutlinedButton.icon(
                  onPressed: busy ? null : onSaveCopy,
                  icon: const Icon(Icons.download_rounded),
                  label: Text(l10n.backupManagerSaveCopyButton),
                ),
                OutlinedButton.icon(
                  onPressed: busy ? null : onShare,
                  icon: const Icon(Icons.share_rounded),
                  label: Text(l10n.backupManagerShareButton),
                ),
                OutlinedButton.icon(
                  onPressed: busy ? null : onDelete,
                  icon: const Icon(Icons.delete_outline_rounded),
                  label: Text(l10n.backupManagerDeleteButton),
                ),
              ],
            ),
          ],
        ),
      ),
    );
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

class _ConfirmationDialog extends StatelessWidget {
  const _ConfirmationDialog({
    required this.title,
    required this.message,
    required this.confirmLabel,
  });

  final String title;
  final String message;
  final String confirmLabel;

  @override
  Widget build(BuildContext context) {
    final l10n = appL10n(context);
    return AlertDialog(
      title: Text(title),
      content: SingleChildScrollView(
        child: Text(message),
      ),
      actions: [
        OverflowBar(
          alignment: MainAxisAlignment.end,
          spacing: 8,
          overflowSpacing: 8,
          children: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(l10n.commonCancel),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(confirmLabel),
            ),
          ],
        ),
      ],
    );
  }
}
