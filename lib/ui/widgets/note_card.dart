import 'package:flutter/material.dart';
import 'package:mind_flow/theme/app_theme.dart';

class NoteCard extends StatefulWidget {
  final String title;
  final String content;
  final String originalContent;
  final String time;
  final List<String> tags;
  final bool isAiRefined;
  final VoidCallback? onDelete;
  final VoidCallback? onEdit;

  const NoteCard({
    super.key,
    required this.title,
    required this.content,
    required this.originalContent,
    required this.time,
    this.tags = const [],
    this.isAiRefined = true,
    this.onDelete,
    this.onEdit,
  });

  @override
  State<NoteCard> createState() => _NoteCardState();
}

class _NoteCardState extends State<NoteCard> {
  bool _showOriginal = false;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppTheme.surface.withOpacity(0.4),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppTheme.border.withOpacity(0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header: AI Status & More
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Icon(Icons.bolt, color: AppTheme.primary, size: 16),
                  const SizedBox(width: 4),
                  Text(
                    'REFINED AI • ${widget.time}',
                    style: const TextStyle(
                      color: AppTheme.primary,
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
                      icon: const Icon(Icons.edit_outlined, color: Colors.white38, size: 20),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      visualDensity: VisualDensity.compact,
                    ),
                  if (widget.onEdit != null && widget.onDelete != null)
                    const SizedBox(width: 12),
                  if (widget.onDelete != null)
                    IconButton(
                      onPressed: widget.onDelete,
                      icon: const Icon(Icons.delete_outline, color: Colors.white38, size: 20),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      visualDensity: VisualDensity.compact,
                    ),
                  if (widget.onEdit == null && widget.onDelete == null)
                    const Icon(Icons.more_vert, color: Colors.white38, size: 20),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          
          // Title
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
          
          // Content
          Text(
            _showOriginal ? widget.originalContent : widget.content,
            style: const TextStyle(
              fontSize: 14,
              color: Colors.white70,
              height: 1.6,
            ),
          ),
          const SizedBox(height: 16),
          
          // Footer: Avatars / Tags & Toggle
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // Left: Tags (or Avatars)
              Row(
                children: widget.tags.map((tag) => Container(
                  margin: const EdgeInsets.only(right: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppTheme.border,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    '#$tag',
                    style: const TextStyle(color: Colors.white38, fontSize: 10),
                  ),
                )).toList(),
              ),
              
              // Right: Toggle Button
              TextButton(
                onPressed: () => setState(() => _showOriginal = !_showOriginal),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  backgroundColor: AppTheme.primary.withOpacity(0.1),
                  side: BorderSide(color: AppTheme.primary.withOpacity(0.2)),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                child: Text(
                  _showOriginal ? 'SHOW REFINED' : 'SHOW ORIGINAL',
                  style: const TextStyle(
                    color: AppTheme.primary,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
