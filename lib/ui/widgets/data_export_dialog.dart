import 'package:flutter/material.dart';
import 'package:mind_flow/l10n/app_l10n.dart';
import 'package:mind_flow/ui/components/app_dialog_shell.dart';
import 'package:mind_flow/ui/widgets/backup_manager_dialog.dart';
import 'package:mind_flow/ui/widgets/note_import_dialog.dart';

class DataExportDialog extends StatelessWidget {
  const DataExportDialog({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = appL10n(context);

    return AppDialogShell(
      title: l10n.panelDataTitle,
      icon: Icons.storage_outlined,
      maxWidth: 760,
      bodyPadding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final textScale = MediaQuery.textScalerOf(context).scale(1);
          final compact = constraints.maxWidth < 360 || textScale > 1.3;
          final useWideLayout = constraints.maxWidth >= 620 && textScale <= 1.15;
          final backupCard = _ActionCard(
            icon: Icons.backup_outlined,
            title: l10n.backupManagerTitle,
            subtitle: l10n.settingsBackupsSubtitle,
            compact: compact,
            onTap: () => _openChildDialog(
              context,
              const BackupManagerDialog(),
            ),
          );
          final importCard = _ActionCard(
            icon: Icons.file_upload_outlined,
            title: l10n.settingsImportTitle,
            subtitle: l10n.settingsImportSubtitle,
            compact: compact,
            onTap: () => _openChildDialog(
              context,
              const NoteImportDialog(),
            ),
          );

          return ListView(
            padding: EdgeInsets.zero,
            children: [
              Text(
                l10n.panelDataSubtitle,
                style: TextStyle(
                  color: Theme.of(context)
                      .colorScheme
                      .onSurface
                      .withValues(alpha: 0.72),
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 18),
              if (useWideLayout)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: backupCard),
                    const SizedBox(width: 12),
                    Expanded(child: importCard),
                  ],
                )
              else ...[
                backupCard,
                const SizedBox(height: 12),
                importCard,
              ],
            ],
          );
        },
      ),
    );
  }

  void _openChildDialog(BuildContext context, Widget child) {
    final rootNavigator = Navigator.of(context, rootNavigator: true);
    Navigator.of(context).pop();
    showDialog<void>(
      context: rootNavigator.context,
      builder: (_) => child,
    );
  }
}

class _ActionCard extends StatelessWidget {
  const _ActionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.compact,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool compact;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(22),
      child: Ink(
        height: compact ? null : 132,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.18),
          ),
          color: Theme.of(context)
              .colorScheme
              .surfaceContainerHighest
              .withValues(alpha: 0.12),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: compact ? 2 : 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    maxLines: compact ? 3 : 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context)
                              .colorScheme
                              .onSurface
                              .withValues(alpha: 0.72),
                          height: 1.35,
                        ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            const Padding(
              padding: EdgeInsets.only(top: 2),
              child: Icon(Icons.chevron_right_rounded),
            ),
          ],
        ),
      ),
    );
  }
}
