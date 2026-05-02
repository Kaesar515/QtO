import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:mind_flow/l10n/app_l10n.dart';
import 'package:mind_flow/platform/platform_file_picker_service.dart';
import 'package:mind_flow/services/backup_service.dart';
import 'package:mind_flow/theme/app_theme.dart';
import 'package:mind_flow/ui/components/app_dialog_shell.dart';
import 'package:mind_flow/ui/components/app_top_notification.dart';

class NoteImportDialog extends ConsumerStatefulWidget {
  const NoteImportDialog({super.key});

  @override
  ConsumerState<NoteImportDialog> createState() => _NoteImportDialogState();
}

class _NoteImportDialogState extends ConsumerState<NoteImportDialog> {
  bool _isImporting = false;
  PickedImportFile? _selectedFile;
  String? _errorText;

  @override
  Widget build(BuildContext context) {
    final l10n = appL10n(context);
    final localExportsAsync = ref.watch(localExportedNotesProvider);

    return AppDialogShell(
      title: l10n.noteImportTitle,
      icon: Icons.file_upload_outlined,
      maxWidth: 760,
      maxHeight: 720,
      actions: [
        IconButton(
          onPressed: _isImporting ? null : () => Navigator.of(context).pop(),
          icon: const Icon(Icons.close_rounded),
        ),
      ],
      child: LayoutBuilder(
        builder: (context, constraints) {
          final textScale = MediaQuery.textScalerOf(context).scale(1);
          final useCompactLayout =
              constraints.maxWidth < 420 ||
              constraints.maxHeight < 560 ||
              textScale > 1.3;
          final useWideLayout =
              constraints.maxWidth >= 680 &&
              constraints.maxHeight >= 520 &&
              textScale <= 1.15;
          final exportListHeight = useCompactLayout
              ? math.min(
                  220,
                  math.max(140, constraints.maxHeight * 0.35).toDouble(),
                ).toDouble()
              : math.max(220, constraints.maxHeight * 0.42).toDouble();
          final localExportsList = DecoratedBox(
            decoration: BoxDecoration(
              color: Theme.of(context)
                  .colorScheme
                  .surfaceContainerHighest
                  .withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: AppTheme.borderColorFor(context, opacity: 0.82),
              ),
            ),
            child: localExportsAsync.when(
              data: (exports) {
                if (exports.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      l10n.noteImportLocalFilesEmpty,
                      style: TextStyle(
                        color: Theme.of(context)
                            .colorScheme
                            .onSurface
                            .withValues(alpha: 0.7),
                        height: 1.4,
                      ),
                    ),
                  );
                }

                return ListView.separated(
                  shrinkWrap: true,
                  padding: const EdgeInsets.all(10),
                  itemCount: exports.length,
                  separatorBuilder: (_, __) => Divider(
                    color: AppTheme.borderColorFor(
                      context,
                      opacity: 0.74,
                    ),
                    height: 12,
                  ),
                  itemBuilder: (context, index) {
                    final export = exports[index];
                    return _LocalExportRow(
                      export: export,
                      busy: _isImporting,
                      compact: useCompactLayout,
                      onImport: () => _importExportedFile(export.filePath),
                    );
                  },
                );
              },
              loading: () => const Center(
                child: Padding(
                  padding: EdgeInsets.all(18),
                  child: SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2.2),
                  ),
                ),
              ),
              error: (error, _) => Padding(
                padding: const EdgeInsets.all(16),
                child: Text(l10n.genericErrorMessage(error.toString())),
              ),
            ),
          );
          final leftPaneChildren = <Widget>[
            Text(
              l10n.noteImportDescription,
              style: TextStyle(
                color: Theme.of(context)
                    .colorScheme
                    .onSurface
                    .withValues(alpha: 0.7),
                height: 1.45,
              ),
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: _isImporting ? null : _pickFile,
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.primary,
                foregroundColor: Colors.black,
              ),
              icon: const Icon(Icons.folder_open_rounded),
              label: Text(l10n.noteImportLocalFileAction),
            ),
            if (_selectedFile != null) ...[
              const SizedBox(height: 14),
              _PickedFileCard(
                file: _selectedFile!,
                busy: _isImporting,
                compact: useCompactLayout,
                onImport: () => _importExportedFile(_selectedFile!.path),
              ),
            ],
          ];

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: useWideLayout
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            flex: 5,
                            child: ListView(
                              padding: EdgeInsets.zero,
                              children: leftPaneChildren,
                            ),
                          ),
                          const SizedBox(width: 18),
                          Expanded(
                            flex: 6,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  l10n.noteImportLocalFilesTitle,
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleSmall
                                      ?.copyWith(fontWeight: FontWeight.w700),
                                ),
                                const SizedBox(height: 10),
                                Expanded(child: localExportsList),
                              ],
                            ),
                          ),
                        ],
                      )
                    : ListView(
                        padding: EdgeInsets.zero,
                        children: [
                          ...leftPaneChildren,
                          const SizedBox(height: 18),
                          Text(
                            l10n.noteImportLocalFilesTitle,
                            style: Theme.of(context).textTheme.titleSmall
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 10),
                          SizedBox(
                            height: exportListHeight,
                            child: localExportsList,
                          ),
                        ],
                      ),
              ),
              const SizedBox(height: 18),
              if (_errorText != null) ...[
                Align(
                  alignment: Alignment.centerRight,
                  child: Text(
                    _errorText!,
                    textAlign: TextAlign.end,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.error,
                        ),
                  ),
                ),
                const SizedBox(height: 12),
              ],
              OverflowBar(
                alignment: MainAxisAlignment.start,
                overflowAlignment: OverflowBarAlignment.end,
                spacing: 12,
                overflowSpacing: 8,
                children: [
                  TextButton(
                    onPressed:
                        _isImporting ? null : () => Navigator.of(context).pop(),
                    child: Text(l10n.commonCancel),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _pickFile() async {
    final picked = await ref
        .read(platformFilePickerServiceProvider)
        .pickNoteImportFile();
    if (!mounted || picked == null) {
      return;
    }
    setState(() {
      _selectedFile = picked;
      _errorText = null;
    });
  }

  Future<void> _importExportedFile(String filePath) async {
    final notificationContext =
        Navigator.of(context, rootNavigator: true).context;
    setState(() {
      _isImporting = true;
      _errorText = null;
    });

    try {
      final summary = await ref
          .read(backupServiceProvider)
          .importNotesFromExportFile(filePath);
      if (!mounted) {
        return;
      }
      Navigator.of(context).pop(summary);
      if (!notificationContext.mounted) {
        return;
      }
      AppTopNotification.show(
        notificationContext,
        message: appL10n(notificationContext).noteImportSuccessMessage(
          summary.importedCount,
        ),
        tone: AppTopNotificationTone.success,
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

  static String _formatBytes(int bytes) {
    if (bytes < 1024) {
      return '$bytes B';
    }
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}

class _PickedFileCard extends StatelessWidget {
  const _PickedFileCard({
    required this.file,
    required this.busy,
    required this.compact,
    required this.onImport,
  });

  final PickedImportFile file;
  final bool busy;
  final bool compact;
  final VoidCallback onImport;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context)
            .colorScheme
            .surfaceContainerHighest
            .withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: AppTheme.borderColorFor(context, opacity: 0.82),
        ),
      ),
      child: compact
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.description_outlined),
                    const SizedBox(width: 12),
                    Expanded(child: _PickedFileDetails(file: file)),
                  ],
                ),
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerRight,
                  child: _PickedFileImportButton(
                    busy: busy,
                    onImport: onImport,
                  ),
                ),
              ],
            )
          : Row(
              children: [
                const Icon(Icons.description_outlined),
                const SizedBox(width: 12),
                Expanded(child: _PickedFileDetails(file: file)),
                const SizedBox(width: 12),
                _PickedFileImportButton(
                  busy: busy,
                  onImport: onImport,
                ),
              ],
            ),
    );
  }
}

class _PickedFileDetails extends StatelessWidget {
  const _PickedFileDetails({required this.file});

  final PickedImportFile file;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          file.name,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context)
              .textTheme
              .bodyMedium
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 2),
        Text(
          _NoteImportDialogState._formatBytes(file.sizeBytes),
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context)
                    .colorScheme
                    .onSurface
                    .withValues(alpha: 0.68),
              ),
        ),
      ],
    );
  }
}

class _PickedFileImportButton extends StatelessWidget {
  const _PickedFileImportButton({
    required this.busy,
    required this.onImport,
  });

  final bool busy;
  final VoidCallback onImport;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: busy ? null : onImport,
      icon: busy
          ? const SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.file_upload_outlined),
      label: Text(appL10n(context).noteImportAction),
    );
  }
}

class _LocalExportRow extends StatelessWidget {
  const _LocalExportRow({
    required this.export,
    required this.busy,
    required this.compact,
    required this.onImport,
  });

  final LocalExportedNoteSummary export;
  final bool busy;
  final bool compact;
  final VoidCallback onImport;

  @override
  Widget build(BuildContext context) {
    final details = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          export.fileName,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context)
              .textTheme
              .bodyMedium
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 2),
        Text(
          '${DateFormat('yyyy-MM-dd HH:mm').format(export.modifiedAt)} • ${_NoteImportDialogState._formatBytes(export.sizeBytes)}',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context)
                    .colorScheme
                    .onSurface
                    .withValues(alpha: 0.68),
              ),
        ),
      ],
    );
    final action = OutlinedButton.icon(
      onPressed: busy ? null : onImport,
      icon: const Icon(Icons.restore_page_outlined),
      label: Text(appL10n(context).noteImportLocalFileAction),
    );

    return compact
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              details,
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerRight,
                child: action,
              ),
            ],
          )
        : Row(
            children: [
              Expanded(child: details),
              const SizedBox(width: 12),
              action,
            ],
          );
  }
}
