import 'package:flutter/material.dart';
import 'package:mind_flow/ai/ai_note_status.dart';
import 'package:mind_flow/theme/app_theme.dart';

class NoteCard extends StatefulWidget {
  final String title;
  final String content;
  final String originalContent;
  final String time;
  final List<String> tags;
  final String aiStatus;
  final String? aiError;
  final bool isPinned;
  final VoidCallback? onDelete;
  final VoidCallback? onEdit;
  final VoidCallback? onRetry;
  final VoidCallback? onPin;
  final VoidCallback? onArchive;
  final VoidCallback? onDuplicate;

  const NoteCard({
    super.key,
    required this.title,
    required this.content,
    required this.originalContent,
    required this.time,
    required this.aiStatus,
    this.aiError,
    this.tags = const [],
    this.isPinned = false,
    this.onDelete,
    this.onEdit,
    this.onRetry,
    this.onPin,
    this.onArchive,
    this.onDuplicate,
  });

  @override
  State<NoteCard> createState() => _NoteCardState();
}

class _NoteCardState extends State<NoteCard> {
  bool _showOriginal = false;

  bool get _canShowOriginal => widget.originalContent.trim().isNotEmpty;

  String get _statusLabel {
    switch (widget.aiStatus) {
      case AiNoteStatus.succeeded:
        return 'REFINED AI';
      case AiNoteStatus.processing:
        return 'AI REFINING';
      case AiNoteStatus.failed:
        return 'AI FAILED';
      case AiNoteStatus.queued:
      default:
        return 'AI QUEUED';
    }
  }

  Color _statusColor(bool isDark) {
    switch (widget.aiStatus) {
      case AiNoteStatus.succeeded:
        return AppTheme.primary;
      case AiNoteStatus.failed:
        return Colors.redAccent;
      case AiNoteStatus.processing:
        return Colors.orangeAccent;
      case AiNoteStatus.queued:
      default:
        return isDark ? Colors.white60 : Colors.black38;
    }
  }

  String get _displayContent {
    if (_showOriginal) {
      return widget.originalContent;
    }

    switch (widget.aiStatus) {
      case AiNoteStatus.succeeded:
        return widget.content;
      case AiNoteStatus.failed:
        return widget.aiError ?? 'AI refinement failed.';
      case AiNoteStatus.processing:
        return 'Refining your note locally...';
      case AiNoteStatus.queued:
      default:
        return 'Queued for local AI refinement.';
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final onSurface = theme.colorScheme.onSurface;
    final dimColor = onSurface.withValues(alpha: 0.4);
    final subtleColor = onSurface.withValues(alpha: 0.6);
    final statusCol = _statusColor(isDark);

    final cardBg = isDark
        ? AppTheme.surface.withValues(alpha: 0.4)
        : Colors.white.withValues(alpha: 0.9);
    final cardBorder = isDark
        ? AppTheme.border.withValues(alpha: 0.6)
        : Colors.black.withValues(alpha: 0.06);

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: cardBorder),
        boxShadow: isDark
            ? null
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // --- Header Row: Status + Pin indicator + Menu ---
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    if (widget.isPinned) ...[
                      const Icon(Icons.push_pin,
                          color: AppTheme.primary, size: 14),
                      const SizedBox(width: 4),
                    ],
                    Icon(Icons.bolt, color: statusCol, size: 16),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        '$_statusLabel | ${widget.time}',
                        style: TextStyle(
                          color: statusCol,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1.5,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              // Popup menu replaces individual edit/delete buttons
              PopupMenuButton<String>(
                icon: Icon(Icons.more_vert, color: dimColor, size: 20),
                padding: EdgeInsets.zero,
                color: theme.colorScheme.surface,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
                onSelected: (value) {
                  switch (value) {
                    case 'edit':
                      widget.onEdit?.call();
                    case 'pin':
                      widget.onPin?.call();
                    case 'archive':
                      widget.onArchive?.call();
                    case 'duplicate':
                      widget.onDuplicate?.call();
                    case 'delete':
                      widget.onDelete?.call();
                  }
                },
                itemBuilder: (context) => [
                  if (widget.onEdit != null)
                    PopupMenuItem(
                      value: 'edit',
                      child: Row(
                        children: [
                          Icon(Icons.edit_outlined,
                              size: 18,
                              color: onSurface.withValues(alpha: 0.7)),
                          const SizedBox(width: 12),
                          Text('Edit', style: TextStyle(color: onSurface)),
                        ],
                      ),
                    ),
                  if (widget.onPin != null)
                    PopupMenuItem(
                      value: 'pin',
                      child: Row(
                        children: [
                          Icon(
                            widget.isPinned
                                ? Icons.push_pin
                                : Icons.push_pin_outlined,
                            size: 18,
                            color: AppTheme.primary,
                          ),
                          const SizedBox(width: 12),
                          Text(widget.isPinned ? 'Unpin' : 'Pin',
                              style: TextStyle(color: onSurface)),
                        ],
                      ),
                    ),
                  if (widget.onArchive != null)
                    PopupMenuItem(
                      value: 'archive',
                      child: Row(
                        children: [
                          Icon(Icons.archive_outlined,
                              size: 18,
                              color: onSurface.withValues(alpha: 0.7)),
                          const SizedBox(width: 12),
                          Text('Archive', style: TextStyle(color: onSurface)),
                        ],
                      ),
                    ),
                  if (widget.onDuplicate != null)
                    PopupMenuItem(
                      value: 'duplicate',
                      child: Row(
                        children: [
                          Icon(Icons.copy_outlined,
                              size: 18,
                              color: onSurface.withValues(alpha: 0.7)),
                          const SizedBox(width: 12),
                          Text('Duplicate', style: TextStyle(color: onSurface)),
                        ],
                      ),
                    ),
                  if (widget.onDelete != null) ...[
                    const PopupMenuDivider(),
                    const PopupMenuItem(
                      value: 'delete',
                      child: Row(
                        children: [
                          Icon(Icons.delete_outline,
                              size: 18, color: Colors.redAccent),
                          SizedBox(width: 12),
                          Text('Delete',
                              style: TextStyle(color: Colors.redAccent)),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),

          // --- Title ---
          Text(
            widget.title,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: onSurface,
              height: 1.2,
            ),
          ),
          const SizedBox(height: 8),

          // --- Content ---
          Text(
            _displayContent,
            style: TextStyle(
              fontSize: 14,
              color: widget.aiStatus == AiNoteStatus.failed && !_showOriginal
                  ? Colors.redAccent.shade100
                  : subtleColor,
              height: 1.6,
            ),
          ),
          const SizedBox(height: 16),

          // --- Tags + Action Buttons ---
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Wrap(
                  spacing: 8,
                  children: widget.tags
                      .map(
                        (tag) => Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: isDark
                                ? AppTheme.border
                                : Colors.black.withValues(alpha: 0.06),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            '#$tag',
                            style: TextStyle(
                              color: dimColor,
                              fontSize: 10,
                            ),
                          ),
                        ),
                      )
                      .toList(),
                ),
              ),
              Row(
                children: [
                  if (widget.aiStatus == AiNoteStatus.failed &&
                      widget.onRetry != null)
                    TextButton(
                      onPressed: widget.onRetry,
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 4,
                        ),
                        backgroundColor:
                            Colors.redAccent.withValues(alpha: 0.12),
                        side: BorderSide(
                          color: Colors.redAccent.withValues(alpha: 0.25),
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: const Text(
                        'RETRY AI',
                        style: TextStyle(
                          color: Colors.redAccent,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  if (_canShowOriginal)
                    Padding(
                      padding: EdgeInsets.only(
                        left: widget.aiStatus == AiNoteStatus.failed &&
                                widget.onRetry != null
                            ? 8
                            : 0,
                      ),
                      child: TextButton(
                        onPressed: () =>
                            setState(() => _showOriginal = !_showOriginal),
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 4,
                          ),
                          backgroundColor:
                              AppTheme.primary.withValues(alpha: 0.1),
                          side: BorderSide(
                            color: AppTheme.primary.withValues(alpha: 0.2),
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        child: Text(
                          _showOriginal ? 'SHOW AI STATE' : 'SHOW ORIGINAL',
                          style: const TextStyle(
                            color: AppTheme.primary,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}
