import 'dart:io';

import 'package:flutter/material.dart';
import 'package:mind_flow/ai/ai_note_status.dart';
import 'package:mind_flow/theme/app_theme.dart';

enum NoteCardViewMode { grid, list }

const _aiSuccessColor = Color(0xFF34D27A);
const _aiWorkingColor = Color(0xFFFFC247);

class NoteCard extends StatefulWidget {
  final String title;
  final String content;
  final String originalContent;
  final List<String> attachmentPaths;
  final bool isPinned;
  final NoteCardViewMode viewMode;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final VoidCallback? onCopy;
  final VoidCallback? onDelete;
  final VoidCallback? onSend;
  final VoidCallback? onPin;
  final VoidCallback? onReviewAi;
  final VoidCallback? onAiStatusTap;
  final String aiStatus;
  final String? aiError;
  final int pendingSuggestionCount;
  final bool hasAiFailure;

  const NoteCard({
    super.key,
    required this.title,
    required this.content,
    required this.originalContent,
    this.attachmentPaths = const <String>[],
    required this.viewMode,
    this.isPinned = false,
    this.onTap,
    this.onLongPress,
    this.onCopy,
    this.onDelete,
    this.onSend,
    this.onPin,
    this.onReviewAi,
    this.onAiStatusTap,
    this.aiStatus = AiNoteStatus.queued,
    this.aiError,
    this.pendingSuggestionCount = 0,
    this.hasAiFailure = false,
  });

  @override
  State<NoteCard> createState() => _NoteCardState();
}

class _NoteCardState extends State<NoteCard> {
  bool _showOriginal = true;

  bool get _canToggleOriginal {
    final original = widget.originalContent.trim();
    final current = widget.content.trim();
    return original.isNotEmpty && original != current;
  }

  String get _displayContent {
    if (_showOriginal || widget.content.trim().isEmpty) {
      return widget.originalContent.trim().isEmpty
          ? (widget.attachmentPaths.isEmpty
              ? 'Open the note to add more details.'
              : 'Photo note')
          : widget.originalContent;
    }
    return widget.content;
  }

  Widget? _buildStatusBadge({required bool compact}) {
    if (widget.pendingSuggestionCount > 0) {
      return _StatusBadge(
        text: '${widget.pendingSuggestionCount}',
        icon: Icons.auto_awesome_rounded,
        color: AppTheme.primary,
        onTap: widget.onReviewAi,
        compact: compact,
      );
    }
    return null;
  }

  Widget _buildAiStateControl({
    required BuildContext context,
    required Color defaultColor,
    required bool compact,
  }) {
    switch (widget.aiStatus) {
      case AiNoteStatus.queued:
      case AiNoteStatus.processing:
      case AiNoteStatus.retrying:
        return _ProcessingAiIndicator(
          compact: compact,
          color: _aiWorkingColor,
        );
      case AiNoteStatus.failed:
        return _ActionIcon(
          icon: Icons.refresh_rounded,
          onPressed: widget.onAiStatusTap,
          color: Colors.redAccent,
          compact: compact,
        );
      case AiNoteStatus.succeeded:
        if (_canToggleOriginal) {
          return _ActionIcon(
            icon: Icons.history_toggle_off_rounded,
            onPressed: () {
              setState(() {
                _showOriginal = !_showOriginal;
              });
            },
            color: _aiSuccessColor,
            compact: compact,
          );
        }
        return _ActionIcon(
          icon: Icons.check_circle_outline_rounded,
          onPressed: widget.onAiStatusTap,
          color: _aiSuccessColor,
          compact: compact,
        );
      default:
        return _ActionIcon(
          icon: Icons.history_toggle_off_rounded,
          onPressed: _canToggleOriginal
              ? () {
                  setState(() {
                    _showOriginal = !_showOriginal;
                  });
                }
              : widget.onAiStatusTap,
          color: defaultColor,
          compact: compact,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final onSurface = theme.colorScheme.onSurface;
    final borderColor = widget.isPinned
        ? AppTheme.primary.withValues(alpha: 0.75)
        : (isDark
            ? AppTheme.border.withValues(alpha: 0.85)
            : Colors.black.withValues(alpha: 0.08));
    final backgroundColor = widget.isPinned
        ? (isDark ? const Color(0xFF110D02) : const Color(0xFFFFF6E3))
        : (isDark
            ? const Color(0xFF070A12)
            : Colors.white.withValues(alpha: 0.96));
    final iconColor =
        widget.isPinned ? AppTheme.primary : onSurface.withValues(alpha: 0.42);
    final cardHeight = widget.viewMode == NoteCardViewMode.grid ? 248.0 : 204.0;
    final hasAttachments = widget.attachmentPaths.isNotEmpty;

    return SizedBox(
      height: cardHeight,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: backgroundColor,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: borderColor),
          boxShadow: isDark
              ? null
              : [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.04),
                    blurRadius: 14,
                    offset: const Offset(0, 6),
                  ),
                ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(24),
            onTap: widget.onTap,
            onLongPress: widget.onLongPress,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(13, 13, 13, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final compactHeader = constraints.maxWidth < 170;
                      final statusBadge = _buildStatusBadge(compact: compactHeader);

                      final titleRow = Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _ActionIcon(
                            icon: widget.isPinned
                                ? Icons.push_pin
                                : Icons.push_pin_outlined,
                            color: iconColor,
                            onPressed: widget.onPin,
                            compact: compactHeader,
                          ),
                          SizedBox(width: compactHeader ? 4 : 6),
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Text(
                                widget.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: widget.viewMode == NoteCardViewMode.grid
                                      ? 15
                                      : 16,
                                  height: 1.14,
                                  fontWeight: FontWeight.w700,
                                  color: onSurface,
                                ),
                              ),
                            ),
                          ),
                          if (!compactHeader && statusBadge != null) ...[
                            const SizedBox(width: 6),
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: statusBadge,
                            ),
                          ],
                        ],
                      );

                      if (!compactHeader || statusBadge == null) {
                        return titleRow;
                      }

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          titleRow,
                          const SizedBox(height: 6),
                          Align(
                            alignment: Alignment.centerRight,
                            child: statusBadge,
                          ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            _displayContent,
                            maxLines: hasAttachments
                                ? (widget.viewMode == NoteCardViewMode.grid ? 2 : 2)
                                : 4,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13.5,
                              height: 1.5,
                              color: onSurface.withValues(alpha: 0.72),
                            ),
                          ),
                        ),
                        if (hasAttachments) ...[
                          const SizedBox(height: 8),
                          _NoteAttachmentStrip(
                            attachmentPaths: widget.attachmentPaths,
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    height: 1,
                    color: borderColor.withValues(alpha: 0.42),
                  ),
                  const SizedBox(height: 4),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final compactActions = constraints.maxWidth < 186;
                      return Row(
                        children: [
                          Expanded(
                            child: Wrap(
                              spacing: 1,
                              runSpacing: 1,
                              children: [
                                _ActionIcon(
                                  icon: Icons.content_copy_outlined,
                                  onPressed: widget.onCopy,
                                  color: onSurface.withValues(alpha: 0.52),
                                  compact: compactActions,
                                ),
                                _ActionIcon(
                                  icon: Icons.send_outlined,
                                  onPressed: widget.onSend,
                                  color: onSurface.withValues(alpha: 0.52),
                                  compact: compactActions,
                                ),
                                _ActionIcon(
                                  icon: Icons.delete_outline_rounded,
                                  onPressed: widget.onDelete,
                                  color: onSurface.withValues(alpha: 0.52),
                                  compact: compactActions,
                                ),
                              ],
                            ),
                          ),
                          _buildAiStateControl(
                            context: context,
                            defaultColor: onSurface.withValues(alpha: 0.52),
                            compact: compactActions,
                          ),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ActionIcon extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onPressed;
  final Color color;
  final bool compact;

  const _ActionIcon({
    required this.icon,
    required this.onPressed,
    required this.color,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: onPressed,
      icon: Icon(icon, size: compact ? 16 : 18, color: color),
      splashRadius: compact ? 18 : 20,
      constraints: BoxConstraints.tightFor(
        width: compact ? 28 : 34,
        height: compact ? 28 : 34,
      ),
      padding: EdgeInsets.zero,
      visualDensity: VisualDensity.compact,
    );
  }
}

class _StatusBadge extends StatelessWidget {
  final String text;
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;
  final bool compact;

  const _StatusBadge({
    required this.text,
    required this.icon,
    required this.color,
    required this.onTap,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 7 : 8,
          vertical: compact ? 4 : 5,
        ),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: compact ? 12 : 14, color: color),
            SizedBox(width: compact ? 3 : 4),
            Text(
              text,
              style: TextStyle(
                color: color,
                fontSize: compact ? 10 : 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProcessingAiIndicator extends StatelessWidget {
  final bool compact;
  final Color color;

  const _ProcessingAiIndicator({
    required this.compact,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final size = compact ? 18.0 : 20.0;
    final containerSize = compact ? 28.0 : 34.0;

    return SizedBox(
      width: containerSize,
      height: containerSize,
      child: Center(
        child: SizedBox(
          width: size,
          height: size,
          child: CircularProgressIndicator(
            strokeWidth: compact ? 2 : 2.2,
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
      ),
    );
  }
}

class _NoteAttachmentStrip extends StatelessWidget {
  const _NoteAttachmentStrip({
    required this.attachmentPaths,
  });

  final List<String> attachmentPaths;

  @override
  Widget build(BuildContext context) {
    final visiblePaths = attachmentPaths.take(3).toList(growable: false);

    return Row(
      children: [
        for (var index = 0; index < visiblePaths.length; index++) ...[
          _NoteAttachmentThumb(
            imagePath: visiblePaths[index],
            extraCount: index == 2 && attachmentPaths.length > 3
                ? attachmentPaths.length - 3
                : null,
          ),
          if (index != visiblePaths.length - 1) const SizedBox(width: 8),
        ],
      ],
    );
  }
}

class _NoteAttachmentThumb extends StatelessWidget {
  const _NoteAttachmentThumb({
    required this.imagePath,
    this.extraCount,
  });

  final String imagePath;
  final int? extraCount;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Image.file(
            File(imagePath),
            width: 46,
            height: 46,
            fit: BoxFit.cover,
            errorBuilder: (context, error, stackTrace) {
              return Container(
                width: 46,
                height: 46,
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                alignment: Alignment.center,
                child: const Icon(Icons.image_outlined, size: 18),
              );
            },
          ),
          if (extraCount != null && extraCount! > 0)
            Container(
              width: 46,
              height: 46,
              color: Colors.black.withValues(alpha: 0.56),
              alignment: Alignment.center,
              child: Text(
                '+$extraCount',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
