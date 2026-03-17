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
  final VoidCallback? onDelete;
  final VoidCallback? onEdit;
  final VoidCallback? onRetry;

  const NoteCard({
    super.key,
    required this.title,
    required this.content,
    required this.originalContent,
    required this.time,
    required this.aiStatus,
    this.aiError,
    this.tags = const [],
    this.onDelete,
    this.onEdit,
    this.onRetry,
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

  Color get _statusColor {
    switch (widget.aiStatus) {
      case AiNoteStatus.succeeded:
        return AppTheme.primary;
      case AiNoteStatus.failed:
        return Colors.redAccent;
      case AiNoteStatus.processing:
        return Colors.orangeAccent;
      case AiNoteStatus.queued:
      default:
        return Colors.white60;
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
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppTheme.surface.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppTheme.border.withValues(alpha: 0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(Icons.bolt, color: _statusColor, size: 16),
                  const SizedBox(width: 4),
                  Text(
                    '$_statusLabel | ${widget.time}',
                    style: TextStyle(
                      color: _statusColor,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.5,
                    ),
                  ),
                ],
              ),
              Row(
                children: [
                  if (widget.onEdit != null)
                    IconButton(
                      onPressed: widget.onEdit,
                      icon: const Icon(
                        Icons.edit_outlined,
                        color: Colors.white38,
                        size: 20,
                      ),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      visualDensity: VisualDensity.compact,
                    ),
                  if (widget.onEdit != null && widget.onDelete != null)
                    const SizedBox(width: 12),
                  if (widget.onDelete != null)
                    IconButton(
                      onPressed: widget.onDelete,
                      icon: const Icon(
                        Icons.delete_outline,
                        color: Colors.white38,
                        size: 20,
                      ),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      visualDensity: VisualDensity.compact,
                    ),
                  if (widget.onEdit == null && widget.onDelete == null)
                    const Icon(
                      Icons.more_vert,
                      color: Colors.white38,
                      size: 20,
                    ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            widget.title,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: Colors.white,
              height: 1.2,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _displayContent,
            style: TextStyle(
              fontSize: 14,
              color: widget.aiStatus == AiNoteStatus.failed && !_showOriginal
                  ? Colors.redAccent.shade100
                  : Colors.white70,
              height: 1.6,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: widget.tags
                    .map(
                      (tag) => Container(
                        margin: const EdgeInsets.only(right: 8),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.border,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          '#$tag',
                          style: const TextStyle(
                            color: Colors.white38,
                            fontSize: 10,
                          ),
                        ),
                      ),
                    )
                    .toList(),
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
                        backgroundColor: Colors.redAccent.withValues(alpha: 0.12),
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
                          backgroundColor: AppTheme.primary.withValues(alpha: 0.1),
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
