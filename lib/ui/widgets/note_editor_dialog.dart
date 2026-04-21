import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:mind_flow/ai/ai_note_status.dart';
import 'package:mind_flow/ai/application/ai_note_processor.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/label_codec.dart';
import 'package:mind_flow/database/notes_repository.dart';
import 'package:mind_flow/theme/app_theme.dart';
import 'package:mind_flow/ui/widgets/label_management_dialog.dart';

const _defaultNewNoteTitle = 'New Note';

enum _EditorTextTool { small, normal, large, bold, italic, underline }

enum NoteEditorContentVersion { refined, original }

class NoteEditorDialog extends ConsumerStatefulWidget {
  const NoteEditorDialog({
    super.key,
    this.note,
    this.initialAttachments = const <NoteAttachment>[],
    this.initialContentVersion = NoteEditorContentVersion.refined,
    this.onContentVersionChanged,
  });

  final Note? note;
  final List<NoteAttachment> initialAttachments;
  final NoteEditorContentVersion initialContentVersion;
  final ValueChanged<NoteEditorContentVersion>? onContentVersionChanged;

  @override
  ConsumerState<NoteEditorDialog> createState() => _NoteEditorDialogState();
}

class _NoteEditorDialogState extends ConsumerState<NoteEditorDialog> {
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _contentController = TextEditingController();
  final ImagePicker _imagePicker = ImagePicker();

  late List<NoteAttachment> _keptExistingAttachments;
  final List<String> _pendingAttachmentPaths = <String>[];
  late Set<String> _selectedLabels;
  bool _isSaving = false;
  int? _selectedColorIndex;
  bool _isChecklist = false;
  bool _isFullscreen = false;
  bool _isPinned = false;
  bool _isArchived = false;
  bool _allowRoutePop = false;
  bool _isClosing = false;
  late NoteEditorContentVersion _contentVersion;
  late String _originalDraftContent;
  String? _refinedDraftContent;

  bool get _isEditing => widget.note != null;
  String? get _refinedSourceText {
    final refined = widget.note?.refinedText;
    if (refined == null || refined.trim().isEmpty) {
      return null;
    }
    return refined;
  }

  bool get _hasRefinedText => _refinedSourceText != null;
  bool get _isShowingOriginal =>
      _contentVersion == NoteEditorContentVersion.original || !_hasRefinedText;

  String _draftContentFor(NoteEditorContentVersion version) {
    if (version == NoteEditorContentVersion.original || !_hasRefinedText) {
      return _originalDraftContent;
    }
    return _refinedDraftContent ?? '';
  }

  NoteEditorContentVersion _resolveInitialContentVersion() {
    if (!_hasRefinedText) {
      return NoteEditorContentVersion.original;
    }
    return widget.initialContentVersion;
  }

  void _syncDraftFromController() {
    if (_isShowingOriginal) {
      _originalDraftContent = _contentController.text;
      return;
    }
    _refinedDraftContent = _contentController.text;
  }

  void _switchContentVersion() {
    if (!_hasRefinedText) {
      return;
    }
    _syncDraftFromController();
    final nextVersion = _isShowingOriginal
        ? NoteEditorContentVersion.refined
        : NoteEditorContentVersion.original;
    final nextText = _draftContentFor(nextVersion);
    setState(() {
      _contentVersion = nextVersion;
      _contentController.value = TextEditingValue(
        text: nextText,
        selection: TextSelection.collapsed(offset: nextText.length),
      );
    });
    widget.onContentVersionChanged?.call(nextVersion);
  }

  @override
  void initState() {
    super.initState();
    _titleController.text = widget.note?.title ?? '';
    _originalDraftContent = widget.note?.originalText ?? '';
    _refinedDraftContent = _refinedSourceText;
    _contentVersion = _resolveInitialContentVersion();
    _contentController.text = _draftContentFor(_contentVersion);
    _contentController.addListener(_syncDraftFromController);
    _keptExistingAttachments =
        List<NoteAttachment>.from(widget.initialAttachments);
    _selectedColorIndex = widget.note?.colorIndex;
    _isChecklist = widget.note?.isChecklist ?? false;
    _isPinned = widget.note?.isPinned ?? false;
    _isArchived = widget.note?.isArchived ?? false;
    _selectedLabels = decodeStoredLabels(widget.note?.tags).toSet();
  }

  @override
  void dispose() {
    _contentController.removeListener(_syncDraftFromController);
    _titleController.dispose();
    _contentController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final labelColorDefaults =
        ref.watch(labelColorDefaultsProvider).asData?.value ??
            const <String, int>{};
    final resolvedColorIndex = _selectedColorIndex ??
        resolveDefaultNoteColorForLabels(
          _selectedLabels,
          colorDefaults: labelColorDefaults,
        );
    final backgroundColor =
        AppTheme.noteSurfaceColor(context, resolvedColorIndex);
    final outerColor = AppTheme.panelSurfaceColor(context);

    final content = Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        backgroundColor: backgroundColor,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: _dismissWithAutoSave,
        ),
        actions: [
          if (_hasRefinedText)
            _EditorActionButton(
              icon: Icons.history_toggle_off_rounded,
              active: _isShowingOriginal,
              tooltip: _isShowingOriginal
                  ? 'Show refined version'
                  : 'Show original version',
              onTap: _switchContentVersion,
            ),
          _EditorActionButton(
            icon: _isPinned ? Icons.push_pin : Icons.push_pin_outlined,
            active: _isPinned,
            onTap: () => setState(() => _isPinned = !_isPinned),
          ),
          _EditorActionButton(
            icon: _isArchived ? Icons.archive : Icons.archive_outlined,
            active: _isArchived,
            onTap: () => setState(() => _isArchived = !_isArchived),
          ),
          _EditorActionButton(
            icon: _isFullscreen
                ? Icons.fullscreen_exit_rounded
                : Icons.open_in_full_rounded,
            onTap: () => setState(() => _isFullscreen = !_isFullscreen),
          ),
          const SizedBox(width: 8),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(
            height: 1,
            color: AppTheme.borderColorFor(context, opacity: 0.88),
          ),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(26, 22, 26, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: _titleController,
                    style: theme.textTheme.displayLarge?.copyWith(
                      fontSize: 24,
                      height: 1.05,
                    ),
                    decoration: const InputDecoration(
                      hintText: 'Title',
                      border: InputBorder.none,
                    ),
                  ),
                  const SizedBox(height: 6),
                  if (_selectedLabels.isNotEmpty) ...[
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final label in _selectedLabels)
                          _EditorLabelChip(
                            label: label,
                            onRemove: () => setState(() {
                              _selectedLabels.remove(label);
                            }),
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                  ],
                  Text(
                    _editorSubtitle(),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: AppTheme.mutedTextColor(context, opacity: 0.92),
                      letterSpacing: 0.5,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Divider(
                    height: 1,
                    color: AppTheme.borderColorFor(context, opacity: 0.74),
                  ),
                  const SizedBox(height: 20),
                  _buildContentField(context),
                  if (_keptExistingAttachments.isNotEmpty ||
                      _pendingAttachmentPaths.isNotEmpty) ...[
                    const SizedBox(height: 22),
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        for (final attachment in _keptExistingAttachments)
                          _NoteDraftAttachmentPreview(
                            imagePath: attachment.filePath,
                            onRemove: () => setState(
                              () => _keptExistingAttachments.remove(attachment),
                            ),
                          ),
                        for (final path in _pendingAttachmentPaths)
                          _NoteDraftAttachmentPreview(
                            imagePath: path,
                            onRemove: () => setState(
                                () => _pendingAttachmentPaths.remove(path)),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
          _buildBottomToolbar(context, outerColor),
        ],
      ),
    );

    if (_isFullscreen) {
      return PopScope<void>(
        canPop: _allowRoutePop,
        onPopInvokedWithResult: _handlePopInvoked,
        child: Dialog.fullscreen(
          backgroundColor: backgroundColor,
          child: content,
        ),
      );
    }

    return PopScope<void>(
      canPop: _allowRoutePop,
      onPopInvokedWithResult: _handlePopInvoked,
      child: Material(
        type: MaterialType.transparency,
        child: Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _dismissWithAutoSave,
              ),
            ),
            Center(
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 36, vertical: 54),
                child: Dialog(
                  backgroundColor: outerColor,
                  insetPadding: EdgeInsets.zero,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(32),
                  ),
                  child: ConstrainedBox(
                    constraints:
                        const BoxConstraints(maxWidth: 760, maxHeight: 560),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(32),
                      child: content,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _editorSubtitle() {
    if (widget.note == null) {
      return 'NEW NOTE';
    }
    return 'EDITED ${DateFormat('yyyy-MM-dd').format(widget.note!.updatedAt)}';
  }

  Widget _buildContentField(BuildContext context) {
    final theme = Theme.of(context);
    if (!_isChecklist) {
      return TextField(
        controller: _contentController,
        maxLines: null,
        style: theme.textTheme.bodyLarge?.copyWith(
          color: theme.colorScheme.onSurface,
          height: 1.55,
        ),
        decoration: InputDecoration(
          hintText: 'Type your note...',
          hintStyle: theme.textTheme.bodyLarge?.copyWith(
            color: AppTheme.mutedTextColor(context, opacity: 0.8),
          ),
          border: InputBorder.none,
        ),
      );
    }

    final lines = _contentController.text.isEmpty
        ? <String>['[ ] ']
        : _contentController.text.split('\n');
    return Column(
      children: [
        for (int index = 0; index < lines.length; index++)
          _buildChecklistItem(context, index, lines[index]),
        _buildAddItemButton(context),
      ],
    );
  }

  Widget _buildChecklistItem(BuildContext context, int index, String line) {
    final theme = Theme.of(context);
    final isChecked = line.trim().startsWith('[x] ');
    var text = line;
    if (line.trim().startsWith('[ ] ')) {
      text = line.replaceFirst('[ ] ', '');
    } else if (line.trim().startsWith('[x] ')) {
      text = line.replaceFirst('[x] ', '');
    }

    return Row(
      children: [
        Checkbox(
          value: isChecked,
          activeColor: AppTheme.primary,
          onChanged: (value) {
            final lines = _contentController.text.split('\n');
            lines[index] = value == true ? '[x] $text' : '[ ] $text';
            setState(() {
              _contentController.text = lines.join('\n');
            });
          },
        ),
        Expanded(
          child: TextField(
            controller: TextEditingController(text: text)
              ..selection = TextSelection.fromPosition(
                TextPosition(offset: text.length),
              ),
            onChanged: (value) {
              final lines = _contentController.text.split('\n');
              lines[index] = isChecked ? '[x] $value' : '[ ] $value';
              _contentController.text = lines.join('\n');
            },
            style: theme.textTheme.bodyLarge?.copyWith(
              decoration: isChecked ? TextDecoration.lineThrough : null,
              color: isChecked
                  ? AppTheme.mutedTextColor(context, opacity: 0.84)
                  : theme.colorScheme.onSurface,
            ),
            decoration: const InputDecoration(border: InputBorder.none),
          ),
        ),
        IconButton(
          onPressed: () {
            final lines = _contentController.text.split('\n');
            lines.removeAt(index);
            setState(() {
              _contentController.text = lines.join('\n');
            });
          },
          icon: const Icon(Icons.close_rounded, size: 20),
        ),
      ],
    );
  }

  Widget _buildAddItemButton(BuildContext context) {
    return TextButton.icon(
      onPressed: () {
        final lines = _contentController.text.isEmpty
            ? <String>[]
            : _contentController.text.split('\n');
        lines.add('[ ] ');
        setState(() {
          _contentController.text = lines.join('\n');
        });
      },
      icon: const Icon(Icons.add_rounded),
      label: const Text('Add item'),
      style: TextButton.styleFrom(foregroundColor: AppTheme.primary),
    );
  }

  Widget _buildBottomToolbar(BuildContext context, Color outerColor) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 14),
      decoration: BoxDecoration(
        color: outerColor,
        border: Border(
          top: BorderSide(
            color: AppTheme.borderColorFor(context, opacity: 0.88),
          ),
        ),
      ),
      child: SafeArea(
        top: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final compact = constraints.maxWidth < 420;
            return Row(
              children: [
                Builder(
                  builder: (buttonContext) => _ToolbarAction(
                    icon: Icons.label_outline_rounded,
                    active: _selectedLabels.isNotEmpty,
                    compact: compact,
                    onTap: () => _showQuickLabelMenu(buttonContext),
                  ),
                ),
                Builder(
                  builder: (buttonContext) => _ToolbarAction(
                    icon: Icons.palette_outlined,
                    active:
                        _selectedColorIndex != null && _selectedColorIndex != 0,
                    compact: compact,
                    onTap: () => _showColorPicker(buttonContext),
                  ),
                ),
                Builder(
                  builder: (buttonContext) => _ToolbarAction(
                    icon: Icons.text_fields_rounded,
                    compact: compact,
                    onTap: () => _showTextToolsMenu(buttonContext),
                  ),
                ),
                _ToolbarAction(
                  icon: Icons.image_outlined,
                  compact: compact,
                  onTap: () => _showAttachmentSourceSelector(context),
                ),
                _ToolbarAction(
                  icon: Icons.photo_camera_outlined,
                  compact: compact,
                  onTap: () => _pickImage(ImageSource.camera),
                ),
                _ToolbarAction(
                  icon: _isChecklist
                      ? Icons.check_box_rounded
                      : Icons.check_box_outline_blank_rounded,
                  active: _isChecklist,
                  compact: compact,
                  onTap: () {
                    setState(() {
                      _isChecklist = !_isChecklist;
                      if (_isChecklist) {
                        final text = _contentController.text;
                        if (text.isNotEmpty && !text.startsWith('[')) {
                          _contentController.text = text
                              .split('\n')
                              .map((line) => '[ ] $line')
                              .join('\n');
                        }
                      } else {
                        _contentController.text = _contentController.text
                            .replaceAll('[ ] ', '')
                            .replaceAll('[x] ', '');
                      }
                    });
                  },
                ),
                const Spacer(),
                if (_isSaving)
                  SizedBox(
                    width: compact ? 20 : 22,
                    height: compact ? 20 : 22,
                    child: const CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: AppTheme.primary,
                    ),
                  )
                else if (compact)
                  FilledButton(
                    onPressed: _saveNote,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTheme.primary,
                      foregroundColor: Colors.black,
                      minimumSize: const Size(42, 42),
                      maximumSize: const Size(42, 42),
                      padding: EdgeInsets.zero,
                      shape: const CircleBorder(),
                    ),
                    child: const Icon(Icons.check_rounded, size: 20),
                  )
                else
                  FilledButton(
                    onPressed: _saveNote,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTheme.primary,
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 12,
                      ),
                    ),
                    child: const Text('Save'),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  Future<void> _showQuickLabelMenu(BuildContext anchorContext) async {
    final repo = ref.read(notesRepositoryProvider);
    final labels =
        ref.read(allLabelsProvider).asData?.value ?? await repo.getAllLabels();
    if (!mounted || !anchorContext.mounted) return;

    final anchorBox = anchorContext.findRenderObject() as RenderBox?;
    final overlayBox =
        Overlay.of(context).context.findRenderObject() as RenderBox?;
    if (anchorBox == null || overlayBox == null) {
      final selection = await showDialog<Set<String>>(
        context: context,
        builder: (context) => LabelManagementDialog.pick(
          initialSelection: _selectedLabels,
        ),
      );
      if (selection == null || !mounted) return;
      setState(() {
        _selectedLabels = selection;
      });
      return;
    }

    final buttonOffset = anchorBox.localToGlobal(
      Offset.zero,
      ancestor: overlayBox,
    );
    final buttonRect = buttonOffset & anchorBox.size;
    const menuWidth = 244.0;
    final estimatedRows = labels.isEmpty ? 1 : ((labels.length - 1) ~/ 3) + 1;
    final estimatedHeight =
        (labels.isEmpty ? 102.0 : 82.0 + (estimatedRows * 42.0))
            .clamp(102.0, 220.0)
            .toDouble();
    final maxLeft = overlayBox.size.width - menuWidth - 12;
    final left = (buttonRect.left - 6).clamp(12.0, maxLeft).toDouble();
    final preferredTop = buttonRect.top - estimatedHeight - 10;
    final top = preferredTop >= 12
        ? preferredTop
        : (buttonRect.bottom + 10)
            .clamp(
              12.0,
              overlayBox.size.height - estimatedHeight - 12,
            )
            .toDouble();

    await showGeneralDialog<void>(
      context: context,
      barrierLabel: 'Quick labels',
      barrierDismissible: true,
      barrierColor: Colors.transparent,
      pageBuilder: (dialogContext, _, __) {
        return StatefulBuilder(
          builder: (popupContext, setPopupState) {
            Future<void> openFullLabelManager() async {
              Navigator.of(dialogContext).pop();
              final selection = await showDialog<Set<String>>(
                context: context,
                builder: (context) => LabelManagementDialog.pick(
                  initialSelection: _selectedLabels,
                ),
              );
              if (selection == null) return;
              if (!mounted) return;
              setState(() {
                _selectedLabels = selection;
              });
            }

            void toggleLabel(String label) {
              setPopupState(() {
                final existing = _selectedLabels
                    .where((item) => item.toLowerCase() == label.toLowerCase())
                    .toList(growable: false);
                setState(() {
                  if (existing.isNotEmpty) {
                    _selectedLabels.remove(existing.first);
                  } else {
                    _selectedLabels.add(label);
                  }
                });
              });
            }

            return Material(
              type: MaterialType.transparency,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: GestureDetector(
                      behavior: HitTestBehavior.translucent,
                      onTap: () => Navigator.of(dialogContext).pop(),
                    ),
                  ),
                  Positioned(
                    left: left,
                    top: top,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        maxWidth: menuWidth,
                        maxHeight: 220,
                      ),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: AppTheme.panelSurfaceColor(popupContext),
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(
                            color: AppTheme.borderColorFor(
                              popupContext,
                              opacity: 0.9,
                            ),
                          ),
                          boxShadow: AppTheme.panelShadow(popupContext),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    'Labels',
                                    style: Theme.of(popupContext)
                                        .textTheme
                                        .titleSmall
                                        ?.copyWith(
                                          fontWeight: FontWeight.w700,
                                        ),
                                  ),
                                  const Spacer(),
                                  IconButton(
                                    onPressed: openFullLabelManager,
                                    icon:
                                        const Icon(Icons.add_rounded, size: 18),
                                    tooltip: 'Add or manage labels',
                                    splashRadius: 18,
                                    constraints: const BoxConstraints.tightFor(
                                      width: 28,
                                      height: 28,
                                    ),
                                    padding: EdgeInsets.zero,
                                    visualDensity: VisualDensity.compact,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              if (labels.isEmpty)
                                TextButton.icon(
                                  onPressed: openFullLabelManager,
                                  icon: const Icon(Icons.add_rounded, size: 16),
                                  label: const Text('Create label'),
                                  style: TextButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 8,
                                    ),
                                    visualDensity: VisualDensity.compact,
                                  ),
                                )
                              else
                                ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    maxHeight: 148,
                                  ),
                                  child: SingleChildScrollView(
                                    child: Wrap(
                                      spacing: 8,
                                      runSpacing: 8,
                                      children: [
                                        for (final label in labels)
                                          _QuickLabelChoice(
                                            label: label,
                                            selected: _selectedLabels.any(
                                              (item) =>
                                                  item.toLowerCase() ==
                                                  label.toLowerCase(),
                                            ),
                                            onTap: () => toggleLabel(label),
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _showTextToolsMenu(BuildContext anchorContext) async {
    if (!mounted || !anchorContext.mounted) return;

    final anchorBox = anchorContext.findRenderObject() as RenderBox?;
    final overlayBox =
        Overlay.of(context).context.findRenderObject() as RenderBox?;
    if (anchorBox == null || overlayBox == null) return;

    final buttonOffset = anchorBox.localToGlobal(
      Offset.zero,
      ancestor: overlayBox,
    );
    final buttonRect = buttonOffset & anchorBox.size;
    const menuWidth = 168.0;
    const menuHeight = 116.0;
    final maxLeft = overlayBox.size.width - menuWidth - 12;
    final left = (buttonRect.left - 18).clamp(12.0, maxLeft).toDouble();
    final preferredTop = buttonRect.top - menuHeight - 10;
    final top = preferredTop >= 12
        ? preferredTop
        : (buttonRect.bottom + 10)
            .clamp(
              12.0,
              overlayBox.size.height - menuHeight - 12,
            )
            .toDouble();

    final tool = await showGeneralDialog<_EditorTextTool>(
      context: context,
      barrierLabel: 'Text tools',
      barrierDismissible: true,
      barrierColor: Colors.transparent,
      pageBuilder: (dialogContext, _, __) {
        return Material(
          type: MaterialType.transparency,
          child: Stack(
            children: [
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onTap: () => Navigator.of(dialogContext).pop(),
                ),
              ),
              Positioned(
                left: left,
                top: top,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: AppTheme.panelSurfaceColor(context),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: AppTheme.borderColorFor(context, opacity: 0.9),
                    ),
                    boxShadow: AppTheme.panelShadow(context),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: SizedBox(
                      width: menuWidth - 20,
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _TextToolButton(
                            label: 'S',
                            size: 44,
                            onTap: () => Navigator.pop(
                              dialogContext,
                              _EditorTextTool.small,
                            ),
                          ),
                          _TextToolButton(
                            label: 'N',
                            size: 44,
                            onTap: () => Navigator.pop(
                              dialogContext,
                              _EditorTextTool.normal,
                            ),
                          ),
                          _TextToolButton(
                            label: 'L',
                            size: 44,
                            onTap: () => Navigator.pop(
                              dialogContext,
                              _EditorTextTool.large,
                            ),
                          ),
                          _TextToolButton(
                            label: 'B',
                            size: 44,
                            onTap: () => Navigator.pop(
                              dialogContext,
                              _EditorTextTool.bold,
                            ),
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          _TextToolButton(
                            label: 'I',
                            size: 44,
                            onTap: () => Navigator.pop(
                              dialogContext,
                              _EditorTextTool.italic,
                            ),
                            style: const TextStyle(fontStyle: FontStyle.italic),
                          ),
                          _TextToolButton(
                            label: 'U',
                            size: 44,
                            onTap: () => Navigator.pop(
                              dialogContext,
                              _EditorTextTool.underline,
                            ),
                            style: const TextStyle(
                              decoration: TextDecoration.underline,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );

    if (tool != null) {
      _applyTextTool(tool);
    }
  }

  void _applyTextTool(_EditorTextTool tool) {
    switch (tool) {
      case _EditorTextTool.small:
        _transformSelectedText((text) => text.toLowerCase());
        return;
      case _EditorTextTool.normal:
        _transformSelectedText(_stripFormatting);
        return;
      case _EditorTextTool.large:
        _transformSelectedText((text) => text.toUpperCase());
        return;
      case _EditorTextTool.bold:
        _wrapSelectedText('**', '**');
        return;
      case _EditorTextTool.italic:
        _wrapSelectedText('_', '_');
        return;
      case _EditorTextTool.underline:
        _wrapSelectedText('<u>', '</u>');
        return;
    }
  }

  void _transformSelectedText(String Function(String text) transform) {
    final selection = _resolvedSelection();
    final original = _contentController.text;
    final selectedText = original.substring(selection.start, selection.end);
    final updatedText = original.replaceRange(
      selection.start,
      selection.end,
      transform(selectedText),
    );
    _contentController.value = TextEditingValue(
      text: updatedText,
      selection: TextSelection(
        baseOffset: selection.start,
        extentOffset: selection.start + transform(selectedText).length,
      ),
    );
  }

  void _wrapSelectedText(String prefix, String suffix) {
    final selection = _resolvedSelection();
    final original = _contentController.text;
    final selectedText = original.substring(selection.start, selection.end);
    final replacement = '$prefix$selectedText$suffix';
    final updatedText = original.replaceRange(
      selection.start,
      selection.end,
      replacement,
    );
    _contentController.value = TextEditingValue(
      text: updatedText,
      selection: TextSelection(
        baseOffset: selection.start,
        extentOffset: selection.start + replacement.length,
      ),
    );
  }

  TextSelection _resolvedSelection() {
    final selection = _contentController.selection;
    if (!selection.isValid ||
        selection.start < 0 ||
        selection.end < 0 ||
        selection.isCollapsed) {
      return TextSelection(
        baseOffset: 0,
        extentOffset: _contentController.text.length,
      );
    }
    return selection;
  }

  String _stripFormatting(String text) {
    return text
        .replaceAll('**', '')
        .replaceAll('_', '')
        .replaceAll('<u>', '')
        .replaceAll('</u>', '');
  }

  Future<void> _showColorPicker(BuildContext anchorContext) async {
    if (!mounted || !anchorContext.mounted) return;

    final anchorBox = anchorContext.findRenderObject() as RenderBox?;
    final overlayBox =
        Overlay.of(context).context.findRenderObject() as RenderBox?;
    if (anchorBox == null || overlayBox == null) return;

    final buttonOffset = anchorBox.localToGlobal(
      Offset.zero,
      ancestor: overlayBox,
    );
    final buttonRect = buttonOffset & anchorBox.size;
    const menuWidth = 264.0;
    const menuHeight = 108.0;
    final maxLeft = overlayBox.size.width - menuWidth - 12;
    final left = (buttonRect.left - 36).clamp(12.0, maxLeft).toDouble();
    final preferredTop = buttonRect.top - menuHeight - 10;
    final top = preferredTop >= 12
        ? preferredTop
        : (buttonRect.bottom + 10)
            .clamp(
              12.0,
              overlayBox.size.height - menuHeight - 12,
            )
            .toDouble();

    await showGeneralDialog<void>(
      context: context,
      barrierLabel: 'Note color',
      barrierDismissible: true,
      barrierColor: Colors.transparent,
      pageBuilder: (dialogContext, _, __) {
        return Material(
          type: MaterialType.transparency,
          child: Stack(
            children: [
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onTap: () => Navigator.of(dialogContext).pop(),
                ),
              ),
              Positioned(
                left: left,
                top: top,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: AppTheme.panelSurfaceColor(context),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                      color: AppTheme.borderColorFor(context, opacity: 0.9),
                    ),
                    boxShadow: AppTheme.panelShadow(context),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 12, 12, 14),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Note color',
                          style: Theme.of(context)
                              .textTheme
                              .titleSmall
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: [
                            for (var index = 0;
                                index < AppTheme.noteAccents.length;
                                index++)
                              _ColorSwatchButton(
                                color: index == 0
                                    ? AppTheme.cardSurfaceColor(context)
                                    : AppTheme.noteAccents[index],
                                selected: (_selectedColorIndex ?? 0) == index,
                                outlined: index == 0,
                                onTap: () {
                                  setState(() {
                                    _selectedColorIndex =
                                        index == 0 ? null : index;
                                  });
                                  Navigator.pop(dialogContext);
                                },
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _showAttachmentSourceSelector(BuildContext context) async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: AppTheme.panelSurfaceColor(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: AppTheme.borderColorFor(context, opacity: 0.72),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              const SizedBox(height: 16),
              ListTile(
                leading: const Icon(Icons.photo_library_outlined),
                title: const Text('Choose from gallery'),
                onTap: () => Navigator.pop(context, ImageSource.gallery),
              ),
              ListTile(
                leading: const Icon(Icons.photo_camera_outlined),
                title: const Text('Take photo'),
                onTap: () => Navigator.pop(context, ImageSource.camera),
              ),
            ],
          ),
        ),
      ),
    );

    if (source != null) {
      await _pickImage(source);
    }
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final pickedFile = await _imagePicker.pickImage(
        source: source,
        imageQuality: 88,
      );
      if (pickedFile == null || !mounted) return;
      setState(() {
        _pendingAttachmentPaths.add(pickedFile.path);
      });
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            source == ImageSource.camera
                ? 'Camera capture is unavailable on this device.'
                : 'Photo selection is unavailable on this device.',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _saveNote() async {
    _syncDraftFromController();
    final title = _titleController.text.trim();
    final content = _contentController.text.trim();

    if (!_isEditing &&
        title.isEmpty &&
        content.isEmpty &&
        _selectedLabels.isEmpty &&
        _pendingAttachmentPaths.isEmpty &&
        _keptExistingAttachments.isEmpty) {
      _closeDialog();
      return;
    }

    setState(() => _isSaving = true);

    try {
      final repo = ref.read(notesRepositoryProvider);
      final finalTitle = title.isEmpty ? _defaultNewNoteTitle : title;
      final encodedLabels = encodeStoredLabels(_selectedLabels);
      await repo.ensureLabelsExist(_selectedLabels);

      int noteId;
      var shouldQueueAi = false;

      if (_isEditing) {
        noteId = widget.note!.id;
        if (_hasRefinedText) {
          final originalContent = _originalDraftContent.trim();
          final refinedContent = (_refinedDraftContent ?? '').trim();
          await repo.updateNote(
            widget.note!.copyWith(
              title: finalTitle,
              originalText: originalContent,
              refinedText:
                  Value(refinedContent.isEmpty ? null : refinedContent),
              colorIndex: Value(_selectedColorIndex),
              isChecklist: _isChecklist,
              isPinned: _isPinned,
              isArchived: _isArchived,
              tags: Value(encodedLabels),
            ),
          );
        } else {
          final contentChanged = content != widget.note?.originalText;
          shouldQueueAi = contentChanged && content.isNotEmpty;
          await repo.updateNote(
            widget.note!.copyWith(
              title: finalTitle,
              originalText: content,
              refinedText: contentChanged
                  ? const Value(null)
                  : Value(widget.note!.refinedText),
              aiStatus:
                  contentChanged ? AiNoteStatus.queued : widget.note!.aiStatus,
              aiError: contentChanged
                  ? const Value(null)
                  : Value(widget.note!.aiError),
              colorIndex: Value(_selectedColorIndex),
              isChecklist: _isChecklist,
              isPinned: _isPinned,
              isArchived: _isArchived,
              tags: Value(encodedLabels),
            ),
          );
        }
      } else {
        noteId = await repo.addNote(
          finalTitle,
          content,
          tags: encodedLabels,
          colorIndex: _selectedColorIndex,
          isChecklist: _isChecklist,
          isPinned: _isPinned,
          isArchived: _isArchived,
        );
        shouldQueueAi = content.isNotEmpty;
      }

      await repo.syncAttachments(
        noteId: noteId,
        keptAttachmentIds:
            _keptExistingAttachments.map((attachment) => attachment.id),
        newAttachmentSourcePaths: _pendingAttachmentPaths,
      );

      if (shouldQueueAi) {
        unawaited(ref.read(queueNoteAiProvider)(noteId));
      }

      _closeDialog();
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  void _handlePopInvoked(bool didPop, Object? result) {
    if (didPop) {
      return;
    }
    unawaited(_dismissWithAutoSave());
  }

  Future<void> _dismissWithAutoSave() async {
    if (_isSaving || _isClosing || !mounted) return;

    if (!_hasUnsavedChanges) {
      _closeDialog();
      return;
    }

    _isClosing = true;
    try {
      await _saveNote();
    } finally {
      _isClosing = false;
    }
  }

  void _closeDialog() {
    if (!mounted) return;
    setState(() => _allowRoutePop = true);
    Navigator.of(context).pop();
  }

  bool get _hasUnsavedChanges {
    _syncDraftFromController();
    final title = _titleController.text.trim();
    final content = _contentController.text.trim();

    if (!_isEditing) {
      return title.isNotEmpty ||
          content.isNotEmpty ||
          _selectedLabels.isNotEmpty ||
          _pendingAttachmentPaths.isNotEmpty ||
          _keptExistingAttachments.isNotEmpty ||
          _selectedColorIndex != null ||
          _isChecklist ||
          _isPinned ||
          _isArchived;
    }

    final note = widget.note!;
    final originalChanged =
        _originalDraftContent.trim() != note.originalText.trim();
    final refinedChanged = _hasRefinedText &&
        (_refinedDraftContent ?? '').trim() !=
            (_refinedSourceText ?? '').trim();

    return title != note.title ||
        (_hasRefinedText
            ? (originalChanged || refinedChanged)
            : content != note.originalText.trim()) ||
        !_sameLabels(_selectedLabels, decodeStoredLabels(note.tags).toSet()) ||
        !_sameAttachmentIds(
            _keptExistingAttachments, widget.initialAttachments) ||
        _pendingAttachmentPaths.isNotEmpty ||
        _selectedColorIndex != note.colorIndex ||
        _isChecklist != note.isChecklist ||
        _isPinned != note.isPinned ||
        _isArchived != note.isArchived;
  }

  bool _sameLabels(Set<String> current, Set<String> initial) {
    if (current.length != initial.length) {
      return false;
    }
    for (final label in current) {
      if (!initial.contains(label)) {
        return false;
      }
    }
    return true;
  }

  bool _sameAttachmentIds(
    List<NoteAttachment> current,
    List<NoteAttachment> initial,
  ) {
    if (current.length != initial.length) {
      return false;
    }
    for (var index = 0; index < current.length; index++) {
      if (current[index].id != initial[index].id) {
        return false;
      }
    }
    return true;
  }
}

class _EditorActionButton extends StatelessWidget {
  const _EditorActionButton({
    required this.icon,
    required this.onTap,
    this.active = false,
    this.tooltip,
  });

  final IconData icon;
  final VoidCallback onTap;
  final bool active;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final button = InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        width: 42,
        height: 42,
        margin: const EdgeInsets.only(right: 8),
        decoration: BoxDecoration(
          color: active
              ? AppTheme.primary.withValues(alpha: 0.18)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Icon(
          icon,
          color: active
              ? AppTheme.primary
              : AppTheme.mutedTextColor(context, opacity: 0.92),
        ),
      ),
    );
    if (tooltip == null) {
      return button;
    }
    return Tooltip(message: tooltip!, child: button);
  }
}

class _ToolbarAction extends StatelessWidget {
  const _ToolbarAction({
    required this.icon,
    required this.onTap,
    this.active = false,
    this.compact = false,
  });

  final IconData icon;
  final VoidCallback? onTap;
  final bool active;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: onTap,
      style: IconButton.styleFrom(
        backgroundColor: active
            ? AppTheme.primary.withValues(alpha: 0.16)
            : Colors.transparent,
        foregroundColor: onTap == null
            ? AppTheme.mutedTextColor(context, opacity: 0.42)
            : active
                ? AppTheme.primary
                : AppTheme.mutedTextColor(context, opacity: 0.92),
        minimumSize: Size(compact ? 36 : 40, compact ? 36 : 40),
        maximumSize: Size(compact ? 36 : 40, compact ? 36 : 40),
        padding: EdgeInsets.zero,
        visualDensity: VisualDensity.compact,
      ),
      icon: Icon(icon, size: compact ? 20 : 22),
    );
  }
}

class _QuickLabelChoice extends StatelessWidget {
  const _QuickLabelChoice({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        constraints: const BoxConstraints(minWidth: 44),
        height: 34,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color:
              selected ? AppTheme.primary : AppTheme.softSurfaceColor(context),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected
                ? AppTheme.primary
                : AppTheme.borderColorFor(context, opacity: 0.88),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected
                ? Colors.black
                : Theme.of(context).colorScheme.onSurface,
            fontWeight: FontWeight.w700,
            fontSize: 12.5,
          ),
        ),
      ),
    );
  }
}

class _TextToolButton extends StatelessWidget {
  const _TextToolButton({
    required this.label,
    required this.onTap,
    this.size = 44,
    this.style,
  });

  final String label;
  final VoidCallback onTap;
  final double size;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: AppTheme.cardSurfaceColor(context),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: AppTheme.borderColorFor(context, opacity: 0.88),
          ),
        ),
        child: Text(
          label,
          style: Theme.of(context)
              .textTheme
              .titleMedium
              ?.copyWith(
                color: Theme.of(context).colorScheme.onSurface,
                fontSize: 15,
              )
              .merge(style),
        ),
      ),
    );
  }
}

class _ColorSwatchButton extends StatelessWidget {
  const _ColorSwatchButton({
    required this.color,
    required this.selected,
    required this.onTap,
    this.outlined = false,
  });

  final Color color;
  final bool selected;
  final bool outlined;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: outlined ? Colors.transparent : color,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected
                ? AppTheme.primary
                : (outlined
                    ? AppTheme.borderColorFor(context, opacity: 0.88)
                    : color),
            width: selected ? 2 : 1.2,
          ),
        ),
      ),
    );
  }
}

class _EditorLabelChip extends StatelessWidget {
  const _EditorLabelChip({
    required this.label,
    required this.onRemove,
  });

  final String label;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppTheme.primary.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppTheme.primary.withValues(alpha: 0.2)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: AppTheme.primary,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(width: 8),
          InkWell(
            onTap: onRemove,
            child: const Icon(
              Icons.close_rounded,
              size: 16,
              color: AppTheme.primary,
            ),
          ),
        ],
      ),
    );
  }
}

class _NoteDraftAttachmentPreview extends StatelessWidget {
  const _NoteDraftAttachmentPreview({
    required this.imagePath,
    required this.onRemove,
  });

  final String imagePath;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Image.file(
            File(imagePath),
            width: 110,
            height: 110,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => Container(
              width: 110,
              height: 110,
              color: AppTheme.softSurfaceColor(context),
              alignment: Alignment.center,
              child: const Icon(Icons.broken_image_outlined),
            ),
          ),
        ),
        Positioned(
          top: 6,
          right: 6,
          child: InkWell(
            onTap: onRemove,
            borderRadius: BorderRadius.circular(999),
            child: Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color:
                    Theme.of(context).colorScheme.scrim.withValues(alpha: 0.42),
                borderRadius: BorderRadius.circular(999),
              ),
              child: const Icon(
                Icons.close_rounded,
                size: 18,
                color: Colors.white,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
