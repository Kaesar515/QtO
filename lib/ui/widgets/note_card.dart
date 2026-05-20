import 'dart:io';

import 'package:flutter/material.dart';
import 'package:mind_flow/ai/ai_note_status.dart';
import 'package:mind_flow/theme/app_theme.dart';
import 'package:mind_flow/ui/widgets/local_image_viewer.dart';
import 'package:mind_flow/ui/widgets/slow_pulse_indicator.dart';

enum NoteCardViewMode { grid, list }

enum NoteCardPerformanceMode { normal, scrolling, queueActive, queueHot }

enum NoteCardAiIndicatorMode { idle, queued, active }

typedef NoteCardStatusBadgeBuilder = Widget? Function(
  BuildContext context,
  bool compact,
);

typedef NoteCardAiStateControlBuilder = Widget Function(
  BuildContext context,
  NoteCardAiStateControlConfig config,
);

const _aiSuccessColor = Color(0xFF34D27A);
const _aiWorkingColor = Color(0xFFFFC247);
const _noteCardBorderRadius = BorderRadius.all(Radius.circular(24));
const _noteCardContentPadding = EdgeInsets.fromLTRB(13, 13, 13, 8);
final RegExp _checklistPrefixPattern = RegExp(r'\[[ x]\]\s+');

class NoteCard extends StatefulWidget {
  final String title;
  final String content;
  final String originalContent;
  final List<String> tagPreview;
  final List<String> attachmentPaths;
  final bool isPinned;
  final NoteCardViewMode viewMode;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final GestureLongPressStartCallback? onLongPressStart;
  final VoidCallback? onCopy;
  final VoidCallback? onDelete;
  final VoidCallback? onSend;
  final VoidCallback? onPin;
  final Widget? aiFlowChipSlot;
  final VoidCallback? onReviewAi;
  final VoidCallback? onAiStatusTap;
  final Widget? dragHandle;
  final bool? showOriginal;
  final ValueChanged<bool>? onVersionChanged;
  final String aiStatus;
  final String? aiError;
  final String? aiFlowLabel;
  final int pendingSuggestionCount;
  final int? colorIndex;
  final bool hasAiFailure;
  final bool isChecklist;
  final bool dragging;
  final NoteCardPerformanceMode performanceMode;
  final NoteCardAiIndicatorMode aiIndicatorMode;
  final bool? gridCompactHeader;
  final NoteCardStatusBadgeBuilder? statusBadgeBuilder;
  final NoteCardAiStateControlBuilder? aiStateControlBuilder;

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
    this.onLongPressStart,
    this.onCopy,
    this.onDelete,
    this.onSend,
    this.onPin,
    this.aiFlowChipSlot,
    this.onReviewAi,
    this.onAiStatusTap,
    this.dragHandle,
    this.showOriginal,
    this.onVersionChanged,
    this.aiStatus = AiNoteStatus.queued,
    this.aiError,
    this.aiFlowLabel,
    this.pendingSuggestionCount = 0,
    this.colorIndex,
    this.tagPreview = const <String>[],
    this.hasAiFailure = false,
    this.isChecklist = false,
    this.dragging = false,
    this.performanceMode = NoteCardPerformanceMode.normal,
    this.aiIndicatorMode = NoteCardAiIndicatorMode.idle,
    this.gridCompactHeader,
    this.statusBadgeBuilder,
    this.aiStateControlBuilder,
  });

  @override
  State<NoteCard> createState() => _NoteCardState();
}

class _NoteCardState extends State<NoteCard> {
  bool _showOriginalState = false;

  bool get _showOriginal => widget.showOriginal ?? _showOriginalState;

  void _setShowOriginal(bool value) {
    widget.onVersionChanged?.call(value);
    if (widget.showOriginal == null) {
      setState(() {
        _showOriginalState = value;
      });
    }
  }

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
      return NoteCardStatusBadge(
        text: '${widget.pendingSuggestionCount}',
        icon: Icons.auto_awesome_rounded,
        color: AppTheme.primary,
        onTap: widget.onReviewAi,
        compact: compact,
      );
    }
    return null;
  }

  NoteCardAiStateControlConfig _aiStateControlConfig({
    required Color defaultColor,
    required bool compact,
  }) {
    return NoteCardAiStateControlConfig(
      aiStatus: widget.aiStatus,
      compact: compact,
      defaultColor: defaultColor,
      canToggleOriginal: _canToggleOriginal,
      onToggleOriginal: _canToggleOriginal
          ? () => _setShowOriginal(!_showOriginal)
          : null,
      onTap: widget.onAiStatusTap,
    );
  }

  Widget _buildAiStateControl({
    required BuildContext context,
    required Color defaultColor,
    required bool compact,
  }) {
    final builder = widget.aiStateControlBuilder;
    final config = _aiStateControlConfig(
      defaultColor: defaultColor,
      compact: compact,
    );
    if (builder != null) {
      return builder(context, config);
    }
    return NoteCardAiStateControl(
      config: config,
      aiIndicatorMode: widget.aiIndicatorMode,
    );
  }

  List<BoxShadow> _panelShadow(BuildContext context) {
    switch (widget.performanceMode) {
      case NoteCardPerformanceMode.normal:
        if (widget.viewMode == NoteCardViewMode.grid) {
          return const <BoxShadow>[];
        }
        if (AppTheme.isDark(context)) {
          return const <BoxShadow>[
            BoxShadow(
              color: Color(0x52000000),
              blurRadius: 22,
              offset: Offset(0, 14),
            ),
          ];
        }
        return const <BoxShadow>[
          BoxShadow(
            color: Color(0x100E1218),
            blurRadius: 14,
            offset: Offset(0, 5),
          ),
        ];
      case NoteCardPerformanceMode.scrolling:
        return const <BoxShadow>[];
      case NoteCardPerformanceMode.queueActive:
        if (widget.viewMode == NoteCardViewMode.grid) {
          return const <BoxShadow>[];
        }
        if (AppTheme.isDark(context)) {
          return const <BoxShadow>[
            BoxShadow(
              color: Color(0x3A000000),
              blurRadius: 14,
              offset: Offset(0, 8),
            ),
          ];
        }
        return const <BoxShadow>[
          BoxShadow(
            color: Color(0x120E1218),
            blurRadius: 14,
            offset: Offset(0, 6),
          ),
        ];
      case NoteCardPerformanceMode.queueHot:
        return const <BoxShadow>[];
    }
  }

  int _attachmentPreviewLimit() {
    if (widget.viewMode == NoteCardViewMode.grid) {
      return 1;
    }
    return switch (widget.performanceMode) {
      NoteCardPerformanceMode.normal => 3,
      NoteCardPerformanceMode.scrolling => 1,
      NoteCardPerformanceMode.queueActive => 2,
      NoteCardPerformanceMode.queueHot => 1,
    };
  }

  bool get _isGrid => widget.viewMode == NoteCardViewMode.grid;

  bool get _isGridBusy =>
      _isGrid &&
      (widget.performanceMode == NoteCardPerformanceMode.queueActive ||
          widget.performanceMode == NoteCardPerformanceMode.queueHot);

  bool get _showBottomActions => true;

  bool get _showDivider => !_isGrid;

  int get _gridContentMaxLines {
    if (!_isGrid) {
      return 3;
    }
    if (_isGridBusy) {
      return 1;
    }

    final hasAttachments = widget.attachmentPaths.isNotEmpty;
    final hasTags = widget.tagPreview.isNotEmpty;
    if (hasAttachments) {
      return 1;
    }
    if (hasTags) {
      return 2;
    }
    return 2;
  }

  Widget _buildChecklistPreview(
    BuildContext context, {
    required String displayContent,
    int maxLines = 3,
  }) {
    final theme = Theme.of(context);
    final onSurface = theme.colorScheme.onSurface;
    final lines = displayContent
        .split('\n')
        .where((l) => l.trim().isNotEmpty)
        .take(maxLines)
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final line in lines)
          Builder(
            builder: (context) {
              final trimmedLine = line.trim();
              final checked = trimmedLine.startsWith('[x]');
              return Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: Row(
                  children: [
                    Icon(
                      checked
                          ? Icons.check_box
                          : Icons.check_box_outline_blank,
                      size: 14,
                      color: checked
                          ? AppTheme.primary
                          : onSurface.withValues(alpha: 0.42),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        line.replaceFirst(_checklistPrefixPattern, ''),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          decoration:
                              checked ? TextDecoration.lineThrough : null,
                          color: checked
                              ? onSurface.withValues(alpha: 0.42)
                              : onSurface.withValues(alpha: 0.72),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
      ],
    );
  }

  Widget _buildListHeader(
    BuildContext context, {
    required Color iconColor,
    required Color onSurface,
  }) {
    final statusBadge = widget.statusBadgeBuilder?.call(context, false);
    final fallbackStatusBadge = _buildStatusBadge(compact: false);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (statusBadge != null)
          statusBadge
        else if (fallbackStatusBadge != null) ...[
          Align(
            alignment: Alignment.centerRight,
            child: fallbackStatusBadge,
          ),
          const SizedBox(height: 4),
        ],
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _ActionIcon(
              icon: widget.isPinned ? Icons.push_pin : Icons.push_pin_outlined,
              color: iconColor,
              onPressed: widget.onPin,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  widget.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 16,
                    height: 1.14,
                    fontWeight: FontWeight.w700,
                    color: onSurface,
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildGridHeader({
    required BuildContext context,
    required Color iconColor,
    required Color onSurface,
  }) {
    final compactHeader = widget.gridCompactHeader;
    if (compactHeader != null) {
      return _buildGridHeaderContent(
        context: context,
        compactHeader: compactHeader,
        iconColor: iconColor,
        onSurface: onSurface,
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) => _buildGridHeaderContent(
        context: context,
        compactHeader: constraints.maxWidth < 170,
        iconColor: iconColor,
        onSurface: onSurface,
      ),
    );
  }

  Widget _buildGridHeaderContent({
    required BuildContext context,
    required bool compactHeader,
    required Color iconColor,
    required Color onSurface,
  }) {
    final statusBadge = widget.statusBadgeBuilder?.call(context, true);
    final fallbackStatusBadge = _buildStatusBadge(compact: true);

    final titleRow = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _ActionIcon(
          icon: widget.isPinned ? Icons.push_pin : Icons.push_pin_outlined,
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
                fontSize: 15,
                height: 1.14,
                fontWeight: FontWeight.w700,
                color: onSurface,
              ),
            ),
          ),
        ),
      ],
    );

    if (statusBadge == null && fallbackStatusBadge == null) {
      return titleRow;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (statusBadge != null)
          statusBadge
        else ...[
          Align(
            alignment: Alignment.centerRight,
            child: fallbackStatusBadge!,
          ),
          const SizedBox(height: 4),
        ],
        titleRow,
      ],
    );
  }

  Widget _buildListActions(BuildContext context, {required Color onSurface}) {
    return Row(
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _ActionIcon(
              icon: Icons.content_copy_outlined,
              onPressed: widget.onCopy,
              color: onSurface.withValues(alpha: 0.62),
            ),
            const SizedBox(width: 2),
            _ActionIcon(
              icon: Icons.send_outlined,
              onPressed: widget.onSend,
              color: onSurface.withValues(alpha: 0.62),
            ),
            const SizedBox(width: 2),
            _ActionIcon(
              icon: Icons.delete_outline_rounded,
              onPressed: widget.onDelete,
              color: onSurface.withValues(alpha: 0.62),
            ),
          ],
        ),
        const Spacer(),
        _buildAiStateControl(
          context: context,
          defaultColor: onSurface.withValues(alpha: 0.52),
          compact: false,
        ),
      ],
    );
  }

  Widget _buildGridActions(BuildContext context, {required Color onSurface}) {
    final iconColor = onSurface.withValues(alpha: 0.62);
    return Wrap(
      spacing: 2,
      runSpacing: 2,
      children: [
        _ActionIcon(
          icon: Icons.content_copy_outlined,
          onPressed: widget.onCopy,
          color: iconColor,
          compact: true,
        ),
        _ActionIcon(
          icon: Icons.send_outlined,
          onPressed: widget.onSend,
          color: iconColor,
          compact: true,
        ),
        _ActionIcon(
          icon: Icons.delete_outline_rounded,
          onPressed: widget.onDelete,
          color: iconColor,
          compact: true,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final onSurface = theme.colorScheme.onSurface;
    final borderColor = widget.isPinned
        ? AppTheme.primary.withValues(alpha: 0.8)
        : AppTheme.borderColorFor(context, opacity: 0.9);
    final backgroundColor =
        AppTheme.noteSurfaceColor(context, widget.colorIndex);
    final hasTags = widget.tagPreview.isNotEmpty;
    final aiFlowChipSlot = widget.aiFlowChipSlot;
    final aiFlowLabel = widget.aiFlowLabel?.trim();
    final iconColor =
        widget.isPinned ? AppTheme.primary : onSurface.withValues(alpha: 0.52);
    final hasAttachments = widget.attachmentPaths.isNotEmpty;
    final textScaleFactor = MediaQuery.textScalerOf(context).scale(1.0);
    final gridHeightBoost = textScaleFactor > 1
        ? ((textScaleFactor - 1) * 60).clamp(0, 36).toDouble()
        : 0.0;
    final displayContent = _displayContent;
    final cardHeight = widget.viewMode == NoteCardViewMode.grid
        ? ((hasAttachments || hasTags) ? 282.0 : 260.0) + gridHeightBoost
        : 208.0;
    final contentMaxLines = widget.viewMode == NoteCardViewMode.grid
        ? _gridContentMaxLines
        : (hasAttachments ? 2 : 3);

    final materialChild = Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: _noteCardBorderRadius,
        onTap: widget.onTap,
        child: Padding(
          padding: _noteCardContentPadding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              widget.viewMode == NoteCardViewMode.list
                  ? _buildListHeader(
                      context,
                      iconColor: iconColor,
                      onSurface: onSurface,
                    )
                  : _buildGridHeader(
                      context: context,
                      iconColor: iconColor,
                      onSurface: onSurface,
                    ),
              const SizedBox(height: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: widget.isChecklist
                          ? _buildChecklistPreview(
                              context,
                              displayContent: displayContent,
                              maxLines:
                                  widget.viewMode == NoteCardViewMode.grid
                                      ? (_isGridBusy ? 1 : 2)
                                      : 3,
                            )
                          : Text(
                              displayContent,
                              maxLines: contentMaxLines,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13.5,
                                height: 1.5,
                                color: onSurface.withValues(
                                  alpha: 0.78,
                                ),
                              ),
                            ),
                    ),
                    if (hasAttachments) ...[
                      const SizedBox(height: 6),
                      if (_isGridBusy)
                        _NoteAttachmentCountIndicator(
                          count: widget.attachmentPaths.length,
                        )
                      else
                        _NoteAttachmentStrip(
                          attachmentPaths: widget.attachmentPaths,
                          maxVisibleAttachments: _attachmentPreviewLimit(),
                        ),
                    ],
                    if (hasTags && (!_isGrid || !_isGridBusy)) ...[
                      const SizedBox(height: 6),
                      if (_isGrid)
                        _GridCompactTagIndicator(
                          tags: widget.tagPreview,
                        )
                      else
                        _NoteTagStrip(tags: widget.tagPreview),
                    ],
                    if (aiFlowChipSlot != null)
                      aiFlowChipSlot
                    else if (aiFlowLabel != null && aiFlowLabel.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      NoteCardAiFlowChip(
                        label: aiFlowLabel,
                        compact: widget.viewMode == NoteCardViewMode.grid,
                      ),
                    ],
                  ],
                ),
              ),
              if (_isGrid) ...[
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerRight,
                  child: _buildAiStateControl(
                    context: context,
                    defaultColor: onSurface.withValues(alpha: 0.52),
                    compact: widget.gridCompactHeader ?? false,
                  ),
                ),
              ],
              if (_showDivider) ...[
                const SizedBox(height: 8),
                Container(
                  height: 1,
                  color: borderColor.withValues(alpha: 0.7),
                ),
                const SizedBox(height: 4),
              ],
              if (_showBottomActions)
                widget.viewMode == NoteCardViewMode.list
                    ? _buildListActions(
                        context,
                        onSurface: onSurface,
                      )
                    : _buildGridActions(
                        context,
                        onSurface: onSurface,
                      ),
            ],
          ),
        ),
      ),
    );

    Widget surfaceChild = widget.dragHandle == null
        ? materialChild
        : Stack(
            fit: StackFit.expand,
            children: [
              materialChild,
              Positioned(
                top: 3,
                left: 0,
                right: 0,
                child: Align(
                  alignment: Alignment.topCenter,
                  child: widget.dragHandle!,
                ),
              ),
            ],
          );

    if (widget.onLongPress != null || widget.onLongPressStart != null) {
      surfaceChild = GestureDetector(
        behavior: HitTestBehavior.translucent,
        onLongPress: widget.onLongPress,
        onLongPressStart: widget.onLongPressStart,
        child: surfaceChild,
      );
    }

    final cardContent = DecoratedBox(
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: _noteCardBorderRadius,
        border: Border.all(color: borderColor),
        boxShadow: _panelShadow(context),
      ),
      child: surfaceChild,
    );

    return SizedBox(
      height: cardHeight,
      child: widget.dragging
          ? Opacity(
              opacity: 0.82,
              child: cardContent,
            )
          : cardContent,
    );
  }
}

@immutable
class NoteCardAiStateControlConfig {
  const NoteCardAiStateControlConfig({
    required this.aiStatus,
    required this.compact,
    required this.defaultColor,
    required this.canToggleOriginal,
    this.onToggleOriginal,
    this.onTap,
  });

  final String aiStatus;
  final bool compact;
  final Color defaultColor;
  final bool canToggleOriginal;
  final VoidCallback? onToggleOriginal;
  final VoidCallback? onTap;
}

class NoteCardAiStateControl extends StatelessWidget {
  const NoteCardAiStateControl({
    super.key,
    required this.config,
    required this.aiIndicatorMode,
  });

  final NoteCardAiStateControlConfig config;
  final NoteCardAiIndicatorMode aiIndicatorMode;

  @override
  Widget build(BuildContext context) {
    switch (config.aiStatus) {
      case AiNoteStatus.queued:
        return _QueuedAiIndicator(
          compact: config.compact,
          color: _aiWorkingColor,
          onTap: config.onTap,
        );
      case AiNoteStatus.processing:
        return _ProcessingAiIndicator(
          compact: config.compact,
          color: _aiWorkingColor,
          active: aiIndicatorMode == NoteCardAiIndicatorMode.active,
          onTap: config.onTap,
        );
      case AiNoteStatus.retrying:
        return aiIndicatorMode == NoteCardAiIndicatorMode.active
            ? _ProcessingAiIndicator(
                compact: config.compact,
                color: _aiWorkingColor,
                active: true,
                onTap: config.onTap,
              )
            : _QueuedAiIndicator(
                compact: config.compact,
                color: _aiWorkingColor,
                icon: Icons.sync_rounded,
                onTap: config.onTap,
              );
      case AiNoteStatus.dismissed:
        return _ActionIcon(
          icon: Icons.auto_awesome_outlined,
          onPressed: config.onTap,
          color: config.defaultColor,
          compact: config.compact,
        );
      case AiNoteStatus.failed:
        return _ActionIcon(
          icon: Icons.replay_rounded,
          onPressed: config.onTap,
          color: AppTheme.secondary,
          compact: config.compact,
        );
      case AiNoteStatus.succeeded:
        if (config.canToggleOriginal) {
          return _ActionIcon(
            icon: Icons.history_toggle_off_rounded,
            onPressed: config.onToggleOriginal,
            color: _aiSuccessColor,
            compact: config.compact,
          );
        }
        return _ActionIcon(
          icon: Icons.check_circle_outline_rounded,
          onPressed: config.onTap,
          color: _aiSuccessColor,
          compact: config.compact,
        );
      default:
        return _ActionIcon(
          icon: Icons.history_toggle_off_rounded,
          onPressed: config.canToggleOriginal
              ? config.onToggleOriginal
              : config.onTap,
          color: config.defaultColor,
          compact: config.compact,
        );
    }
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
      icon: Icon(icon, size: compact ? 15 : 18, color: color),
      splashRadius: compact ? 16 : 20,
      constraints: BoxConstraints.tightFor(
        width: compact ? 24 : 34,
        height: compact ? 24 : 34,
      ),
      padding: EdgeInsets.zero,
      visualDensity: VisualDensity.compact,
    );
  }
}

class NoteCardStatusBadge extends StatelessWidget {
  final String text;
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;
  final bool compact;

  const NoteCardStatusBadge({
    super.key,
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
  final bool active;
  final VoidCallback? onTap;

  const _ProcessingAiIndicator({
    required this.compact,
    required this.color,
    required this.active,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    if (!active) {
      return _QueuedAiIndicator(
        compact: compact,
        color: color,
        onTap: onTap,
      );
    }
    final containerSize = compact ? 28.0 : 34.0;

    return InkResponse(
      onTap: onTap,
      radius: compact ? 18 : 20,
      child: SizedBox(
        width: containerSize,
        height: containerSize,
        child: Center(
          child: SlowPulseIndicator(
            color: color,
            size: compact ? 8 : 9,
            haloSize: compact ? 20 : 24,
          ),
        ),
      ),
    );
  }
}

class _QueuedAiIndicator extends StatelessWidget {
  const _QueuedAiIndicator({
    required this.compact,
    required this.color,
    this.icon = Icons.schedule_rounded,
    this.onTap,
  });

  final bool compact;
  final Color color;
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return _ActionIcon(
      icon: icon,
      onPressed: onTap,
      color: color,
      compact: compact,
    );
  }
}

class NoteCardAiFlowChip extends StatelessWidget {
  const NoteCardAiFlowChip({
    super.key,
    required this.label,
    required this.compact,
  });

  final String label;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      constraints: const BoxConstraints(maxWidth: double.infinity),
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 7 : 8,
        vertical: compact ? 4 : 5,
      ),
      decoration: BoxDecoration(
        color: AppTheme.primary.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppTheme.primary.withValues(alpha: 0.18)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.route_outlined,
            size: compact ? 11 : 13,
            color: AppTheme.primary,
          ),
          SizedBox(width: compact ? 3 : 4),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.76),
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NoteAttachmentStrip extends StatelessWidget {
  const _NoteAttachmentStrip({
    required this.attachmentPaths,
    this.maxVisibleAttachments = 3,
  });

  final List<String> attachmentPaths;
  final int maxVisibleAttachments;

  @override
  Widget build(BuildContext context) {
    final visibleCount = attachmentPaths.length < maxVisibleAttachments
        ? attachmentPaths.length
        : maxVisibleAttachments;

    return Row(
      children: [
        for (var index = 0; index < visibleCount; index++) ...[
          _NoteAttachmentThumb(
            imagePath: attachmentPaths[index],
            extraCount: index == visibleCount - 1 &&
                    attachmentPaths.length > visibleCount
                ? attachmentPaths.length - visibleCount
                : null,
          ),
          if (index != visibleCount - 1) const SizedBox(width: 8),
        ],
      ],
    );
  }
}

class _NoteAttachmentCountIndicator extends StatelessWidget {
  const _NoteAttachmentCountIndicator({
    required this.count,
  });

  final int count;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final onSurface = theme.colorScheme.onSurface;

    return Container(
      key: const ValueKey<String>('note-attachment-count-indicator'),
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
      decoration: BoxDecoration(
        color: AppTheme.softSurfaceColor(context),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: onSurface.withValues(alpha: 0.08),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.image_outlined,
            size: 13,
            color: onSurface.withValues(alpha: 0.58),
          ),
          const SizedBox(width: 4),
          Text(
            count == 1 ? '1 photo' : '$count photos',
            style: TextStyle(
              fontSize: 10,
              height: 1.1,
              fontWeight: FontWeight.w700,
              color: onSurface.withValues(alpha: 0.62),
            ),
          ),
        ],
      ),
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
    final imageProvider = ResizeImage(
      FileImage(File(imagePath)),
      width: 92,
      height: 92,
    );

    return InkWell(
      key: ValueKey<String>('note-attachment-thumb-$imagePath'),
      onTap: () => showLocalImageViewer(context, imagePath: imagePath),
      borderRadius: BorderRadius.circular(14),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Image(
              image: imageProvider,
              width: 46,
              height: 46,
              fit: BoxFit.cover,
              filterQuality: FilterQuality.low,
              errorBuilder: (context, error, stackTrace) {
                return Container(
                  width: 46,
                  height: 46,
                  color: AppTheme.softSurfaceColor(context),
                  alignment: Alignment.center,
                  child: const Icon(Icons.image_outlined, size: 18),
                );
              },
            ),
            if (extraCount != null && extraCount! > 0)
              Container(
                width: 46,
                height: 46,
                color:
                    Theme.of(context).colorScheme.scrim.withValues(alpha: 0.54),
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
      ),
    );
  }
}

class _GridCompactTagIndicator extends StatelessWidget {
  const _GridCompactTagIndicator({
    required this.tags,
  });

  final List<String> tags;

  @override
  Widget build(BuildContext context) {
    if (tags.isEmpty) {
      return const SizedBox.shrink();
    }

    final first = tags.first;
    final normalizedFirst = first.startsWith('#') ? first : '#$first';
    final extra = tags.length - 1;
    final label = extra > 0 ? '$normalizedFirst +$extra' : normalizedFirst;

    return Text(
      label,
      key: const ValueKey<String>('note-grid-compact-tag-indicator'),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(
        color: AppTheme.primary,
        fontSize: 10,
        height: 1.1,
        fontWeight: FontWeight.w700,
      ),
    );
  }
}

class _NoteTagStrip extends StatelessWidget {
  final List<String> tags;

  const _NoteTagStrip({required this.tags});

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 6,
      children: tags
          .map(
            (tag) => Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: AppTheme.primary.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: AppTheme.primary.withValues(alpha: 0.18),
                ),
              ),
              child: Text(
                tag.startsWith('#') ? tag : '#$tag',
                style: const TextStyle(
                  color: AppTheme.primary,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          )
          .toList(),
    );
  }
}
