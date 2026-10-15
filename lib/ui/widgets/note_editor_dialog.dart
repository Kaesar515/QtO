import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:mind_flow/ai/ai_note_status.dart';
import 'package:mind_flow/ai/application/ai_note_processor.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/label_codec.dart';
import 'package:mind_flow/database/note_editor_state.dart';
import 'package:mind_flow/database/notes_repository.dart';
import 'package:mind_flow/l10n/app_l10n.dart';
import 'package:mind_flow/platform/note_photo_text_extractor.dart';
import 'package:mind_flow/theme/app_theme.dart';
import 'package:mind_flow/ui/components/app_dialog_shell.dart';
import 'package:mind_flow/ui/state/ai_mode_preferences.dart';
import 'package:mind_flow/ui/components/app_top_notification.dart';
import 'package:mind_flow/ui/widgets/label_management_dialog.dart';
import 'package:mind_flow/ui/widgets/local_image_viewer.dart';

enum _EditorTextTool { small, normal, medium, large, bold, italic, underline }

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
  final _StyledNoteTextController _contentController =
      _StyledNoteTextController();
  final FocusNode _titleFocusNode = FocusNode();
  final FocusNode _contentFocusNode = FocusNode();
  final ImagePicker _imagePicker = ImagePicker();
  final List<TextEditingController> _checklistControllers =
      <TextEditingController>[];
  final List<FocusNode> _checklistFocusNodes = <FocusNode>[];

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
  NoteEditorStateRecord _editorStateRecord = NoteEditorStateRecord.empty;
  NoteEditorStateRecord _initialEditorStateRecord = NoteEditorStateRecord.empty;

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

  NoteEditorTextState _editorTextStateFor(NoteEditorContentVersion version) {
    return version == NoteEditorContentVersion.original
        ? _editorStateRecord.original
        : _editorStateRecord.refined;
  }

  void _captureEditorStateForCurrentVersion() {
    final currentState = _contentController.exportState();
    _editorStateRecord = NoteEditorStateRecord(
      original: _contentVersion == NoteEditorContentVersion.original
          ? currentState
          : _editorStateRecord.original,
      refined: _contentVersion == NoteEditorContentVersion.refined
          ? currentState
          : _editorStateRecord.refined,
    );
  }

  Future<void> _loadEditorState() async {
    if (!_isEditing) {
      _contentController.setTextAndState(
        _draftContentFor(_contentVersion),
        _editorTextStateFor(_contentVersion),
      );
      _initialEditorStateRecord = _editorStateRecord;
      return;
    }
    final state = await ref
        .read(notesRepositoryProvider)
        .loadNoteEditorState(widget.note!.id);
    if (!mounted) {
      return;
    }
    _editorStateRecord = state;
    _initialEditorStateRecord = state;
    _contentController.setTextAndState(
      _draftContentFor(_contentVersion),
      _editorTextStateFor(_contentVersion),
    );
  }

  void _switchContentVersion() {
    if (!_hasRefinedText) {
      return;
    }
    _syncDraftFromController();
    _captureEditorStateForCurrentVersion();
    final nextVersion = _isShowingOriginal
        ? NoteEditorContentVersion.refined
        : NoteEditorContentVersion.original;
    final nextText = _draftContentFor(nextVersion);
    setState(() {
      _contentVersion = nextVersion;
      _contentController.setTextAndState(
        nextText,
        _editorTextStateFor(nextVersion),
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
    _contentController.setTextAndState(
      _draftContentFor(_contentVersion),
      _editorTextStateFor(_contentVersion),
    );
    _contentController.addListener(_syncDraftFromController);
    _keptExistingAttachments =
        List<NoteAttachment>.from(widget.initialAttachments);
    _selectedColorIndex = widget.note?.colorIndex;
    _isChecklist = widget.note?.isChecklist ?? false;
    _isPinned = widget.note?.isPinned ?? false;
    _isArchived = widget.note?.isArchived ?? false;
    _selectedLabels = decodeStoredLabels(widget.note?.tags).toSet();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_isEditing && mounted) {
        _contentFocusNode.requestFocus();
      }
      unawaited(_loadEditorState());
    });
  }

  @override
  void dispose() {
    _contentController.removeListener(_syncDraftFromController);
    _titleFocusNode.dispose();
    _contentFocusNode.dispose();
    _titleController.dispose();
    _contentController.dispose();
    for (final controller in _checklistControllers) {
      controller.dispose();
    }
    for (final focusNode in _checklistFocusNodes) {
      focusNode.dispose();
    }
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

    final editorBody = DecoratedBox(
      decoration: BoxDecoration(color: backgroundColor),
      child: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(26, 22, 26, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: _titleController,
                    focusNode: _titleFocusNode,
                    style: theme.textTheme.displayLarge?.copyWith(
                      fontSize: 24,
                      height: 1.05,
                    ),
                    decoration: InputDecoration(
                      hintText: localizedText(
                        context,
                        en: 'Title',
                        ar: 'العنوان',
                        de: 'Titel',
                        ru: 'Название',
                      ),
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
                            extractOcrText: _extractAttachmentOcrText,
                          ),
                        for (final path in _pendingAttachmentPaths)
                          _NoteDraftAttachmentPreview(
                            imagePath: path,
                            onRemove: () => setState(
                                () => _pendingAttachmentPaths.remove(path)),
                            extractOcrText: _extractAttachmentOcrText,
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
          child: Scaffold(
            backgroundColor: backgroundColor,
            appBar: _buildFullscreenAppBar(backgroundColor),
            body: editorBody,
          ),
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
            AppDialogShell(
              title: _dialogTitle(context),
              showTitle: false,
              icon: Icons.edit_note_rounded,
              maxWidth: 760,
              maxHeight: 560,
              bodyPadding: EdgeInsets.zero,
              actions: _buildNormalDialogActions(),
              child: SizedBox.expand(
                child: ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    bottom: Radius.circular(AppTheme.radiusDialog),
                  ),
                  child: editorBody,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _dialogTitle(BuildContext context) {
    return _isEditing
        ? localizedText(
            context,
            en: 'Edit Note',
            ar: 'تعديل الملاحظة',
            de: 'Notiz bearbeiten',
            ru: 'Изменить заметку',
          )
        : localizedText(
            context,
            en: 'New Note',
            ar: 'ملاحظة جديدة',
            de: 'Neue Notiz',
            ru: 'Новая заметка',
          );
  }

  PreferredSizeWidget _buildFullscreenAppBar(Color backgroundColor) {
    return AppBar(
      backgroundColor: backgroundColor,
      elevation: 0,
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_rounded),
        onPressed: _dismissWithAutoSave,
      ),
      actions: _buildHeaderActions(includeFullscreenToggle: true),
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(1),
        child: Divider(
          height: 1,
          color: AppTheme.borderColorFor(context, opacity: 0.88),
        ),
      ),
    );
  }

  List<Widget> _buildNormalDialogActions() {
    return <Widget>[
      IconButton(
        icon: const Icon(Icons.arrow_back_rounded),
        onPressed: _dismissWithAutoSave,
      ),
      ..._buildHeaderActions(includeFullscreenToggle: true),
    ];
  }

  List<Widget> _buildHeaderActions({required bool includeFullscreenToggle}) {
    return <Widget>[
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
      if (includeFullscreenToggle)
        _EditorActionButton(
          icon: _isFullscreen
              ? Icons.fullscreen_exit_rounded
              : Icons.open_in_full_rounded,
          onTap: () => setState(() => _isFullscreen = !_isFullscreen),
        ),
      const SizedBox(width: 8),
    ];
  }

  String _editorSubtitle() {
    if (widget.note == null) {
      return localizedText(
        context,
        en: 'NEW NOTE',
        ar: 'ملاحظة جديدة',
        de: 'NEUE NOTIZ',
        ru: 'НОВАЯ ЗАМЕТКА',
      );
    }
    return localizedText(
      context,
      en: 'EDITED ${DateFormat('yyyy-MM-dd').format(widget.note!.updatedAt)}',
      ar: 'عُدّلت ${DateFormat('yyyy-MM-dd').format(widget.note!.updatedAt)}',
      de: 'BEARBEITET ${DateFormat('yyyy-MM-dd').format(widget.note!.updatedAt)}',
      ru: 'ИЗМЕНЕНО ${DateFormat('yyyy-MM-dd').format(widget.note!.updatedAt)}',
    );
  }

  Widget _buildContentField(BuildContext context) {
    final theme = Theme.of(context);
    if (!_isChecklist) {
      return TextField(
        controller: _contentController,
        focusNode: _contentFocusNode,
        maxLines: null,
        style: _contentTextStyle(theme),
        decoration: InputDecoration(
          hintText: localizedText(
            context,
            en: 'Type your note...',
            ar: 'اكتب ملاحظتك...',
            de: 'Schreibe deine Notiz...',
            ru: 'Напишите заметку...',
          ),
          hintStyle: theme.textTheme.bodyLarge?.copyWith(
            color: AppTheme.mutedTextColor(context, opacity: 0.8),
          ),
          border: InputBorder.none,
        ),
      );
    }

    final lines = _parseChecklistLines();
    _syncChecklistEditors(lines);
    return Column(
      children: [
        for (int index = 0; index < lines.length; index++)
          _buildChecklistItem(context, index, lines[index]),
        _buildAddItemButton(context),
      ],
    );
  }

  List<_ChecklistLine> _parseChecklistLines() {
    final rawLines = _contentController.text.isEmpty
        ? <String>['[ ] ']
        : _contentController.text.split('\n');
    return rawLines.map(_parseChecklistLine).toList(growable: true);
  }

  _ChecklistLine _parseChecklistLine(String line) {
    if (line.startsWith('[x] ')) {
      return _ChecklistLine(text: line.substring(4), isChecked: true);
    }
    if (line.startsWith('[ ] ')) {
      return _ChecklistLine(text: line.substring(4), isChecked: false);
    }
    return _ChecklistLine(text: line, isChecked: false);
  }

  void _syncChecklistEditors(List<_ChecklistLine> lines) {
    while (_checklistControllers.length < lines.length) {
      _checklistControllers.add(TextEditingController());
      _checklistFocusNodes.add(FocusNode());
    }
    while (_checklistControllers.length > lines.length) {
      _checklistControllers.removeLast().dispose();
      _checklistFocusNodes.removeLast().dispose();
    }
    for (var index = 0; index < lines.length; index++) {
      final controller = _checklistControllers[index];
      final focusNode = _checklistFocusNodes[index];
      final text = lines[index].text;
      if (!focusNode.hasFocus && controller.text != text) {
        controller.value = TextEditingValue(
          text: text,
          selection: TextSelection.collapsed(offset: text.length),
        );
      }
    }
  }

  void _setChecklistLines(
    List<_ChecklistLine> lines, {
    int? focusIndex,
  }) {
    final normalized = lines.isEmpty
        ? <_ChecklistLine>[const _ChecklistLine(text: '', isChecked: false)]
        : lines;
    final nextText = normalized.map((line) => line.rawLine).join('\n');
    setState(() {
      _contentController.setTextAndState(
        nextText,
        _contentController.exportState(),
      );
    });
    if (focusIndex == null) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          focusIndex < 0 ||
          focusIndex >= _checklistFocusNodes.length) {
        return;
      }
      final focusNode = _checklistFocusNodes[focusIndex];
      final controller = _checklistControllers[focusIndex];
      focusNode.requestFocus();
      controller.selection = TextSelection.collapsed(
        offset: controller.text.length,
      );
    });
  }

  void _updateChecklistLineText(int index, String value) {
    final lines = _parseChecklistLines();
    if (index < 0 || index >= lines.length) {
      return;
    }
    final enteredLines = value.split(RegExp(r'\r?\n'));
    if (enteredLines.length > 1) {
      final expanded = lines.toList(growable: true);
      expanded[index] = expanded[index].copyWith(text: enteredLines.first);
      for (var offset = 1; offset < enteredLines.length; offset++) {
        expanded.insert(
          index + offset,
          _ChecklistLine(text: enteredLines[offset], isChecked: false),
        );
      }
      _setChecklistLines(expanded, focusIndex: index + 1);
      return;
    }
    lines[index] = lines[index].copyWith(text: value);
    final nextText = lines.map((line) => line.rawLine).join('\n');
    _contentController.setTextAndState(
      nextText,
      _contentController.exportState(),
    );
  }

  Widget _buildChecklistItem(
    BuildContext context,
    int index,
    _ChecklistLine line,
  ) {
    final theme = Theme.of(context);
    final controller = _checklistControllers[index];
    final focusNode = _checklistFocusNodes[index];
    final isChecked = line.isChecked;

    return Row(
      key: ValueKey<String>('checklist-row-$index'),
      children: [
        Checkbox(
          key: ValueKey<String>('checklist-checkbox-$index'),
          value: isChecked,
          activeColor: AppTheme.primary,
          onChanged: (value) {
            final lines = _parseChecklistLines();
            if (index >= lines.length) {
              return;
            }
            lines[index] = lines[index].copyWith(
              isChecked: value ?? false,
              text: controller.text,
            );
            _setChecklistLines(lines, focusIndex: index);
          },
        ),
        Expanded(
          child: Focus(
            onKeyEvent: (node, event) {
              if (event is! KeyDownEvent ||
                  event.logicalKey != LogicalKeyboardKey.backspace ||
                  controller.text.isNotEmpty) {
                return KeyEventResult.ignored;
              }
              final lines = _parseChecklistLines();
              if (lines.length <= 1 || index >= lines.length) {
                return KeyEventResult.ignored;
              }
              lines.removeAt(index);
              _setChecklistLines(
                lines,
                focusIndex: index > 0 ? index - 1 : 0,
              );
              return KeyEventResult.handled;
            },
            child: TextField(
              key: ValueKey<String>('checklist-field-$index'),
              controller: controller,
              focusNode: focusNode,
              keyboardType: TextInputType.multiline,
              maxLines: null,
              textInputAction: TextInputAction.next,
              onChanged: (value) {
                _updateChecklistLineText(index, value);
              },
              onSubmitted: (_) => _insertChecklistLineAfter(index),
              style: theme.textTheme.bodyLarge?.copyWith(
                decoration: isChecked ? TextDecoration.lineThrough : null,
                color: isChecked
                    ? AppTheme.mutedTextColor(context, opacity: 0.84)
                    : theme.colorScheme.onSurface,
              ),
              decoration: const InputDecoration(border: InputBorder.none),
            ),
          ),
        ),
        IconButton(
          onPressed: () {
            final lines = _parseChecklistLines();
            lines.removeAt(index);
            final nextFocusIndex =
                lines.isEmpty ? 0 : index.clamp(0, lines.length - 1);
            _setChecklistLines(lines, focusIndex: nextFocusIndex);
          },
          icon: const Icon(Icons.close_rounded, size: 20),
        ),
      ],
    );
  }

  Widget _buildAddItemButton(BuildContext context) {
    return TextButton.icon(
      onPressed: () {
        final lines = _parseChecklistLines();
        lines.add(const _ChecklistLine(text: '', isChecked: false));
        _setChecklistLines(lines, focusIndex: lines.length - 1);
      },
      icon: const Icon(Icons.add_rounded),
      label: const Text('Add item'),
      style: TextButton.styleFrom(foregroundColor: AppTheme.primary),
    );
  }

  void _insertChecklistLineAfter(int index) {
    final lines = _parseChecklistLines().toList(growable: true);
    if (index < 0 || index >= lines.length) {
      return;
    }
    final controller = _checklistControllers[index];
    lines[index] = lines[index].copyWith(text: controller.text);
    lines.insert(index + 1, const _ChecklistLine(text: '', isChecked: false));
    _setChecklistLines(lines, focusIndex: index + 1);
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
                    onTap: _isChecklist
                        ? null
                        : () => _showTextToolsMenu(buttonContext),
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
                      final lines = _contentController.text.isEmpty
                          ? <_ChecklistLine>[
                              const _ChecklistLine(text: '', isChecked: false),
                            ]
                          : _contentController.text
                              .split('\n')
                              .map(_parseChecklistLine)
                              .toList(growable: true);
                      final nextText = _isChecklist
                          ? lines.map((line) => line.rawLine).join('\n')
                          : lines.map((line) => line.text).join('\n');
                      _contentController.setTextAndState(
                        nextText,
                        _contentController.exportState(),
                      );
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
      requestFocus: false,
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
    const menuWidth = 220.0;
    const menuHeight = 170.0;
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

    await showGeneralDialog<void>(
      context: context,
      barrierLabel: 'Text tools',
      barrierDismissible: true,
      barrierColor: Colors.transparent,
      requestFocus: false,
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
                  child: StatefulBuilder(
                    builder: (context, setDialogState) {
                      void applyTool(_EditorTextTool tool) {
                        _applyTextTool(tool);
                        setDialogState(() {});
                      }

                      return Padding(
                        padding: const EdgeInsets.all(10),
                        child: SizedBox(
                          width: menuWidth - 20,
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              _TextToolButton(
                                buttonKey:
                                    const ValueKey<String>('text-tool-small'),
                                label: 'S',
                                size: 44,
                                active: _isTextToolActive(
                                  _EditorTextTool.small,
                                ),
                                onTap: () => applyTool(_EditorTextTool.small),
                              ),
                              _TextToolButton(
                                buttonKey:
                                    const ValueKey<String>('text-tool-normal'),
                                label: 'N',
                                size: 44,
                                active: _isTextToolActive(
                                  _EditorTextTool.normal,
                                ),
                                onTap: () => applyTool(_EditorTextTool.normal),
                              ),
                              _TextToolButton(
                                buttonKey:
                                    const ValueKey<String>('text-tool-medium'),
                                label: 'M',
                                size: 44,
                                active: _isTextToolActive(
                                  _EditorTextTool.medium,
                                ),
                                onTap: () => applyTool(_EditorTextTool.medium),
                              ),
                              _TextToolButton(
                                buttonKey:
                                    const ValueKey<String>('text-tool-large'),
                                label: 'L',
                                size: 44,
                                active: _isTextToolActive(
                                  _EditorTextTool.large,
                                ),
                                onTap: () => applyTool(_EditorTextTool.large),
                              ),
                              _TextToolButton(
                                buttonKey:
                                    const ValueKey<String>('text-tool-bold'),
                                label: 'B',
                                size: 44,
                                active: _isTextToolActive(
                                  _EditorTextTool.bold,
                                ),
                                onTap: () => applyTool(_EditorTextTool.bold),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              _TextToolButton(
                                buttonKey:
                                    const ValueKey<String>('text-tool-italic'),
                                label: 'I',
                                size: 44,
                                active: _isTextToolActive(
                                  _EditorTextTool.italic,
                                ),
                                onTap: () => applyTool(_EditorTextTool.italic),
                                style: const TextStyle(
                                  fontStyle: FontStyle.italic,
                                ),
                              ),
                              _TextToolButton(
                                buttonKey: const ValueKey<String>(
                                  'text-tool-underline',
                                ),
                                label: 'U',
                                size: 44,
                                active: _isTextToolActive(
                                  _EditorTextTool.underline,
                                ),
                                onTap: () => applyTool(
                                  _EditorTextTool.underline,
                                ),
                                style: const TextStyle(
                                  decoration: TextDecoration.underline,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _applyTextTool(_EditorTextTool tool) {
    setState(() {
      _contentController.applyTextTool(tool);
    });
  }

  bool _isTextToolActive(_EditorTextTool tool) =>
      _contentController.isTextToolActive(tool);

  TextStyle? _contentTextStyle(ThemeData theme) {
    final baseStyle = theme.textTheme.bodyLarge;
    return _contentController.applyBaseBodySize(baseStyle)?.copyWith(
          color: theme.colorScheme.onSurface,
          height: 1.55,
          fontWeight: FontWeight.w400,
          fontStyle: FontStyle.normal,
          decoration: null,
        );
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
      requestFocus: false,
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
    final source = await showDialog<ImageSource>(
      context: context,
      requestFocus: false,
      builder: (dialogContext) => AppDialogShell(
        title: localizedText(
          context,
          en: 'Add Attachment',
          ar: 'إضافة مرفق',
          de: 'Anhang hinzufügen',
          ru: 'Добавить вложение',
        ),
        icon: Icons.add_photo_alternate_outlined,
        maxWidth: 420,
        maxHeight: 280,
        bodyPadding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: Text(
                localizedText(
                  context,
                  en: 'Choose from gallery',
                  ar: 'اختر من المعرض',
                  de: 'Aus Galerie wählen',
                  ru: 'Выбрать из галереи',
                ),
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
              onTap: () => Navigator.pop(dialogContext, ImageSource.gallery),
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: Text(
                localizedText(
                  context,
                  en: 'Take photo',
                  ar: 'التقاط صورة',
                  de: 'Foto aufnehmen',
                  ru: 'Сделать фото',
                ),
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
              onTap: () => Navigator.pop(dialogContext, ImageSource.camera),
            ),
          ],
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
      AppTopNotification.show(
        context,
        message: source == ImageSource.camera
            ? 'Camera capture is unavailable on this device.'
            : 'Photo selection is unavailable on this device.',
        tone: AppTopNotificationTone.error,
      );
    }
  }

  Future<void> _saveNote() async {
    _syncDraftFromController();
    _captureEditorStateForCurrentVersion();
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
        final aiEnabled = ref.read(aiWorkAllowedProvider);
        final finalTitle = title.isEmpty
            ? localizedText(
                context,
              en: 'New Note',
              ar: 'ملاحظة جديدة',
              de: 'Neue Notiz',
              ru: 'Новая заметка',
            )
          : title;
      final encodedLabels = encodeStoredLabels(_selectedLabels);
      await repo.ensureLabelsExist(_selectedLabels);

      int noteId;
      var shouldQueueAi = false;
      final hasAnyAttachments = _keptExistingAttachments.isNotEmpty ||
          _pendingAttachmentPaths.isNotEmpty;
      final attachmentsChanged = !_sameAttachmentIds(
            _keptExistingAttachments,
            widget.initialAttachments,
          ) ||
          _pendingAttachmentPaths.isNotEmpty;

        if (_isEditing) {
          noteId = widget.note!.id;
          if (_hasRefinedText) {
            final originalContent = _originalDraftContent.trim();
            final refinedContent = (_refinedDraftContent ?? '').trim();
            final originalChanged =
                originalContent != widget.note!.originalText.trim();
            final aiInputChanged = originalChanged || attachmentsChanged;
            await repo.saveEditorChanges(
              baseline: widget.note!,
              aiInputChanged: aiInputChanged,
              resetAiStatus: !aiEnabled || shouldQueueAi,
              edited: widget.note!.copyWith(
                title: finalTitle,
                originalText: originalContent,
                refinedText:
                    Value(refinedContent.isEmpty ? null : refinedContent),
                aiStatus: !aiEnabled && aiInputChanged
                    ? AiNoteStatus.dismissed
                    : widget.note!.aiStatus,
                aiError: !aiEnabled && aiInputChanged
                    ? const Value(null)
                    : Value(widget.note!.aiError),
                colorIndex: Value(_selectedColorIndex),
                isChecklist: _isChecklist,
                isPinned: _isPinned,
              isArchived: _isArchived,
              tags: Value(encodedLabels),
            ),
          );
          } else {
            final contentChanged = content != widget.note?.originalText;
            final aiInputChanged = contentChanged || attachmentsChanged;
            shouldQueueAi =
                aiEnabled &&
                aiInputChanged &&
                (content.isNotEmpty || hasAnyAttachments);
            await repo.saveEditorChanges(
              baseline: widget.note!,
              aiInputChanged: aiInputChanged,
              resetAiStatus: !aiEnabled || shouldQueueAi,
              edited: widget.note!.copyWith(
                title: finalTitle,
                originalText: content,
                refinedText: aiInputChanged && aiEnabled
                    ? const Value(null)
                    : Value(widget.note!.refinedText),
                aiStatus: aiInputChanged
                    ? (aiEnabled
                        ? AiNoteStatus.queued
                        : AiNoteStatus.dismissed)
                    : widget.note!.aiStatus,
                aiError: aiInputChanged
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
            aiStatus: aiEnabled ? AiNoteStatus.queued : AiNoteStatus.dismissed,
          );
          shouldQueueAi =
              aiEnabled && (content.isNotEmpty || hasAnyAttachments);
        }

      await repo.syncAttachments(
        noteId: noteId,
        keptAttachmentIds:
            _keptExistingAttachments.map((attachment) => attachment.id),
        newAttachmentSourcePaths: _pendingAttachmentPaths,
      );
      await repo.saveNoteEditorState(
        noteId: noteId,
        state: _editorStateRecord,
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
    _captureEditorStateForCurrentVersion();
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
          _isArchived ||
          _editorStateRecord != NoteEditorStateRecord.empty;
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
        _isArchived != note.isArchived ||
        _editorStateRecord != _initialEditorStateRecord;
  }

  Future<String?> _extractAttachmentOcrText(String imagePath) async {
    final extracted = await ref
        .read(notePhotoTextExtractorProvider)
        .extractTextFromImages(<String>[imagePath]);
    if (extracted.isEmpty) {
      return null;
    }
    final text = extracted.first.text.trim();
    return text.isEmpty ? null : text;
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

class _ChecklistLine {
  const _ChecklistLine({
    required this.text,
    required this.isChecked,
  });

  final String text;
  final bool isChecked;

  String get rawLine => isChecked ? '[x] $text' : '[ ] $text';

  _ChecklistLine copyWith({
    String? text,
    bool? isChecked,
  }) {
    return _ChecklistLine(
      text: text ?? this.text,
      isChecked: isChecked ?? this.isChecked,
    );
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
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      descendantsAreFocusable: false,
      child: IconButton(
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
      ),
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

class _StyledNoteTextController extends TextEditingController {
  final List<NoteInlineStyleRange> _styleRanges = <NoteInlineStyleRange>[];
  NoteBodySize _bodySize = NoteBodySize.normal;
  NoteInlineStyle _typingStyle = const NoteInlineStyle();

  @override
  set value(TextEditingValue newValue) {
    final oldValue = super.value;
    if (newValue.text != oldValue.text) {
      _applyTextEdit(oldValue, newValue);
    } else if (newValue.selection.isValid && newValue.selection.isCollapsed) {
      _typingStyle = _styleNearOffset(
        newValue.selection.extentOffset,
        textLength: newValue.text.length,
      );
    }
    super.value = newValue;
  }

  void setTextAndState(String nextText, NoteEditorTextState state) {
    _bodySize = state.bodySize;
    _typingStyle = state.typingStyle;
    _styleRanges
      ..clear()
      ..addAll(_sanitizeRanges(state.styleRanges, nextText.length));
    super.value = TextEditingValue(
      text: nextText,
      selection: TextSelection.collapsed(offset: nextText.length),
    );
    notifyListeners();
  }

  NoteEditorTextState exportState() {
    return NoteEditorTextState(
      bodySize: _bodySize,
      styleRanges: List<NoteInlineStyleRange>.unmodifiable(_styleRanges),
      typingStyle: _typingStyle,
    );
  }

  TextStyle? applyBaseBodySize(TextStyle? baseStyle) {
    if (baseStyle == null) {
      return null;
    }
    final size = baseStyle.fontSize;
    if (size == null) {
      return baseStyle;
    }
    return baseStyle.copyWith(fontSize: size * _bodySize.scaleFactor);
  }

  void applyTextTool(_EditorTextTool tool) {
    if (tool == _EditorTextTool.small ||
        tool == _EditorTextTool.normal ||
        tool == _EditorTextTool.medium ||
        tool == _EditorTextTool.large) {
      _bodySize = switch (tool) {
        _EditorTextTool.small => NoteBodySize.small,
        _EditorTextTool.normal => NoteBodySize.normal,
        _EditorTextTool.medium => NoteBodySize.medium,
        _EditorTextTool.large => NoteBodySize.large,
        _ => _bodySize,
      };
      notifyListeners();
      return;
    }
    final range = _selectedRange;
    if (range == null) {
      _typingStyle = _toggleInlineTool(_typingStyle, tool);
      notifyListeners();
      return;
    }
    final current = _styleForSelection(range.$1, range.$2);
    final next = _toggleInlineTool(current, tool);
    _replaceSelectionStyle(range.$1, range.$2, next);
    _typingStyle = next;
    notifyListeners();
  }

  bool isTextToolActive(_EditorTextTool tool) {
    if (tool == _EditorTextTool.small) {
      return _bodySize == NoteBodySize.small;
    }
    if (tool == _EditorTextTool.normal) {
      return _bodySize == NoteBodySize.normal;
    }
    if (tool == _EditorTextTool.large) {
      return _bodySize == NoteBodySize.large;
    }
    if (tool == _EditorTextTool.medium) {
      return _bodySize == NoteBodySize.medium;
    }
    final range = _selectedRange;
    if (range == null) {
      return _inlineToolActive(_typingStyle, tool);
    }
    return _inlineToolActive(_styleForSelection(range.$1, range.$2), tool);
  }

  (int, int)? get _selectedRange {
    final selected = selection;
    if (!selected.isValid || selected.isCollapsed) {
      return null;
    }
    final start = selected.start.clamp(0, text.length).toInt();
    final end = selected.end.clamp(0, text.length).toInt();
    if (start == end) {
      return null;
    }
    return (start, end);
  }

  NoteInlineStyle _styleForSelection(int start, int end) {
    final first = _styleAt(start);
    for (var index = start + 1; index < end; index++) {
      if (_styleAt(index) != first) {
        return const NoteInlineStyle();
      }
    }
    return first;
  }

  NoteInlineStyle _styleAt(int index) {
    for (final range in _styleRanges.reversed) {
      if (index >= range.start && index < range.end) {
        return range.style;
      }
    }
    return const NoteInlineStyle();
  }

  void _replaceSelectionStyle(
    int start,
    int end,
    NoteInlineStyle style,
  ) {
    final nextRanges = <NoteInlineStyleRange>[];
    for (final range in _styleRanges) {
      if (range.end <= start || range.start >= end) {
        nextRanges.add(range);
        continue;
      }
      if (range.start < start) {
        nextRanges.add(
          NoteInlineStyleRange(
              start: range.start, end: start, style: range.style),
        );
      }
      if (range.end > end) {
        nextRanges.add(
          NoteInlineStyleRange(start: end, end: range.end, style: range.style),
        );
      }
    }
    if (style.hasFormatting) {
      nextRanges
          .add(NoteInlineStyleRange(start: start, end: end, style: style));
    }
    nextRanges.sort((a, b) => a.start.compareTo(b.start));
    _styleRanges
      ..clear()
      ..addAll(_mergeAdjacentRanges(nextRanges));
  }

  List<NoteInlineStyleRange> _mergeAdjacentRanges(
    List<NoteInlineStyleRange> ranges,
  ) {
    final merged = <NoteInlineStyleRange>[];
    for (final range in ranges) {
      if (range.start >= range.end) {
        continue;
      }
      if (merged.isNotEmpty &&
          merged.last.end == range.start &&
          merged.last.style == range.style) {
        final previous = merged.removeLast();
        merged.add(
          NoteInlineStyleRange(
            start: previous.start,
            end: range.end,
            style: previous.style,
          ),
        );
        continue;
      }
      merged.add(range);
    }
    return merged;
  }

  List<NoteInlineStyleRange> _sanitizeRanges(
    List<NoteInlineStyleRange> ranges,
    int textLength,
  ) {
    final sanitized = <NoteInlineStyleRange>[];
    for (final range in ranges) {
      final start = range.start.clamp(0, textLength);
      final end = range.end.clamp(0, textLength);
      if (start >= end || !range.style.hasFormatting) {
        continue;
      }
      sanitized.add(
        NoteInlineStyleRange(start: start, end: end, style: range.style),
      );
    }
    sanitized.sort((a, b) => a.start.compareTo(b.start));
    return _mergeAdjacentRanges(sanitized);
  }

  void _applyTextEdit(TextEditingValue oldValue, TextEditingValue newValue) {
    final oldText = oldValue.text;
    final newText = newValue.text;
    final maxPrefix =
        oldText.length < newText.length ? oldText.length : newText.length;
    var prefix = 0;
    while (prefix < maxPrefix &&
        oldText.codeUnitAt(prefix) == newText.codeUnitAt(prefix)) {
      prefix++;
    }

    var oldSuffix = oldText.length;
    var newSuffix = newText.length;
    while (oldSuffix > prefix &&
        newSuffix > prefix &&
        oldText.codeUnitAt(oldSuffix - 1) ==
            newText.codeUnitAt(newSuffix - 1)) {
      oldSuffix--;
      newSuffix--;
    }

    final removedLength = oldSuffix - prefix;
    final insertedLength = newSuffix - prefix;
    final delta = insertedLength - removedLength;
    final updated = <NoteInlineStyleRange>[];
    for (final range in _styleRanges) {
      if (range.end <= prefix) {
        updated.add(range);
        continue;
      }
      if (range.start >= oldSuffix) {
        updated.add(
          NoteInlineStyleRange(
            start: range.start + delta,
            end: range.end + delta,
            style: range.style,
          ),
        );
        continue;
      }
      if (range.start < prefix) {
        updated.add(
          NoteInlineStyleRange(
              start: range.start, end: prefix, style: range.style),
        );
      }
      if (range.end > oldSuffix) {
        updated.add(
          NoteInlineStyleRange(
            start: prefix + insertedLength,
            end: range.end + delta,
            style: range.style,
          ),
        );
      }
    }
    _styleRanges
      ..clear()
      ..addAll(_mergeAdjacentRanges(updated));
    if (insertedLength > 0 && _typingStyle.hasFormatting) {
      _replaceSelectionStyle(prefix, prefix + insertedLength, _typingStyle);
    }
    if (newValue.selection.isValid && newValue.selection.isCollapsed) {
      _typingStyle = _styleNearOffset(
        newValue.selection.extentOffset,
        textLength: newValue.text.length,
      );
    }
  }

  NoteInlineStyle _styleNearOffset(int offset, {required int textLength}) {
    if (textLength <= 0) {
      return _typingStyle;
    }
    final normalized = offset.clamp(0, textLength);
    if (normalized > 0) {
      final previous = _styleAt(normalized - 1);
      if (previous.hasFormatting) {
        return previous;
      }
    }
    if (normalized < textLength) {
      return _styleAt(normalized);
    }
    return const NoteInlineStyle();
  }

  NoteInlineStyle _toggleInlineTool(
      NoteInlineStyle style, _EditorTextTool tool) {
    switch (tool) {
      case _EditorTextTool.bold:
        return style.copyWith(bold: !style.bold);
      case _EditorTextTool.italic:
        return style.copyWith(italic: !style.italic);
      case _EditorTextTool.underline:
        return style.copyWith(underline: !style.underline);
      case _EditorTextTool.small:
      case _EditorTextTool.normal:
      case _EditorTextTool.medium:
      case _EditorTextTool.large:
        return style;
    }
  }

  bool _inlineToolActive(NoteInlineStyle style, _EditorTextTool tool) {
    switch (tool) {
      case _EditorTextTool.bold:
        return style.bold;
      case _EditorTextTool.italic:
        return style.italic;
      case _EditorTextTool.underline:
        return style.underline;
      case _EditorTextTool.small:
      case _EditorTextTool.normal:
      case _EditorTextTool.medium:
      case _EditorTextTool.large:
        return false;
    }
  }

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) {
    final baseStyle =
        applyBaseBodySize(style ?? DefaultTextStyle.of(context).style) ??
            DefaultTextStyle.of(context).style;
    if (_styleRanges.isEmpty || text.isEmpty) {
      return TextSpan(text: text, style: baseStyle);
    }

    final children = <TextSpan>[];
    var offset = 0;
    for (final range in _styleRanges) {
      final start = range.start.clamp(0, text.length).toInt();
      final end = range.end.clamp(0, text.length).toInt();
      if (start >= end) {
        continue;
      }
      if (offset < start) {
        children.add(TextSpan(text: text.substring(offset, start)));
      }
      children.add(
        TextSpan(
          text: text.substring(start, end),
          style: baseStyle.copyWith(
            fontWeight:
                range.style.bold ? FontWeight.w700 : baseStyle.fontWeight,
            fontStyle:
                range.style.italic ? FontStyle.italic : baseStyle.fontStyle,
            decoration: range.style.underline
                ? TextDecoration.underline
                : baseStyle.decoration,
          ),
        ),
      );
      offset = end;
    }
    if (offset < text.length) {
      children.add(TextSpan(text: text.substring(offset)));
    }
    return TextSpan(style: baseStyle, children: children);
  }
}

class _TextToolButton extends StatelessWidget {
  const _TextToolButton({
    required this.buttonKey,
    required this.label,
    required this.onTap,
    this.active = false,
    this.size = 44,
    this.style,
  });

  final Key buttonKey;
  final String label;
  final VoidCallback onTap;
  final bool active;
  final double size;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        key: buttonKey,
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: active
              ? AppTheme.primary.withValues(alpha: 0.18)
              : AppTheme.cardSurfaceColor(context),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: active
                ? AppTheme.primary
                : AppTheme.borderColorFor(context, opacity: 0.88),
            width: active ? 1.6 : 1,
          ),
        ),
        child: Text(
          label,
          style: Theme.of(context)
              .textTheme
              .titleMedium
              ?.copyWith(
                color: active
                    ? AppTheme.primary
                    : Theme.of(context).colorScheme.onSurface,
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

class _NoteDraftAttachmentPreview extends StatefulWidget {
  const _NoteDraftAttachmentPreview({
    required this.imagePath,
    required this.onRemove,
    required this.extractOcrText,
  });

  final String imagePath;
  final VoidCallback onRemove;
  final Future<String?> Function(String imagePath) extractOcrText;

  @override
  State<_NoteDraftAttachmentPreview> createState() =>
      _NoteDraftAttachmentPreviewState();
}

class _NoteDraftAttachmentPreviewState
    extends State<_NoteDraftAttachmentPreview> {
  bool _showOcr = false;
  bool _isLoadingOcr = false;
  String? _ocrText;
  bool _ocrLoaded = false;

  Future<void> _toggleOcr() async {
    if (_showOcr) {
      setState(() {
        _showOcr = false;
      });
      return;
    }
    if (!_ocrLoaded) {
      setState(() {
        _isLoadingOcr = true;
      });
      final text = await widget.extractOcrText(widget.imagePath);
      if (!mounted) {
        return;
      }
      setState(() {
        _ocrText = text;
        _ocrLoaded = true;
        _isLoadingOcr = false;
        _showOcr = true;
      });
      return;
    }
    setState(() {
      _showOcr = true;
    });
  }

  Future<void> _copyOcrText() async {
    final text = _ocrText?.trim();
    if (text == null || text.isEmpty) {
      return;
    }
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) {
      return;
    }
    AppTopNotification.show(
      context,
      message: localizedText(
        context,
        en: 'Extracted text copied.',
        ar: 'تم نسخ النص المستخرج.',
        de: 'Erkannter Text kopiert.',
        ru: 'Распознанный текст скопирован.',
      ),
      tone: AppTopNotificationTone.success,
    );
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 180,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Stack(
            children: [
              InkWell(
                onTap: () =>
                    showLocalImageViewer(context, imagePath: widget.imagePath),
                borderRadius: BorderRadius.circular(16),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Image.file(
                    File(widget.imagePath),
                    width: 180,
                    height: 120,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(
                      width: 180,
                      height: 120,
                      color: AppTheme.softSurfaceColor(context),
                      alignment: Alignment.center,
                      child: const Icon(Icons.broken_image_outlined),
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 6,
                right: 6,
                child: InkWell(
                  onTap: widget.onRemove,
                  borderRadius: BorderRadius.circular(999),
                  child: Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: Theme.of(context)
                          .colorScheme
                          .scrim
                          .withValues(alpha: 0.42),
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
          ),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: _isLoadingOcr ? null : _toggleOcr,
            icon: _isLoadingOcr
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Icon(_showOcr
                    ? Icons.expand_less_rounded
                    : Icons.expand_more_rounded),
            label: Text(
              _showOcr
                  ? localizedText(
                      context,
                      en: 'Hide extracted text',
                      ar: 'إخفاء النص المستخرج',
                      de: 'Erkannten Text ausblenden',
                      ru: 'Скрыть распознанный текст',
                    )
                  : localizedText(
                      context,
                      en: 'Show extracted text',
                      ar: 'إظهار النص المستخرج',
                      de: 'Erkannten Text anzeigen',
                      ru: 'Показать распознанный текст',
                    ),
            ),
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              minimumSize: const Size(0, 32),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
          ),
          if (_showOcr) ...[
            const SizedBox(height: 6),
            DecoratedBox(
              decoration: BoxDecoration(
                color: AppTheme.softSurfaceColor(context),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AppTheme.borderColorFor(context, opacity: 0.82),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_ocrText?.trim().isNotEmpty ?? false)
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          onPressed: _copyOcrText,
                          icon: const Icon(Icons.copy_rounded, size: 16),
                          label: Text(
                            localizedText(
                              context,
                              en: 'Copy',
                              ar: 'نسخ',
                              de: 'Kopieren',
                              ru: 'Копировать',
                            ),
                          ),
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            minimumSize: const Size(0, 28),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                        ),
                      ),
                    SelectableText(
                      (_ocrText?.trim().isNotEmpty ?? false)
                          ? _ocrText!.trim()
                          : localizedText(
                              context,
                              en: 'No text found in this photo.',
                              ar: 'لم يتم العثور على نص في هذه الصورة.',
                              de: 'In diesem Foto wurde kein Text gefunden.',
                              ru: 'В этом фото текст не найден.',
                            ),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
