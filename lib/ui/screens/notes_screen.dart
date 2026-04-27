import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mind_flow/ai/ai_note_status.dart';
import 'package:mind_flow/ai/application/ai_note_flow_summary.dart';
import 'package:mind_flow/ai/application/ai_note_processor.dart';
import 'package:mind_flow/ai/application/ai_runtime_manager.dart';
import 'package:mind_flow/database/ai_repository.dart';
import 'package:mind_flow/database/ai_runtime_repository.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/label_codec.dart';
import 'package:mind_flow/database/notes_repository.dart';
import 'package:mind_flow/diagnostics/app_diagnostics.dart';
import 'package:mind_flow/platform/calendar_handoff_service.dart';
import 'package:mind_flow/theme/app_theme.dart';
import 'package:mind_flow/ui/components/app_search_bar.dart';
import 'package:mind_flow/ui/widgets/ai_note_review_sheet.dart';
import 'package:mind_flow/ui/widgets/label_management_dialog.dart';
import 'package:mind_flow/ui/widgets/note_card.dart';
import 'package:mind_flow/ui/widgets/note_editor_dialog.dart';
import 'package:mind_flow/ui/widgets/task_editor_dialog.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

const _notesHeaderLogoAsset =
    'assets/logo/mindflow_logo_transparent_square.png';
const _notesGridCardExtent = 244.0;

final activeNotesProvider = StreamProvider.autoDispose<List<Note>>((ref) {
  final selectedLabel = ref.watch(selectedLabelProvider);
  final repo = ref.watch(notesRepositoryProvider);
  if (selectedLabel != null) {
    return repo.watchNotesWithLabel(selectedLabel);
  }
  return repo.watchActiveNotes();
});

final pendingSuggestionCountProvider =
    StreamProvider.autoDispose.family<int, int>((ref, noteId) {
  return ref.watch(aiRepositoryProvider).watchPendingSuggestionCountForNote(
        noteId,
      );
});

final noteBackendLabelProvider = Provider.autoDispose<String?>((ref) {
  final activeModel = ref.watch(aiRuntimeActiveModelProvider).valueOrNull;
  final selection = ref.watch(aiRuntimeSelectionProvider).valueOrNull;
  final noteRoutePolicy = ref.watch(aiNoteRoutePolicyProvider).valueOrNull;
  final nativeRuntimeInfo =
      ref.watch(aiRuntimeManagerProvider).nativeRuntimeInfo();
  return aiNoteBackendLabel(
    activeModelId: activeModel?.modelId,
    selectedBackendValue:
        noteRoutePolicy?.overrideBackend.value ?? selection?.selectedBackend,
    androidVulkanBf16ShadersEnabled:
        nativeAndroidVulkanBf16ShadersEnabled(nativeRuntimeInfo),
  );
});

final noteAiFlowLabelProvider = Provider.autoDispose
    .family<String?, ({int noteId, String aiStatus, String? backendLabel})>(
  (ref, args) {
    return ref.watch(
      aiNoteQueueStatusProvider.select(
        (value) => aiNoteFlowLabel(
          noteId: args.noteId,
          aiStatus: args.aiStatus,
          queueStatus: value.valueOrNull,
          noteBackendLabel: args.backendLabel,
        ),
      ),
    );
  },
);

final noteCardAiIndicatorModeProvider = Provider.autoDispose
    .family<NoteCardAiIndicatorMode, ({int noteId, String aiStatus})>(
  (ref, args) {
    return ref.watch(
      aiNoteQueueStatusProvider.select((value) {
        final status = value.valueOrNull;
        final isActive = status?.activeNoteId == args.noteId;
        final isQueued = status?.queuedNoteIds.contains(args.noteId) ?? false;
        return switch (args.aiStatus) {
          AiNoteStatus.processing => isActive
              ? NoteCardAiIndicatorMode.active
              : NoteCardAiIndicatorMode.queued,
          AiNoteStatus.retrying => isActive
              ? NoteCardAiIndicatorMode.active
              : NoteCardAiIndicatorMode.queued,
          AiNoteStatus.queued => isActive || isQueued
              ? NoteCardAiIndicatorMode.queued
              : NoteCardAiIndicatorMode.idle,
          _ => NoteCardAiIndicatorMode.idle,
        };
      }),
    );
  },
);

typedef NotesScreenBuildObserver = void Function(String target);

final notesScreenBuildObserverProvider =
    Provider<NotesScreenBuildObserver?>((ref) => null);

void _reportNotesScreenBuild(WidgetRef ref, String target) {
  assert(() {
    ref.read(notesScreenBuildObserverProvider)?.call(target);
    return true;
  }());
}

enum _NotesViewMode { grid, list }

enum _NotesSortMode { modified, created, manual }

enum _NotesRenderMode { normal, queueActive, queueHot }

extension _NotesSortModeLabel on _NotesSortMode {
  String get label {
    switch (this) {
      case _NotesSortMode.created:
        return 'Date created';
      case _NotesSortMode.modified:
        return 'Date modified';
      case _NotesSortMode.manual:
        return 'Custom order';
    }
  }
}

class NotesScreen extends ConsumerStatefulWidget {
  const NotesScreen({super.key});

  @override
  ConsumerState<NotesScreen> createState() => _NotesScreenState();
}

class _NotesScreenState extends ConsumerState<NotesScreen> {
  static const Duration _rebuildDiagnosticsWindow = Duration(seconds: 3);
  static const int _hotQueueDepthThreshold = 3;
  static const int _hotActiveElapsedThresholdMs = 12000;
  static const Duration _noteDragHandleDelay = Duration(milliseconds: 220);

  final TextEditingController _searchController = TextEditingController();

  _NotesViewMode _viewMode = _NotesViewMode.grid;
  _NotesSortMode _sortMode = _NotesSortMode.manual;
  int? _draggingNoteId;
  final Map<int, bool> _showOriginalByNoteId = <int, bool>{};
  _NotesRenderMode _renderMode = _NotesRenderMode.normal;
  AiNoteQueueStatus? _lastQueueStatus;
  DateTime? _rebuildWindowStartedAt;
  int _screenBuildCount = 0;
  int _noteCardBuildCount = 0;
  int _maxQueueDepthSeenInWindow = 0;
  int _maxActiveElapsedMsSeen = 0;
  final Set<int> _rebuiltNoteIds = <int>{};
  String? _lastRoutePolicySignature;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  bool _canShowOriginal(Note note) {
    final refined = note.refinedText?.trim() ?? '';
    final original = note.originalText.trim();
    return refined.isNotEmpty && original.isNotEmpty && refined != original;
  }

  bool _isShowingOriginal(Note note) {
    if (!_canShowOriginal(note)) {
      return false;
    }
    return _showOriginalByNoteId[note.id] ?? false;
  }

  void _setShowOriginal(Note note, bool showOriginal) {
    if (!_canShowOriginal(note)) {
      return;
    }
    setState(() {
      _showOriginalByNoteId[note.id] = showOriginal;
    });
  }

  void _handleQueueStatusChanged(AiNoteQueueStatus? status) {
    final wasBusy = _queueIsBusy(_lastQueueStatus);
    final isBusy = _queueIsBusy(status);

    _lastQueueStatus = status;
    if (isBusy) {
      _ensureRebuildWindow(status);
    } else if (wasBusy) {
      _flushRebuildDiagnostics(reason: 'queue_idle', force: true);
    }

    final nextRenderMode = _deriveRenderMode(status);
    if (nextRenderMode != _renderMode && mounted) {
      setState(() {
        _renderMode = nextRenderMode;
      });
    }

    _flushRebuildDiagnostics(reason: 'window_rollover');
  }

  void _handleNoteRoutePolicyChanged(
    AiNoteRoutePolicyRecord? previous,
    AiNoteRoutePolicyRecord? next,
  ) {
    final signature = next == null
        ? 'cleared'
        : [
            next.sourceBackend.value,
            next.overrideBackend.value,
            next.updatedAt.toIso8601String(),
          ].join('|');
    if (signature == _lastRoutePolicySignature) {
      return;
    }
    _lastRoutePolicySignature = signature;

    final status = _lastQueueStatus;
    final queueDepth = _queueDepth(status);
    if (next == null) {
      if (previous == null) {
        return;
      }
      unawaited(
        AppDiagnosticsService.instance.logEvent(
          scope: 'ui.notes',
          event: 'note_route_policy_cleared_visible',
          data: <String, Object?>{
            'viewMode': _viewMode.name,
            'renderMode': _renderMode.name,
            'queueDepth': queueDepth,
            'activeStage': status?.activeStage,
            'activeElapsedMs': status?.activeElapsedMs,
          },
        ),
      );
      return;
    }

    unawaited(
      AppDiagnosticsService.instance.logEvent(
        scope: 'ui.notes',
        event: 'note_route_policy_visible',
        data: <String, Object?>{
          'viewMode': _viewMode.name,
          'renderMode': _renderMode.name,
          'queueDepth': queueDepth,
          'activeStage': status?.activeStage,
          'activeElapsedMs': status?.activeElapsedMs,
          'fromBackend': next.sourceBackend.value,
          'toBackend': next.overrideBackend.value,
          'policyAgeMs':
              DateTime.now().difference(next.updatedAt).inMilliseconds,
          'reason': next.reason,
        },
      ),
    );
  }

  void _recordScreenBuild() {
    if (!_queueIsBusy(_lastQueueStatus)) {
      return;
    }
    _ensureRebuildWindow(_lastQueueStatus);
    _screenBuildCount += 1;
  }

  void _recordNoteCardBuild(int noteId) {
    if (!_queueIsBusy(_lastQueueStatus)) {
      return;
    }
    _ensureRebuildWindow(_lastQueueStatus);
    _noteCardBuildCount += 1;
    _rebuiltNoteIds.add(noteId);
    _flushRebuildDiagnostics(reason: 'build_pressure');
  }

  Future<void> _moveNoteToTrash(Note note) async {
    await ref
        .read(aiNoteProcessorProvider)
        .cancelQueuedNoteIds(<int>{note.id}, reason: 'note_trashed');
    await ref.read(notesRepositoryProvider).moveToTrash(note.id);
  }

  void _ensureRebuildWindow(AiNoteQueueStatus? status) {
    _rebuildWindowStartedAt ??= DateTime.now();
    final queueDepth = _queueDepth(status);
    if (queueDepth > _maxQueueDepthSeenInWindow) {
      _maxQueueDepthSeenInWindow = queueDepth;
    }
    final activeElapsedMs = status?.activeElapsedMs ?? 0;
    if (activeElapsedMs > _maxActiveElapsedMsSeen) {
      _maxActiveElapsedMsSeen = activeElapsedMs;
    }
  }

  void _flushRebuildDiagnostics({
    required String reason,
    bool force = false,
  }) {
    final startedAt = _rebuildWindowStartedAt;
    if (startedAt == null) {
      return;
    }
    final now = DateTime.now();
    final elapsed = now.difference(startedAt);
    if (!force && elapsed < _rebuildDiagnosticsWindow) {
      return;
    }
    if (_noteCardBuildCount == 0 && _screenBuildCount == 0) {
      _rebuildWindowStartedAt = now;
      return;
    }

    final status = _lastQueueStatus;
    unawaited(
      AppDiagnosticsService.instance.logEvent(
        scope: 'ui.notes',
        event: 'rebuild_pressure_window',
        data: <String, Object?>{
          'reason': reason,
          'windowMs': elapsed.inMilliseconds,
          'viewMode': _viewMode.name,
          'renderMode': _renderMode.name,
          'screenBuilds': _screenBuildCount,
          'noteCardBuilds': _noteCardBuildCount,
          'uniqueVisibleNotes': _rebuiltNoteIds.length,
          'activeStage': status?.activeStage,
          'activeElapsedMs': status?.activeElapsedMs,
          'queueDepth': _queueDepth(status),
          'maxQueueDepthSeen': _maxQueueDepthSeenInWindow,
          'maxActiveElapsedMsSeen': _maxActiveElapsedMsSeen,
        },
      ),
    );

    _rebuildWindowStartedAt = now;
    _screenBuildCount = 0;
    _noteCardBuildCount = 0;
    _maxQueueDepthSeenInWindow = _queueDepth(status);
    _maxActiveElapsedMsSeen = status?.activeElapsedMs ?? 0;
    _rebuiltNoteIds.clear();
  }

  bool _queueIsBusy(AiNoteQueueStatus? status) => _queueDepth(status) > 0;

  int _queueDepth(AiNoteQueueStatus? status) =>
      (status?.queuedCount ?? 0) + (status?.activeCount ?? 0);

  _NotesRenderMode _deriveRenderMode(AiNoteQueueStatus? status) {
    final queueDepth = _queueDepth(status);
    if (queueDepth == 0) {
      return _NotesRenderMode.normal;
    }
    if (queueDepth >= _hotQueueDepthThreshold ||
        (status?.activeElapsedMs ?? 0) >= _hotActiveElapsedThresholdMs ||
        (status?.isPaused ?? false)) {
      return _NotesRenderMode.queueHot;
    }
    return _NotesRenderMode.queueActive;
  }

  double _cacheExtentForRenderMode() {
    return switch (_renderMode) {
      _NotesRenderMode.normal => 960,
      _NotesRenderMode.queueActive => 640,
      _NotesRenderMode.queueHot => 360,
    };
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AsyncValue<AiNoteQueueStatus>>(aiNoteQueueStatusProvider, (
      previous,
      next,
    ) {
      _handleQueueStatusChanged(next.valueOrNull);
    });
    ref.listen<AsyncValue<AiNoteRoutePolicyRecord?>>(aiNoteRoutePolicyProvider,
        (
      previous,
      next,
    ) {
      _handleNoteRoutePolicyChanged(
        previous?.valueOrNull,
        next.valueOrNull,
      );
    });
    _recordScreenBuild();
    _reportNotesScreenBuild(ref, 'screen');
    final notesAsync = ref.watch(activeNotesProvider);
    final noteBackendLabel = ref.watch(noteBackendLabelProvider);
    final labelColorDefaults =
        ref.watch(labelColorDefaultsProvider).asData?.value ??
            const <String, int>{};
    final query = ref.watch(searchQueryProvider);
    final renderMode = _renderMode;

    return Material(
      color: AppTheme.pageBackgroundColor(context),
      child: SafeArea(
        child: Stack(
          children: [
            Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 8, 16, 6),
                  child: _buildTopBar(context),
                ),
                _buildPinnedLabelsBar(context),
                Expanded(
                  child: notesAsync.when(
                    data: (notes) {
                      final visibleNotes = _filterNotes(notes, query);
                      final orderedNotes = _sortNotes(visibleNotes);
                      final pinnedNotes = orderedNotes
                          .where((note) => note.isPinned)
                          .toList(growable: false);
                      final regularNotes = orderedNotes
                          .where((note) => !note.isPinned)
                          .toList(growable: false);

                      if (visibleNotes.isEmpty) {
                        return _EmptyNotesState(
                          query: query,
                          onCreate: () => _showAddNoteDialog(context),
                        );
                      }

                      return CustomScrollView(
                        cacheExtent: _cacheExtentForRenderMode(),
                        slivers: [
                          if (pinnedNotes.isNotEmpty)
                            ..._buildNoteSectionSlivers(
                              context: context,
                              allNotes: notes,
                              sectionNotes: pinnedNotes,
                              labelColorDefaults: labelColorDefaults,
                              noteBackendLabel: noteBackendLabel,
                              renderMode: renderMode,
                            ),
                          if (pinnedNotes.isNotEmpty && regularNotes.isNotEmpty)
                            const SliverPadding(
                              padding: EdgeInsets.fromLTRB(16, 20, 16, 20),
                              sliver: SliverToBoxAdapter(
                                child: _PinnedDivider(),
                              ),
                            ),
                          if (regularNotes.isNotEmpty)
                            ..._buildNoteSectionSlivers(
                              context: context,
                              allNotes: notes,
                              sectionNotes: regularNotes,
                              labelColorDefaults: labelColorDefaults,
                              noteBackendLabel: noteBackendLabel,
                              renderMode: renderMode,
                            ),
                          const SliverToBoxAdapter(
                            child: SizedBox(height: 110),
                          ),
                        ],
                      );
                    },
                    loading: () => const Center(
                      child: CircularProgressIndicator(color: AppTheme.primary),
                    ),
                    error: (error, _) =>
                        Center(child: Text('Error loading notes: $error')),
                  ),
                ),
              ],
            ),
            Positioned(
              right: 20,
              bottom: 18,
              child: FloatingActionButton(
                heroTag: 'notes-add-fab',
                onPressed: () => _showAddNoteDialog(context),
                backgroundColor: AppTheme.primary,
                foregroundColor: Colors.black,
                shape: const CircleBorder(),
                child: const Icon(Icons.add_rounded, size: 28),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 86,
          height: 54,
          child: Align(
            alignment: Alignment.centerLeft,
            child: SizedBox(
              width: 77,
              height: 49,
              child: Image.asset(
                _notesHeaderLogoAsset,
                fit: BoxFit.contain,
              ),
            ),
          ),
        ),
        const SizedBox(width: 4),
        Expanded(
          child: AppSearchBar(
            controller: _searchController,
            hintText: 'Search MindFlow',
            onChanged: (value) =>
                ref.read(searchQueryProvider.notifier).state = value,
            trailing: [
              _HeaderActionIcon(
                icon: _viewMode == _NotesViewMode.grid
                    ? Icons.view_agenda_outlined
                    : Icons.grid_view_rounded,
                active: false,
                onTap: () {
                  setState(() {
                    _viewMode = _viewMode == _NotesViewMode.grid
                        ? _NotesViewMode.list
                        : _NotesViewMode.grid;
                  });
                },
              ),
              PopupMenuButton<_NotesSortMode>(
                initialValue: _sortMode,
                tooltip: 'Sort notes',
                onSelected: (mode) => setState(() => _sortMode = mode),
                color: AppTheme.panelSurfaceColor(context),
                offset: const Offset(0, 54),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                  side: BorderSide(
                    color: AppTheme.borderColorFor(context, opacity: 0.92),
                  ),
                ),
                itemBuilder: (context) => [
                  for (final mode in _NotesSortMode.values)
                    PopupMenuItem<_NotesSortMode>(
                      value: mode,
                      child: _SortMenuRow(
                        icon: _sortIcon(mode),
                        label: mode.label,
                        active: mode == _sortMode,
                      ),
                    ),
                ],
                child: const _HeaderActionIcon(
                  icon: Icons.sort_rounded,
                  active: false,
                  onTap: null,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        Builder(
          builder: (context) => IconButton(
            onPressed: () => Scaffold.of(context).openEndDrawer(),
            icon: const Icon(Icons.menu_rounded, size: 30),
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
      ],
    );
  }

  Widget _buildPinnedLabelsBar(BuildContext context) {
    final selected = ref.watch(selectedLabelProvider);
    final pinnedAsync = ref.watch(pinnedLabelsProvider);

    return SizedBox(
      height: 52,
      child: pinnedAsync.when(
        data: (labels) {
          return ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            children: [
              _LabelChip(
                label: 'All',
                selected: selected == null,
                onTap: () =>
                    ref.read(selectedLabelProvider.notifier).state = null,
              ),
              const SizedBox(width: 8),
              for (final label in labels) ...[
                _LabelChip(
                  label: label,
                  selected: selected?.toLowerCase() == label.toLowerCase(),
                  onTap: () =>
                      ref.read(selectedLabelProvider.notifier).state = label,
                ),
                const SizedBox(width: 8),
              ],
              _AddLabelChip(
                onTap: _openLabelsDialog,
              ),
            ],
          );
        },
        loading: () => const SizedBox.shrink(),
        error: (_, __) => const SizedBox.shrink(),
      ),
    );
  }

  List<Widget> _buildNoteSectionSlivers({
    required BuildContext context,
    required List<Note> allNotes,
    required List<Note> sectionNotes,
    required Map<String, int> labelColorDefaults,
    required String? noteBackendLabel,
    required _NotesRenderMode renderMode,
  }) {
    if (sectionNotes.isEmpty) {
      return const <Widget>[];
    }

    if (_viewMode == _NotesViewMode.list) {
      return <Widget>[
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          sliver: SliverList(
            delegate: SliverChildBuilderDelegate(
              (context, index) {
                final note = sectionNotes[index];
                return Padding(
                  padding: EdgeInsets.only(
                    bottom: index == sectionNotes.length - 1 ? 0 : 12,
                  ),
                  child: _buildReorderableCard(
                    context: context,
                    note: note,
                    sectionNotes: sectionNotes,
                    allNotes: allNotes,
                    labelColorDefaults: labelColorDefaults,
                    noteBackendLabel: noteBackendLabel,
                    renderMode: renderMode,
                    width: double.infinity,
                  ),
                );
              },
              childCount: sectionNotes.length,
            ),
          ),
        ),
      ];
    }

    final gridWidth = MediaQuery.sizeOf(context).width - 44;
    final columnCount = gridWidth >= 780 ? 3 : 2;
    final itemWidth = (gridWidth - ((columnCount - 1) * 12)) / columnCount;

    return <Widget>[
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        sliver: SliverGrid(
          delegate: SliverChildBuilderDelegate(
            (context, index) {
              final note = sectionNotes[index];
              return _buildReorderableCard(
                context: context,
                note: note,
                sectionNotes: sectionNotes,
                allNotes: allNotes,
                labelColorDefaults: labelColorDefaults,
                noteBackendLabel: noteBackendLabel,
                renderMode: renderMode,
                width: itemWidth,
              );
            },
            childCount: sectionNotes.length,
          ),
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 240,
            mainAxisExtent: _notesGridCardExtent,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
          ),
        ),
      ),
    ];
  }

  Widget _buildReorderableCard({
    required BuildContext context,
    required Note note,
    required List<Note> sectionNotes,
    required List<Note> allNotes,
    required Map<String, int> labelColorDefaults,
    required String? noteBackendLabel,
    required _NotesRenderMode renderMode,
    required double width,
  }) {
    return DragTarget<int>(
      onWillAcceptWithDetails: (details) => details.data != note.id,
      onAcceptWithDetails: (details) {
        _reorderNotes(
          draggedId: details.data,
          targetId: note.id,
          sectionNotes: sectionNotes,
          allNotes: allNotes,
        );
      },
      builder: (context, candidates, rejected) {
        final isTargeted = candidates.isNotEmpty;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          padding: isTargeted ? const EdgeInsets.all(2) : EdgeInsets.zero,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(28),
            border: isTargeted
                ? Border.all(color: AppTheme.primary.withValues(alpha: 0.82))
                : null,
          ),
          child: _buildNoteCard(
            context: context,
            note: note,
            sectionNotes: sectionNotes,
            allNotes: allNotes,
            labelColorDefaults: labelColorDefaults,
            noteBackendLabel: noteBackendLabel,
            renderMode: renderMode,
            width: width,
            dragging: _draggingNoteId == note.id,
          ),
        );
      },
    );
  }

  Widget _buildNoteCard({
    required BuildContext context,
    required Note note,
    required List<Note> sectionNotes,
    required List<Note> allNotes,
    required Map<String, int> labelColorDefaults,
    required String? noteBackendLabel,
    required _NotesRenderMode renderMode,
    required double width,
    bool dragging = false,
    bool includeDragHandle = true,
  }) {
    return _ScopedNoteCard(
      key: ValueKey(note.id),
      note: note,
      showOriginal: _isShowingOriginal(note),
      onVersionChanged: (showOriginal) => _setShowOriginal(note, showOriginal),
      viewMode: _viewMode == _NotesViewMode.grid
          ? NoteCardViewMode.grid
          : NoteCardViewMode.list,
      colorIndex: _resolvedNoteColorIndex(note, labelColorDefaults),
      noteBackendLabel: noteBackendLabel,
      performanceMode: switch (renderMode) {
        _NotesRenderMode.normal => NoteCardPerformanceMode.normal,
        _NotesRenderMode.queueActive => NoteCardPerformanceMode.queueActive,
        _NotesRenderMode.queueHot => NoteCardPerformanceMode.queueHot,
      },
      dragging: dragging,
      onBuildReported: () => _recordNoteCardBuild(note.id),
      onTap: (attachments) => _showEditNoteDialog(
        context,
        note,
        attachments,
        showOriginal: _isShowingOriginal(note),
      ),
      onLongPressStart: (details, attachments, pendingSuggestionCount) =>
          _showNoteActionsSheet(
        context: context,
        globalPosition: details.globalPosition,
        note: note,
        allNotes: allNotes,
        sectionNotes: sectionNotes,
        attachments: attachments,
        pendingSuggestionCount: pendingSuggestionCount,
      ),
      onPin: () => ref.read(notesRepositoryProvider).togglePin(note.id),
      onCopy: () => _copyNote(note),
      onSend: () => _showExportNoteDialog(note),
      onDelete: () => _moveNoteToTrash(note),
      onReviewAi: () => _showAiReviewSheet(context, note),
      onAiStatusTap: () => _showAiReviewSheet(context, note),
      dragHandle: includeDragHandle
          ? _buildDragHandle(
              context: context,
              note: note,
              sectionNotes: sectionNotes,
              allNotes: allNotes,
              labelColorDefaults: labelColorDefaults,
              noteBackendLabel: noteBackendLabel,
              renderMode: renderMode,
              width: width,
            )
          : null,
    );
  }

  Widget _buildDragHandle({
    required BuildContext context,
    required Note note,
    required List<Note> sectionNotes,
    required List<Note> allNotes,
    required Map<String, int> labelColorDefaults,
    required String? noteBackendLabel,
    required _NotesRenderMode renderMode,
    required double width,
  }) {
    return LongPressDraggable<int>(
      data: note.id,
      delay: _noteDragHandleDelay,
      maxSimultaneousDrags: 1,
      onDragStarted: () => setState(() => _draggingNoteId = note.id),
      onDragCompleted: () => setState(() => _draggingNoteId = null),
      onDraggableCanceled: (_, __) => setState(() => _draggingNoteId = null),
      onDragEnd: (_) => setState(() => _draggingNoteId = null),
      feedback: Material(
        color: Colors.transparent,
        child: SizedBox(
          width: width,
          child: Opacity(
            opacity: 0.96,
            child: _buildNoteCard(
              context: context,
              note: note,
              sectionNotes: sectionNotes,
              allNotes: allNotes,
              labelColorDefaults: labelColorDefaults,
              noteBackendLabel: noteBackendLabel,
              renderMode: renderMode,
              width: width,
              dragging: true,
              includeDragHandle: false,
            ),
          ),
        ),
      ),
      child: Container(
        key: ValueKey('note-drag-handle-${note.id}'),
        width: 46,
        height: 18,
        alignment: Alignment.topCenter,
        color: Colors.transparent,
        child: Container(
          width: 18,
          height: 4,
          decoration: BoxDecoration(
            color: AppTheme.mutedTextColor(context, opacity: 0.42),
            borderRadius: BorderRadius.circular(999),
          ),
        ),
      ),
    );
  }

  IconData _sortIcon(_NotesSortMode mode) {
    switch (mode) {
      case _NotesSortMode.modified:
        return Icons.history_toggle_off_rounded;
      case _NotesSortMode.created:
        return Icons.schedule_rounded;
      case _NotesSortMode.manual:
        return Icons.bar_chart_rounded;
    }
  }

  List<Note> _filterNotes(List<Note> notes, String query) {
    final trimmed = query.trim().toLowerCase();
    if (trimmed.isEmpty) return notes;

    return notes.where((note) {
      return note.title.toLowerCase().contains(trimmed) ||
          note.originalText.toLowerCase().contains(trimmed) ||
          (note.refinedText?.toLowerCase().contains(trimmed) ?? false);
    }).toList(growable: false);
  }

  List<Note> _sortNotes(List<Note> notes) {
    final sorted = List<Note>.from(notes);
    switch (_sortMode) {
      case _NotesSortMode.modified:
        sorted.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
        break;
      case _NotesSortMode.created:
        sorted.sort((a, b) => b.createdAt.compareTo(a.createdAt));
        break;
      case _NotesSortMode.manual:
        sorted.sort((a, b) => a.manualOrder.compareTo(b.manualOrder));
        break;
    }
    return sorted;
  }

  Future<void> _reorderNotes({
    required int draggedId,
    required int targetId,
    required List<Note> sectionNotes,
    required List<Note> allNotes,
  }) async {
    final visibleIds =
        sectionNotes.map((note) => note.id).toList(growable: true);
    final fromIndex = visibleIds.indexOf(draggedId);
    final toIndex = visibleIds.indexOf(targetId);
    if (fromIndex == -1 || toIndex == -1 || fromIndex == toIndex) {
      return;
    }

    final movedId = visibleIds.removeAt(fromIndex);
    visibleIds.insert(toIndex, movedId);

    final reorderedIds = <int>[];
    var visibleIndex = 0;
    for (final note in allNotes) {
      if (sectionNotes.any((item) => item.id == note.id)) {
        reorderedIds.add(visibleIds[visibleIndex]);
        visibleIndex += 1;
      } else {
        reorderedIds.add(note.id);
      }
    }

    await ref.read(notesRepositoryProvider).replaceManualOrder(reorderedIds);
    if (mounted) {
      setState(() {
        _sortMode = _NotesSortMode.manual;
      });
    }
  }

  Future<void> _copyNote(Note note, {String message = 'Note copied.'}) async {
    final text = _noteExportText(note);
    if (text.isEmpty) return;

    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  int? _resolvedNoteColorIndex(Note note, Map<String, int> colorDefaults) {
    if (note.colorIndex != null) {
      return note.colorIndex;
    }
    return ref.read(notesRepositoryProvider).resolveDefaultColorForLabels(
          decodeStoredLabels(note.tags),
          colorDefaults: colorDefaults,
        );
  }

  String _noteExportText(Note note) {
    return (note.refinedText?.trim().isNotEmpty == true
            ? note.refinedText!
            : note.originalText)
        .trim();
  }

  Future<void> _showExportNoteDialog(Note note) async {
    final text = _noteExportText(note);
    if (text.isEmpty) return;

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppTheme.panelSurfaceColor(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  leading: const Icon(Icons.ios_share_rounded),
                  title: const Text('Export as text file'),
                  subtitle:
                      const Text('Save this note into the app export folder.'),
                  onTap: () async {
                    Navigator.of(sheetContext).pop();
                    await _exportNoteAsTextFile(note);
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.copy_outlined),
                  title: const Text('Copy note text'),
                  subtitle: const Text('Keep copy as a separate action.'),
                  onTap: () async {
                    Navigator.of(sheetContext).pop();
                    await _copyNote(note);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _exportNoteAsTextFile(Note note) async {
    final text = _noteExportText(note);
    if (text.isEmpty) return;

    final folder = await getApplicationDocumentsDirectory();
    final exportDir = Directory(p.join(folder.path, 'exports'));
    if (!await exportDir.exists()) {
      await exportDir.create(recursive: true);
    }

    final sanitizedTitle = note.title
        .replaceAll(RegExp(r'[^\w\s-]'), '')
        .trim()
        .replaceAll(RegExp(r'\s+'), '_');
    final fileName =
        '${sanitizedTitle.isEmpty ? 'note' : sanitizedTitle}_${DateTime.now().millisecondsSinceEpoch}.txt';
    final file = File(p.join(exportDir.path, fileName));
    await file.writeAsString(text);

    _showSnack('Note exported to ${file.path}');
  }

  Future<void> _applyLabelsFromNoteSurface(Note note) async {
    final selection = await showDialog<Set<String>>(
      context: context,
      builder: (context) => LabelManagementDialog.pick(
        initialSelection: decodeStoredLabels(note.tags).toSet(),
      ),
    );
    if (selection == null) return;
    await ref.read(notesRepositoryProvider).setLabelsOnNote(note.id, selection);
    _showSnack('Labels updated.');
  }

  Future<void> _convertNoteToTask(Note note) async {
    final preview = _noteExportText(note);
    await showDialog<void>(
      context: context,
      builder: (context) => TaskEditorDialog(
        sourceNoteId: note.id,
        initialTitle: note.title,
        initialDetails: preview == note.title ? null : preview,
      ),
    );
  }

  Future<void> _convertNoteToEvent(Note note) async {
    final handoff =
        await ref.read(calendarHandoffServiceProvider).openCreateEvent(
              title: note.title,
              description: _noteExportText(note),
            );
    if (!mounted) return;
    _showSnack(
      handoff.completed
          ? 'Calendar handoff opened.'
          : 'Calendar handoff did not complete.',
    );
  }

  Future<void> _showNoteActionsSheet({
    required BuildContext context,
    required Offset globalPosition,
    required Note note,
    required List<Note> allNotes,
    required List<Note> sectionNotes,
    required List<NoteAttachment> attachments,
    required int pendingSuggestionCount,
  }) async {
    HapticFeedback.mediumImpact();

    final overlayBox =
        Overlay.of(context).context.findRenderObject() as RenderBox?;
    if (overlayBox == null) return;

    final localPosition = overlayBox.globalToLocal(globalPosition);
    const menuWidth = 304.0;
    final actionCount = 10 + (_sortMode == _NotesSortMode.manual ? 2 : 0);
    final estimatedHeight =
        (92.0 + (actionCount * 52.0)).clamp(220.0, 404.0).toDouble();
    final maxLeft = overlayBox.size.width - menuWidth - 12;
    final left =
        (localPosition.dx - (menuWidth / 2)).clamp(12.0, maxLeft).toDouble();
    final spaceBelow = overlayBox.size.height - localPosition.dy - 12;
    final top = spaceBelow >= estimatedHeight
        ? (localPosition.dy + 12)
        : (localPosition.dy - estimatedHeight - 12)
            .clamp(12.0, overlayBox.size.height - estimatedHeight - 12)
            .toDouble();

    await showGeneralDialog<void>(
      context: context,
      barrierLabel: 'Note actions',
      barrierDismissible: true,
      barrierColor: Colors.transparent,
      pageBuilder: (dialogContext, _, __) {
        Future<void> runAction(Future<void> Function() action) async {
          Navigator.of(dialogContext).pop();
          await action();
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
                  constraints: BoxConstraints(
                    maxWidth: menuWidth,
                    maxHeight: overlayBox.size.height - 24,
                  ),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: AppTheme.panelSurfaceColor(context),
                      borderRadius: BorderRadius.circular(26),
                      border: Border.all(
                        color: AppTheme.borderColorFor(context, opacity: 0.9),
                      ),
                      boxShadow: AppTheme.panelShadow(context),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
                            child: Text(
                              note.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                          ),
                          Divider(
                            height: 1,
                            color: AppTheme.borderColorFor(
                              context,
                              opacity: 0.78,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Flexible(
                            child: SingleChildScrollView(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  _NoteActionTile(
                                    icon: Icons.edit_outlined,
                                    label: 'Open note',
                                    onTap: () {
                                      Navigator.of(dialogContext).pop();
                                      _showEditNoteDialog(
                                        context,
                                        note,
                                        attachments,
                                        showOriginal: _isShowingOriginal(note),
                                      );
                                    },
                                  ),
                                  _NoteActionTile(
                                    icon: note.isPinned
                                        ? Icons.push_pin
                                        : Icons.push_pin_outlined,
                                    label: note.isPinned
                                        ? 'Unpin note'
                                        : 'Pin note',
                                    onTap: () => runAction(() async {
                                      await ref
                                          .read(notesRepositoryProvider)
                                          .togglePin(note.id);
                                    }),
                                  ),
                                  _NoteActionTile(
                                    icon: Icons.copy_outlined,
                                    label: 'Duplicate note',
                                    onTap: () => runAction(() async {
                                      await ref
                                          .read(notesRepositoryProvider)
                                          .duplicateNote(note.id);
                                      _showSnack('Note duplicated.');
                                    }),
                                  ),
                                  _NoteActionTile(
                                    icon: Icons.task_alt_rounded,
                                    label: 'Convert to task',
                                    onTap: () => runAction(
                                      () => _convertNoteToTask(note),
                                    ),
                                  ),
                                  _NoteActionTile(
                                    icon: Icons.event_outlined,
                                    label: 'Convert to calendar event',
                                    onTap: () => runAction(
                                      () => _convertNoteToEvent(note),
                                    ),
                                  ),
                                  _NoteActionTile(
                                    icon: Icons.label_outline_rounded,
                                    label: 'Apply labels',
                                    onTap: () => runAction(
                                      () => _applyLabelsFromNoteSurface(note),
                                    ),
                                  ),
                                  _NoteActionTile(
                                    icon: Icons.auto_awesome_rounded,
                                    label: pendingSuggestionCount > 0
                                        ? 'Review AI suggestions'
                                        : 'Review AI state',
                                    onTap: () {
                                      Navigator.of(dialogContext).pop();
                                      _showAiReviewSheet(context, note);
                                    },
                                  ),
                                  _NoteActionTile(
                                    icon: Icons.ios_share_rounded,
                                    label: 'Export note',
                                    onTap: () => runAction(
                                      () => _showExportNoteDialog(note),
                                    ),
                                  ),
                                  _NoteActionTile(
                                    icon: Icons.archive_outlined,
                                    label: 'Archive note',
                                    onTap: () => runAction(() async {
                                      await ref
                                          .read(notesRepositoryProvider)
                                          .archiveNote(note.id);
                                      _showSnack('Note archived.');
                                    }),
                                  ),
                                  if (_sortMode == _NotesSortMode.manual) ...[
                                    _NoteActionTile(
                                      icon: Icons.vertical_align_top_rounded,
                                      label: 'Move to top',
                                      onTap: () => runAction(() async {
                                        await _moveNoteInManualOrder(
                                          note: note,
                                          allNotes: allNotes,
                                          sectionNotes: sectionNotes,
                                          moveToTop: true,
                                        );
                                      }),
                                    ),
                                    _NoteActionTile(
                                      icon: Icons.vertical_align_bottom_rounded,
                                      label: 'Move to bottom',
                                      onTap: () => runAction(() async {
                                        await _moveNoteInManualOrder(
                                          note: note,
                                          allNotes: allNotes,
                                          sectionNotes: sectionNotes,
                                          moveToTop: false,
                                        );
                                      }),
                                    ),
                                  ],
                                  _NoteActionTile(
                                    icon: Icons.delete_outline_rounded,
                                    label: 'Move to trash',
                                    destructive: true,
                                    onTap: () => runAction(() async {
                                      await _moveNoteToTrash(note);
                                      _showSnack('Note moved to trash.');
                                    }),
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
  }

  Future<void> _moveNoteInManualOrder({
    required Note note,
    required List<Note> allNotes,
    required List<Note> sectionNotes,
    required bool moveToTop,
  }) async {
    final visibleIds = sectionNotes.map((item) => item.id).toSet();
    final updatedSection = sectionNotes.map((item) => item.id).toList();

    updatedSection.remove(note.id);
    if (moveToTop) {
      updatedSection.insert(0, note.id);
    } else {
      updatedSection.add(note.id);
    }

    final currentOrder = allNotes.map((item) => item.id).toList();
    final rebuiltOrder = <int>[];
    var inserted = false;

    for (final id in currentOrder) {
      if (visibleIds.contains(id)) {
        if (!inserted) {
          rebuiltOrder.addAll(updatedSection);
          inserted = true;
        }
      } else {
        rebuiltOrder.add(id);
      }
    }

    if (!inserted) {
      rebuiltOrder.addAll(updatedSection);
    }

    await ref.read(notesRepositoryProvider).replaceManualOrder(rebuiltOrder);
    _showSnack(
      moveToTop ? 'Note moved to the top.' : 'Note moved to the bottom.',
    );
  }

  Future<void> _openLabelsDialog() async {
    await showDialog<void>(
      context: context,
      builder: (context) => const LabelManagementDialog.manage(),
    );
  }

  void _showAiReviewSheet(BuildContext context, Note note) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (context) => FractionallySizedBox(
        heightFactor: 0.92,
        child: AiNoteReviewSheet(note: note),
      ),
    );
  }

  void _showAddNoteDialog(BuildContext context) {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => const NoteEditorDialog(),
    );
  }

  void _showEditNoteDialog(
    BuildContext context,
    Note note,
    List<NoteAttachment> attachments, {
    required bool showOriginal,
  }) {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => NoteEditorDialog(
        note: note,
        initialAttachments: attachments,
        initialContentVersion: showOriginal
            ? NoteEditorContentVersion.original
            : NoteEditorContentVersion.refined,
        onContentVersionChanged: (version) {
          _setShowOriginal(
            note,
            version == NoteEditorContentVersion.original,
          );
        },
      ),
    );
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}

typedef _NoteCardOpenCallback = void Function(List<NoteAttachment> attachments);
typedef _NoteCardLongPressCallback = void Function(
  LongPressStartDetails details,
  List<NoteAttachment> attachments,
  int pendingSuggestionCount,
);

class _ScopedNoteCard extends ConsumerWidget {
  const _ScopedNoteCard({
    super.key,
    required this.note,
    required this.showOriginal,
    required this.onVersionChanged,
    required this.viewMode,
    required this.colorIndex,
    required this.noteBackendLabel,
    required this.performanceMode,
    required this.dragging,
    required this.onBuildReported,
    required this.onTap,
    required this.onLongPressStart,
    required this.onPin,
    required this.onCopy,
    required this.onSend,
    required this.onDelete,
    required this.onReviewAi,
    required this.onAiStatusTap,
    this.dragHandle,
  });

  final Note note;
  final bool showOriginal;
  final ValueChanged<bool> onVersionChanged;
  final NoteCardViewMode viewMode;
  final int? colorIndex;
  final String? noteBackendLabel;
  final NoteCardPerformanceMode performanceMode;
  final bool dragging;
  final VoidCallback onBuildReported;
  final _NoteCardOpenCallback onTap;
  final _NoteCardLongPressCallback onLongPressStart;
  final VoidCallback onPin;
  final VoidCallback onCopy;
  final VoidCallback onSend;
  final VoidCallback onDelete;
  final VoidCallback onReviewAi;
  final VoidCallback onAiStatusTap;
  final Widget? dragHandle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    _reportNotesScreenBuild(ref, 'note:${note.id}');
    onBuildReported();
    final attachments =
        ref.watch(noteAttachmentsProvider(note.id)).valueOrNull ??
            const <NoteAttachment>[];
    final pendingSuggestionCount =
        ref.watch(pendingSuggestionCountProvider(note.id)).valueOrNull ?? 0;
    final aiFlowLabel = ref.watch(
      noteAiFlowLabelProvider(
        (
          noteId: note.id,
          aiStatus: note.aiStatus,
          backendLabel: noteBackendLabel,
        ),
      ),
    );
    final aiIndicatorMode = ref.watch(
      noteCardAiIndicatorModeProvider(
        (
          noteId: note.id,
          aiStatus: note.aiStatus,
        ),
      ),
    );

    return NoteCard(
      title: note.title,
      content: note.refinedText ?? '',
      originalContent: note.originalText,
      showOriginal: showOriginal,
      onVersionChanged: onVersionChanged,
      isPinned: note.isPinned,
      viewMode: viewMode,
      aiStatus: note.aiStatus,
      aiFlowLabel: aiFlowLabel,
      pendingSuggestionCount: pendingSuggestionCount,
      performanceMode: performanceMode,
      aiIndicatorMode: aiIndicatorMode,
      attachmentPaths: attachments
          .map((attachment) => attachment.filePath)
          .toList(growable: false),
      colorIndex: colorIndex,
      isChecklist: note.isChecklist,
      tags: note.tags,
      dragging: dragging,
      onTap: () => onTap(attachments),
      onLongPressStart: (details) => onLongPressStart(
        details,
        attachments,
        pendingSuggestionCount,
      ),
      onPin: onPin,
      onCopy: onCopy,
      onSend: onSend,
      onDelete: onDelete,
      onReviewAi: onReviewAi,
      onAiStatusTap: onAiStatusTap,
      dragHandle: dragHandle,
    );
  }
}

class _HeaderActionIcon extends StatelessWidget {
  const _HeaderActionIcon({
    required this.icon,
    required this.onTap,
    required this.active,
  });

  final IconData icon;
  final VoidCallback? onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: active
              ? AppTheme.primary.withValues(alpha: 0.14)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Icon(
          icon,
          size: 19,
          color: active
              ? AppTheme.primary
              : AppTheme.mutedTextColor(context, opacity: 0.92),
        ),
      ),
    );
  }
}

class _SortMenuRow extends StatelessWidget {
  const _SortMenuRow({
    required this.icon,
    required this.label,
    required this.active,
  });

  final IconData icon;
  final String label;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: active ? AppTheme.primary : Colors.transparent,
        borderRadius: BorderRadius.circular(16),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      child: Row(
        children: [
          Icon(
            icon,
            color: active
                ? Colors.black
                : AppTheme.mutedTextColor(context, opacity: 0.86),
          ),
          const SizedBox(width: 12),
          Text(
            label,
            style: TextStyle(
              color: active
                  ? Colors.black
                  : Theme.of(context).colorScheme.onSurface,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _LabelChip extends StatelessWidget {
  const _LabelChip({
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
      borderRadius: BorderRadius.circular(16),
      child: Container(
        constraints: const BoxConstraints(minWidth: 44),
        height: 38,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color:
              selected ? AppTheme.primary : AppTheme.softSurfaceColor(context),
          borderRadius: BorderRadius.circular(16),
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
          ),
        ),
      ),
    );
  }
}

class _AddLabelChip extends StatelessWidget {
  const _AddLabelChip({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: AppTheme.softSurfaceColor(context),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: AppTheme.borderColorFor(context, opacity: 0.88),
          ),
        ),
        child: const Icon(Icons.add_rounded, size: 20),
      ),
    );
  }
}

class _PinnedDivider extends StatelessWidget {
  const _PinnedDivider();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 20),
      child: Row(
        children: [
          Expanded(
            child: Divider(
              color: AppTheme.borderColorFor(context, opacity: 0.7),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(
              'OTHERS',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppTheme.mutedTextColor(context, opacity: 0.7),
                    fontWeight: FontWeight.w700,
                    letterSpacing: 2,
                  ),
            ),
          ),
          Expanded(
            child: Divider(
              color: AppTheme.borderColorFor(context, opacity: 0.7),
            ),
          ),
        ],
      ),
    );
  }
}

class _NoteActionTile extends StatelessWidget {
  const _NoteActionTile({
    required this.icon,
    required this.label,
    required this.onTap,
    this.destructive = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final color = destructive
        ? Colors.redAccent
        : Theme.of(context).colorScheme.onSurface;

    return ListTile(
      leading: Icon(icon, color: color),
      minLeadingWidth: 24,
      dense: true,
      visualDensity: VisualDensity.compact,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      title: Text(
        label,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w600,
        ),
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      onTap: onTap,
    );
  }
}

class _EmptyNotesState extends StatelessWidget {
  const _EmptyNotesState({
    required this.query,
    required this.onCreate,
  });

  final String query;
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    final hasQuery = query.trim().isNotEmpty;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              hasQuery
                  ? Icons.search_off_rounded
                  : Icons.sticky_note_2_outlined,
              size: 58,
              color: AppTheme.mutedTextColor(context, opacity: 0.64),
            ),
            const SizedBox(height: 14),
            Text(
              hasQuery ? 'No notes match this search' : 'No notes yet',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 8),
            Text(
              hasQuery
                  ? 'Try a different title or keyword.'
                  : 'Tap + to capture your first note.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    color: AppTheme.mutedTextColor(context, opacity: 0.92),
                  ),
            ),
            if (!hasQuery) ...[
              const SizedBox(height: 20),
              FilledButton(
                onPressed: onCreate,
                style: FilledButton.styleFrom(
                  backgroundColor: AppTheme.primary,
                  foregroundColor: Colors.black,
                ),
                child: const Text('Create note'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
