import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mind_flow/l10n/app_l10n.dart';
import 'package:mind_flow/l10n/app_localizations.dart';
import 'package:mind_flow/ai/ai_note_status.dart';
import 'package:mind_flow/ai/application/ai_cooling_status.dart';
import 'package:mind_flow/ai/application/ai_note_flow_summary.dart';
import 'package:mind_flow/ai/application/ai_note_processor.dart';
import 'package:mind_flow/ai/application/ai_runtime_manager.dart';
import 'package:mind_flow/database/ai_repository.dart';
import 'package:mind_flow/database/ai_runtime_repository.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/label_codec.dart';
import 'package:mind_flow/database/notes_repository.dart';
import 'package:mind_flow/diagnostics/app_diagnostics.dart';
import 'package:mind_flow/diagnostics/ui_performance_diagnostics_flag.dart';
import 'package:mind_flow/platform/calendar_handoff_service.dart';
import 'package:mind_flow/platform/platform_file_picker_service.dart';
import 'package:mind_flow/theme/app_theme.dart';
import 'package:mind_flow/ui/components/app_dialog_shell.dart';
import 'package:mind_flow/ui/components/app_icon_action_button.dart';
import 'package:mind_flow/ui/components/app_menu_option_row.dart';
import 'package:mind_flow/ui/components/app_search_bar.dart';
import 'package:mind_flow/ui/components/app_top_notification.dart';
import 'package:mind_flow/ui/layout/app_breakpoints.dart';
import 'package:mind_flow/ui/state/app_shell_controller.dart';
import 'package:mind_flow/ui/screens/notes_screen_performance_probe.dart';
import 'package:mind_flow/ui/widgets/ai_note_review_sheet.dart';
import 'package:mind_flow/ui/widgets/label_management_dialog.dart';
import 'package:mind_flow/ui/widgets/note_card.dart';
import 'package:mind_flow/ui/widgets/note_editor_dialog.dart';
import 'package:mind_flow/ui/widgets/task_editor_dialog.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

const _notesHeaderLogoAsset = 'assets/logo/qto_logo_icon_square.png';
const _notesGridCardExtent = 250.0;
const _notesListCardHeight = 208.0;
const _notesListGap = 12.0;
const _notesListItemExtent = _notesListCardHeight + _notesListGap;

final activeNotesProvider = StreamProvider.autoDispose<List<Note>>((ref) {
  final selectedLabel = ref.watch(selectedLabelProvider);
  final repo = ref.watch(notesRepositoryProvider);
  if (selectedLabel != null) {
    return repo.watchNotesWithLabel(selectedLabel);
  }
  return repo.watchActiveNotes();
});

final pendingSuggestionCountsByNoteProvider =
    StreamProvider.autoDispose<Map<int, int>>((ref) {
  return ref.watch(aiRepositoryProvider).watchPendingSuggestionCountsByNote();
});

final pendingSuggestionCountForVisibleNoteProvider =
    Provider.autoDispose.family<int, int>((ref, noteId) {
  return ref.watch(
    pendingSuggestionCountsByNoteProvider.select(
      (value) => value.asData?.value[noteId] ?? 0,
    ),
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

final noteQueuePresentationProvider = Provider.autoDispose.family<
    ({bool isActive, bool isQueued, String? activeStage}),
    int>((ref, noteId) {
  return ref.watch(
    aiNoteQueueStatusProvider.select((value) {
      final status = value.valueOrNull;
      final queuedSet = status?.queuedNoteIdSet ?? const <int>{};
      return (
        isActive: status?.activeNoteId == noteId,
        isQueued: queuedSet.contains(noteId),
        activeStage: status?.activeNoteId == noteId ? status?.activeStage : null,
      );
    }),
  );
});

final noteAiFlowLabelProvider = Provider.autoDispose
    .family<String?, ({int noteId, String aiStatus, String? backendLabel})>(
  (ref, args) {
    switch (args.aiStatus) {
      case AiNoteStatus.failed:
        return aiNoteStageLabel(null, fallbackStatus: args.aiStatus);
      case AiNoteStatus.processing:
      case AiNoteStatus.queued:
      case AiNoteStatus.retrying:
        break;
      default:
        return null;
    }
    final coolingStatus = ref.watch(aiCoolingStatusProvider);
    final queueState = ref.watch(noteQueuePresentationProvider(args.noteId));
    return aiNoteFlowLabelForState(
      aiStatus: args.aiStatus,
      isActive: queueState.isActive,
      isQueued: queueState.isQueued,
      activeStage: queueState.activeStage,
      coolingStatus: coolingStatus,
    );
  },
);

final noteCardAiIndicatorModeProvider = Provider.autoDispose
    .family<NoteCardAiIndicatorMode, ({int noteId, String aiStatus})>(
  (ref, args) {
    switch (args.aiStatus) {
      case AiNoteStatus.processing:
      case AiNoteStatus.retrying:
      case AiNoteStatus.queued:
        break;
      default:
        return NoteCardAiIndicatorMode.idle;
    }
    final queueState = ref.watch(noteQueuePresentationProvider(args.noteId));
    return switch (args.aiStatus) {
      AiNoteStatus.processing => queueState.isActive
          ? NoteCardAiIndicatorMode.active
          : NoteCardAiIndicatorMode.queued,
      AiNoteStatus.retrying => queueState.isActive
          ? NoteCardAiIndicatorMode.active
          : NoteCardAiIndicatorMode.queued,
      AiNoteStatus.queued => queueState.isActive || queueState.isQueued
          ? NoteCardAiIndicatorMode.queued
          : NoteCardAiIndicatorMode.idle,
      _ => NoteCardAiIndicatorMode.idle,
    };
  },
);

final noteCardPerformanceModeProvider = Provider.autoDispose
    .family<NoteCardPerformanceMode, ({int noteId, String aiStatus, _NotesRenderMode renderMode})>(
  (ref, args) {
    final hasLiveAiState = switch (args.aiStatus) {
      AiNoteStatus.processing || AiNoteStatus.queued || AiNoteStatus.retrying =>
        true,
      _ => false,
    };
    if (args.renderMode == _NotesRenderMode.normal && !hasLiveAiState) {
      return NoteCardPerformanceMode.normal;
    }
    final indicatorMode = ref.watch(
      noteCardAiIndicatorModeProvider(
        (
          noteId: args.noteId,
          aiStatus: args.aiStatus,
        ),
      ),
    );
    if (indicatorMode == NoteCardAiIndicatorMode.idle) {
      return NoteCardPerformanceMode.normal;
    }
    return args.renderMode == _NotesRenderMode.queueHot
        ? NoteCardPerformanceMode.queueHot
        : NoteCardPerformanceMode.queueActive;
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
  String label(BuildContext context) {
    switch (this) {
      case _NotesSortMode.created:
        return localizedText(
          context,
          en: 'Date created',
          ar: 'تاريخ الإنشاء',
          de: 'Erstellungsdatum',
          ru: 'Дата создания',
        );
      case _NotesSortMode.modified:
        return localizedText(
          context,
          en: 'Date modified',
          ar: 'تاريخ التعديل',
          de: 'Änderungsdatum',
          ru: 'Дата изменения',
        );
      case _NotesSortMode.manual:
        return localizedText(
          context,
          en: 'Custom order',
          ar: 'ترتيب مخصص',
          de: 'Benutzerdefinierte Reihenfolge',
          ru: 'Пользовательский порядок',
        );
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
  static const Duration _noteDragHandleDelay = Duration(milliseconds: 220);

  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  Timer? _searchDebounce;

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
  DateTime? _scrollDiagnosticsStartedAt;
  int _scrollUpdateCount = 0;
  double _scrollDistancePx = 0;
  double _maxScrollDeltaPx = 0;
  String _lastScrollDirection = 'idle';
  bool _isActivelyScrolling = false;
  final _NotesFrameStats _scrollFrameStats = _NotesFrameStats();
  late final NotesFrameSampler _frameSampler;

  @override
  void initState() {
    super.initState();
    _frameSampler = ref.read(notesFrameSamplerProvider);
    _frameSampler.addListener(_handleFrameSamples);
  }

  @override
  void dispose() {
    _frameSampler.removeListener(_handleFrameSamples);
    _searchDebounce?.cancel();
    _searchFocusNode.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _unfocusSearch() {
    if (_searchFocusNode.hasFocus) {
      _searchFocusNode.unfocus();
    }
  }

  void _setSearchQueryDebounced(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 160), () {
      if (!mounted) {
        return;
      }
      ref.read(searchQueryProvider.notifier).state = value;
    });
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
        ref.read(appDiagnosticsServiceProvider).logEvent(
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
      ref.read(appDiagnosticsServiceProvider).logEvent(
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
    if (!_shouldCollectBuildDiagnostics()) {
      return;
    }
    _ensureRebuildWindow(_lastQueueStatus);
    _screenBuildCount += 1;
  }

  void _recordNoteCardBuild(int noteId) {
    if (!_shouldCollectBuildDiagnostics()) {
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

  bool _handleScrollNotification(ScrollNotification notification) {
    if (!ref.read(uiPerformanceDiagnosticsEnabledProvider)) {
      if (notification is ScrollStartNotification ||
          notification is ScrollUpdateNotification) {
        _unfocusSearch();
      }
      return false;
    }
    if (notification.depth != 0) {
      return false;
    }

    if (notification is ScrollStartNotification) {
      _unfocusSearch();
      _setScrollingState(true);
      _scrollDiagnosticsStartedAt ??= DateTime.now();
      _ensureRebuildWindow(_lastQueueStatus);
      _lastScrollDirection = 'start';
      return false;
    }

    if (notification is UserScrollNotification) {
      _lastScrollDirection = notification.direction.name;
      return false;
    }

    if (notification is ScrollUpdateNotification) {
      _unfocusSearch();
      _setScrollingState(true);
      _scrollDiagnosticsStartedAt ??= DateTime.now();
      _ensureRebuildWindow(_lastQueueStatus);
      _scrollUpdateCount += 1;
      final delta = (notification.scrollDelta ?? 0).abs();
      _scrollDistancePx += delta;
      if (delta > _maxScrollDeltaPx) {
        _maxScrollDeltaPx = delta;
      }
      _flushScrollDiagnostics(reason: 'scroll_window_rollover');
      return false;
    }

    if (notification is ScrollEndNotification) {
      _setScrollingState(false);
      _flushScrollDiagnostics(reason: 'scroll_end', force: true);
      return false;
    }

    return false;
  }

  void _handleFrameSamples(List<NotesFrameSample> samples) {
    if (!ref.read(uiPerformanceDiagnosticsEnabledProvider)) {
      return;
    }
    if (_scrollDiagnosticsStartedAt == null || samples.isEmpty) {
      return;
    }
    _scrollFrameStats.addAll(samples);
    _flushScrollDiagnostics(reason: 'frame_window_rollover');
  }

  void _flushScrollDiagnostics({
    required String reason,
    bool force = false,
  }) {
    if (!ref.read(uiPerformanceDiagnosticsEnabledProvider)) {
      return;
    }
    final startedAt = _scrollDiagnosticsStartedAt;
    if (startedAt == null) {
      return;
    }
    final now = DateTime.now();
    final elapsed = now.difference(startedAt);
    if (!force && elapsed < _rebuildDiagnosticsWindow) {
      return;
    }

    final status = _lastQueueStatus;
    final mediaQuery = MediaQuery.maybeOf(context);
    unawaited(
      ref.read(appDiagnosticsServiceProvider).logEvent(
        scope: 'ui.notes',
        event: 'scroll_performance_window',
        data: <String, Object?>{
          'reason': reason,
          'windowMs': elapsed.inMilliseconds,
          'viewMode': _viewMode.name,
          'renderMode': _renderMode.name,
          'scrollUpdateCount': _scrollUpdateCount,
          'scrollDistancePx': _scrollDistancePx.round(),
          'maxScrollDeltaPx': _maxScrollDeltaPx.round(),
          'scrollDirection': _lastScrollDirection,
          'scrollReducedPaint': _isActivelyScrolling,
          'screenBuilds': _screenBuildCount,
          'noteCardBuilds': _noteCardBuildCount,
          'uniqueVisibleNotes': _rebuiltNoteIds.length,
          'queueDepth': _queueDepth(status),
          'activeStage': status?.activeStage,
          'activeElapsedMs': status?.activeElapsedMs,
          'frameSampleCount': _scrollFrameStats.frameCount,
          'framesOver16ms': _scrollFrameStats.framesOver16ms,
          'framesOver33ms': _scrollFrameStats.framesOver33ms,
          'avgBuildMs': _scrollFrameStats.averageBuildMs,
          'maxBuildMs': _scrollFrameStats.maxBuildMs,
          'avgRasterMs': _scrollFrameStats.averageRasterMs,
          'maxRasterMs': _scrollFrameStats.maxRasterMs,
          'avgFrameMs': _scrollFrameStats.averageFrameMs,
          'maxFrameMs': _scrollFrameStats.maxFrameMs,
          if (mediaQuery != null) 'viewportWidth': mediaQuery.size.width.round(),
          if (mediaQuery != null)
            'viewportHeight': mediaQuery.size.height.round(),
          if (mediaQuery != null)
            'widthClass': appLayoutSizeForWidth(mediaQuery.size.width).name,
        },
      ),
    );

    _scrollDiagnosticsStartedAt = null;
    _scrollUpdateCount = 0;
    _scrollDistancePx = 0;
    _maxScrollDeltaPx = 0;
    _lastScrollDirection = 'idle';
    _scrollFrameStats.reset();
  }

  void _setScrollingState(bool value) {
    _isActivelyScrolling = value;
  }

  void _flushRebuildDiagnostics({
    required String reason,
    bool force = false,
  }) {
    if (!ref.read(uiPerformanceDiagnosticsEnabledProvider)) {
      return;
    }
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
      ref.read(appDiagnosticsServiceProvider).logEvent(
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

  bool _shouldCollectBuildDiagnostics() {
    if (!ref.read(uiPerformanceDiagnosticsEnabledProvider)) {
      return false;
    }
    return _queueIsBusy(_lastQueueStatus) || _scrollDiagnosticsStartedAt != null;
  }

  int _queueDepth(AiNoteQueueStatus? status) =>
      (status?.queuedCount ?? 0) + (status?.activeCount ?? 0);

  _NotesRenderMode _deriveRenderMode(AiNoteQueueStatus? status) {
    final queueDepth = _queueDepth(status);
    if (queueDepth == 0) {
      return _NotesRenderMode.normal;
    }
    if (queueDepth <= 1) {
      return _NotesRenderMode.normal;
    }
    final runtimePressureLevel = status?.runtimePressureLevel ?? 0;
    final activeElapsedMs = status?.activeElapsedMs ?? 0;
    if (status?.isPaused ?? false) {
      return _NotesRenderMode.queueActive;
    }
    if (queueDepth >= _hotQueueDepthThreshold ||
        (runtimePressureLevel > 1 && queueDepth > 1) ||
        (activeElapsedMs > 25000 && queueDepth > 1)) {
      return _NotesRenderMode.queueHot;
    }
    return _NotesRenderMode.queueActive;
  }

  double _cacheExtentForRenderMode() {
    if (_viewMode == _NotesViewMode.list) {
      return switch (_renderMode) {
        _NotesRenderMode.normal => _notesListItemExtent * 7,
        _NotesRenderMode.queueActive => _notesListItemExtent * 6,
        _NotesRenderMode.queueHot => _notesListItemExtent * 6,
      };
    }
    return switch (_renderMode) {
      _NotesRenderMode.normal => 1100,
      _NotesRenderMode.queueActive => 900,
      _NotesRenderMode.queueHot => 900,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = appL10n(context);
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
    final width = MediaQuery.sizeOf(context).width;
    final screenPadding = responsiveScreenPadding(width);

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: _unfocusSearch,
      child: Material(
        color: AppTheme.pageBackgroundColor(context),
        child: SafeArea(
          child: Stack(
          children: [
            Column(
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    screenPadding.left,
                    8,
                    screenPadding.right,
                    6,
                  ),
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
                          l10n: l10n,
                          onCreate: () => _showAddNoteDialog(context),
                        );
                      }

                      return NotificationListener<ScrollNotification>(
                        onNotification: _handleScrollNotification,
                        child: CustomScrollView(
                          cacheExtent: _cacheExtentForRenderMode(),
                          slivers: [
                            if (pinnedNotes.isNotEmpty)
                              ..._buildNoteSectionSlivers(
                                context: context,
                                screenPadding: screenPadding,
                                allNotes: notes,
                                sectionNotes: pinnedNotes,
                                labelColorDefaults: labelColorDefaults,
                                noteBackendLabel: noteBackendLabel,
                                renderMode: renderMode,
                              ),
                            if (pinnedNotes.isNotEmpty &&
                                regularNotes.isNotEmpty)
                              SliverPadding(
                                padding: EdgeInsets.fromLTRB(
                                  screenPadding.left,
                                  20,
                                  screenPadding.right,
                                  20,
                                ),
                                sliver: const SliverToBoxAdapter(
                                  child: _PinnedDivider(),
                                ),
                              ),
                            if (regularNotes.isNotEmpty)
                              ..._buildNoteSectionSlivers(
                                context: context,
                                screenPadding: screenPadding,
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
                        ),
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
      ),
    );
  }

  Widget _buildTopBar(BuildContext context) {
    final l10n = appL10n(context);
    return Row(
      children: [
        SizedBox(
          width: 72,
          height: 54,
          child: Center(
            child: SizedBox(
              width: 52,
              height: 52,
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
              hintText: l10n.notesSearchHint,
              onChanged: _setSearchQueryDebounced,
              focusNode: _searchFocusNode,
              onTapOutside: (_) => _unfocusSearch(),
              textInputAction: TextInputAction.search,
              trailing: [
              AppIconActionButton(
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
                surface: false,
                size: 36,
                iconSize: 19,
                borderRadius: 14,
              ),
              PopupMenuButton<_NotesSortMode>(
                tooltip: localizedText(
                  context,
                  en: 'Sort notes',
                  ar: 'فرز الملاحظات',
                  de: 'Notizen sortieren',
                  ru: 'Сортировать заметки',
                ),
                onSelected: (mode) => setState(() => _sortMode = mode),
                color: AppTheme.menuSurfaceColor(context),
                offset: const Offset(0, 54),
                shape: AppTheme.popupMenuShape(context),
                itemBuilder: (context) => [
                  for (final mode in _NotesSortMode.values)
                    PopupMenuItem<_NotesSortMode>(
                      value: mode,
                      padding: EdgeInsets.zero,
                      child: AppMenuOptionRow(
                        icon: _sortIcon(mode),
                        label: mode.label(context),
                        active: mode == _sortMode,
                      ),
                    ),
                ],
                child: const AppIconActionButton(
                  icon: Icons.sort_rounded,
                  active: false,
                  onTap: null,
                  surface: false,
                  size: 36,
                  iconSize: 19,
                  borderRadius: 14,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        const AppIconActionButton(
          icon: Icons.menu_rounded,
          onTap: openAppShellSettingsPanel,
          surface: false,
          size: 36,
          iconSize: 30,
          borderRadius: 14,
        ),
      ],
    );
  }

  Widget _buildPinnedLabelsBar(BuildContext context) {
    final selected = ref.watch(selectedLabelProvider);
    final pinnedAsync = ref.watch(pinnedLabelsProvider);
    final screenPadding = responsiveScreenPadding(MediaQuery.sizeOf(context).width);

    return SizedBox(
      height: 52,
      child: pinnedAsync.when(
        data: (labels) {
          return ListView(
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.fromLTRB(
              screenPadding.left,
              6,
              screenPadding.right,
              6,
            ),
            children: [
              _LabelChip(
                label: localizedText(
                  context,
                  en: 'All',
                  ar: 'الكل',
                  de: 'Alle',
                  ru: 'Все',
                ),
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
    required EdgeInsets screenPadding,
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
      final listItemWidth =
          MediaQuery.sizeOf(context).width - screenPadding.horizontal;
      return <Widget>[
        SliverPadding(
          padding: EdgeInsets.fromLTRB(
            screenPadding.left,
            8,
            screenPadding.right,
            0,
          ),
          sliver: SliverFixedExtentList(
            itemExtent: _notesListItemExtent,
            delegate: SliverChildBuilderDelegate(
              (context, index) {
                final note = sectionNotes[index];
                return Align(
                  alignment: Alignment.topCenter,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: _notesListGap),
                    child: SizedBox(
                      height: _notesListCardHeight,
                      child: _buildReorderableCard(
                        context: context,
                        note: note,
                        sectionNotes: sectionNotes,
                        allNotes: allNotes,
                        labelColorDefaults: labelColorDefaults,
                        noteBackendLabel: noteBackendLabel,
                        renderMode: renderMode,
                        width: listItemWidth,
                      ),
                    ),
                  ),
                );
              },
              childCount: sectionNotes.length,
            ),
          ),
        ),
      ];
    }

    final viewportWidth = MediaQuery.sizeOf(context).width;
    final gridWidth = viewportWidth - screenPadding.horizontal;
    final maxCrossAxisExtent = isCompactLayout(viewportWidth) ? 220.0 : 240.0;
    final estimatedColumnCount =
        ((gridWidth + 12) / (maxCrossAxisExtent + 12)).ceil();
    final columnCount = estimatedColumnCount < 1 ? 1 : estimatedColumnCount;
    final itemWidth = (gridWidth - ((columnCount - 1) * 12)) / columnCount;
    final mainAxisExtent =
        columnCount == 1 ? 310.0 : _notesGridCardExtent;

    return <Widget>[
      SliverPadding(
        padding: EdgeInsets.fromLTRB(
          screenPadding.left,
          8,
          screenPadding.right,
          0,
        ),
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
          gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: maxCrossAxisExtent,
            mainAxisExtent: mainAxisExtent,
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
    if (_draggingNoteId == null) {
      return _buildNoteCard(
        context: context,
        note: note,
        sectionNotes: sectionNotes,
        allNotes: allNotes,
        labelColorDefaults: labelColorDefaults,
        noteBackendLabel: noteBackendLabel,
        renderMode: renderMode,
        width: width,
        dragging: false,
      );
    }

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
        return Padding(
          padding: isTargeted ? const EdgeInsets.all(2) : EdgeInsets.zero,
          child: DecoratedBox(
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
    return RepaintBoundary(
      child: _ScopedNoteCard(
        key: ValueKey(note.id),
        note: note,
        showOriginal: _isShowingOriginal(note),
        onVersionChanged: (showOriginal) => _setShowOriginal(note, showOriginal),
        viewMode: _viewMode == _NotesViewMode.grid
            ? NoteCardViewMode.grid
            : NoteCardViewMode.list,
        colorIndex: _resolvedNoteColorIndex(note, labelColorDefaults),
        noteBackendLabel: noteBackendLabel,
        renderMode: renderMode,
        dragging: dragging,
        onBuildReported: () => _recordNoteCardBuild(note.id),
        onTap: (attachments) {
          _unfocusSearch();
          _showEditNoteDialog(
            context,
            note,
            attachments,
            showOriginal: _isShowingOriginal(note),
          );
        },
        onLongPressStart: (details, attachments, pendingSuggestionCount) =>
            _showNoteActionsSheet(
          context: context,
          globalPosition: details.globalPosition,
          note: note,
          attachments: attachments,
          pendingSuggestionCount: pendingSuggestionCount,
        ),
        onPin: () => ref.read(notesRepositoryProvider).togglePin(note.id),
        onCopy: () => _copyNote(note),
        onSend: () => _showExportNoteDialog(note),
        onDelete: () => _moveNoteToTrash(note),
        onReviewAi: () {
          _unfocusSearch();
          _showAiReviewSheet(context, note);
        },
        onAiStatusTap: () {
          _unfocusSearch();
          _showAiReviewSheet(context, note);
        },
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
      ),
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
      dragAnchorStrategy: (_, __, ___) => Offset(width / 2, 12),
      onDragStarted: () => setState(() => _draggingNoteId = note.id),
      onDragCompleted: () => setState(() => _draggingNoteId = null),
      onDraggableCanceled: (_, __) => setState(() => _draggingNoteId = null),
      onDragEnd: (_) => setState(() => _draggingNoteId = null),
      feedback: Material(
        color: Colors.transparent,
        child: SizedBox(
          width: width,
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

  Future<void> _copyNote(Note note, {String? message}) async {
    final text = _noteExportText(note);
    if (text.isEmpty) return;

    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    AppTopNotification.show(
      context,
      message: message ??
          localizedText(
            context,
            en: 'Note copied.',
            ar: 'تم نسخ الملاحظة.',
            de: 'Notiz kopiert.',
            ru: 'Заметка скопирована.',
          ),
      tone: AppTopNotificationTone.success,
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

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AppDialogShell(
          title: localizedText(
            context,
            en: 'Export Note',
            ar: 'تصدير الملاحظة',
            de: 'Notiz exportieren',
            ru: 'Экспорт заметки',
          ),
          icon: Icons.ios_share_rounded,
          maxWidth: 420,
          maxHeight: 280,
          bodyPadding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _NoteActionTile(
                icon: Icons.download_rounded,
                label: localizedText(
                  context,
                  en: 'Save text file',
                  ar: 'حفظ ملف نصي',
                  de: 'Textdatei speichern',
                  ru: 'Сохранить текстовый файл',
                ),
                onTap: () async {
                  Navigator.of(dialogContext).pop();
                  await _exportNoteAsTextFile(note);
                },
              ),
              _NoteActionTile(
                icon: Icons.copy_outlined,
                label: localizedText(
                  context,
                  en: 'Copy note text',
                  ar: 'نسخ نص الملاحظة',
                  de: 'Notiztext kopieren',
                  ru: 'Копировать текст заметки',
                ),
                onTap: () async {
                  Navigator.of(dialogContext).pop();
                  await _copyNote(note);
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _exportNoteAsTextFile(Note note) async {
    final text = _noteExportText(note);
    if (text.isEmpty) return;

    final fileName = _buildNoteExportFileName(note);
    final bytes = Uint8List.fromList(utf8.encode(text));
    final savedPath =
        await ref.read(platformFilePickerServiceProvider).saveFileCopy(
              dialogTitle: localizedText(
                context,
                en: 'Save exported note',
                ar: 'حفظ الملاحظة المصدّرة',
                de: 'Exportierte Notiz speichern',
                ru: 'Сохранить экспортированную заметку',
              ),
              fileName: fileName,
              allowedExtensions: const ['txt'],
              bytes: bytes,
            );
    if (savedPath == null) {
      _showSnack(
        localizedText(
          context,
          en: 'Note export cancelled.',
          ar: 'تم إلغاء تصدير الملاحظة.',
          de: 'Notizexport abgebrochen.',
          ru: 'Экспорт заметки отменен.',
        ),
      );
      return;
    }

    final folder = await getApplicationDocumentsDirectory();
    final exportDir = Directory(p.join(folder.path, 'exports'));
    if (!await exportDir.exists()) {
      await exportDir.create(recursive: true);
    }

    final file = File(p.join(exportDir.path, fileName));
    await file.writeAsString(text);

    _showSnack(
      localizedText(
        context,
        en: 'Note saved to your device.',
        ar: 'تم حفظ الملاحظة على جهازك.',
        de: 'Notiz auf deinem Gerät gespeichert.',
        ru: 'Заметка сохранена на устройстве.',
      ),
    );
  }

  String _buildNoteExportFileName(Note note) {
    final sanitizedTitle = note.title
        .replaceAll(RegExp(r'[^\w\s-]'), '')
        .trim()
        .replaceAll(RegExp(r'\s+'), '_');
    return '${sanitizedTitle.isEmpty ? 'note' : sanitizedTitle}_${DateTime.now().millisecondsSinceEpoch}.txt';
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
    _showSnack(
      localizedText(
        context,
        en: 'Labels updated.',
        ar: 'تم تحديث التصنيفات.',
        de: 'Labels aktualisiert.',
        ru: 'Метки обновлены.',
      ),
    );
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
          ? localizedText(
              context,
              en: 'Calendar handoff opened.',
              ar: 'تم فتح التسليم إلى التقويم.',
              de: 'Kalender-Übergabe geöffnet.',
              ru: 'Открыта передача в календарь.',
            )
          : localizedText(
              context,
              en: 'Calendar handoff did not complete.',
              ar: 'لم يكتمل التسليم إلى التقويم.',
              de: 'Kalender-Übergabe wurde nicht abgeschlossen.',
              ru: 'Передача в календарь не завершилась.',
            ),
    );
  }

  Future<void> _showNoteActionsSheet({
    required BuildContext context,
    required Offset globalPosition,
    required Note note,
    required List<NoteAttachment> attachments,
    required int pendingSuggestionCount,
  }) async {
    HapticFeedback.mediumImpact();

    final overlayBox =
        Overlay.of(context).context.findRenderObject() as RenderBox?;
    if (overlayBox == null) return;

    final localPosition = overlayBox.globalToLocal(globalPosition);
    const horizontalMargin = 12.0;
    const verticalMargin = 12.0;
    const preferredMenuWidth = 304.0;
    const actionCount = 10;
    final menuWidth = math.min(
      preferredMenuWidth,
      math.max(overlayBox.size.width - (horizontalMargin * 2), 0.0),
    ).toDouble();
    final estimatedHeight =
        (160.0 + (actionCount * 48.0)).clamp(260.0, 500.0).toDouble();
    final maxLeft = math.max(
      horizontalMargin,
      overlayBox.size.width - menuWidth - horizontalMargin,
    );
    final left = (localPosition.dx - (menuWidth / 2))
        .clamp(horizontalMargin, maxLeft)
        .toDouble();
    final maxTop = math.max(
      verticalMargin,
      overlayBox.size.height - estimatedHeight - verticalMargin,
    );
    final spaceBelow =
        overlayBox.size.height - localPosition.dy - verticalMargin;
    final top = spaceBelow >= estimatedHeight
        ? (localPosition.dy + verticalMargin).clamp(verticalMargin, maxTop)
        : (localPosition.dy - estimatedHeight - verticalMargin)
            .clamp(verticalMargin, maxTop)
            .toDouble();

    await showGeneralDialog<void>(
      context: context,
      barrierLabel: localizedText(
        context,
        en: 'Note actions',
        ar: 'إجراءات الملاحظة',
        de: 'Notizaktionen',
        ru: 'Действия заметки',
      ),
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
                    maxHeight: overlayBox.size.height - (verticalMargin * 2),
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
                                    icon: Icons.task_alt_rounded,
                                    label: localizedText(
                                      context,
                                      en: 'Convert to task',
                                      ar: 'تحويل إلى مهمة',
                                      de: 'In Aufgabe umwandeln',
                                      ru: 'Преобразовать в задачу',
                                    ),
                                    onTap: () => runAction(
                                      () => _convertNoteToTask(note),
                                    ),
                                  ),
                                  _NoteActionTile(
                                    icon: Icons.event_outlined,
                                    label: localizedText(
                                      context,
                                      en: 'Convert to calendar event',
                                      ar: 'تحويل إلى حدث تقويم',
                                      de: 'In Kalenderereignis umwandeln',
                                      ru: 'Преобразовать в событие календаря',
                                    ),
                                    onTap: () => runAction(
                                      () => _convertNoteToEvent(note),
                                    ),
                                  ),
                                  const _MenuDivider(),
                                  _NoteActionTile(
                                    icon: Icons.auto_awesome_rounded,
                                    label: pendingSuggestionCount > 0
                                        ? localizedText(
                                            context,
                                            en: 'Review AI suggestions',
                                            ar: 'مراجعة اقتراحات الذكاء',
                                            de: 'KI-Vorschläge prüfen',
                                            ru: 'Проверить предложения ИИ',
                                          )
                                        : localizedText(
                                            context,
                                            en: 'Review AI state',
                                            ar: 'مراجعة حالة الذكاء',
                                            de: 'KI-Status prüfen',
                                            ru: 'Проверить состояние ИИ',
                                          ),
                                    onTap: () {
                                      Navigator.of(dialogContext).pop();
                                      _showAiReviewSheet(context, note);
                                    },
                                  ),
                                  _NoteActionTile(
                                    icon: Icons.label_outline_rounded,
                                    label: localizedText(
                                      context,
                                      en: 'Apply labels',
                                      ar: 'تطبيق الوسوم',
                                      de: 'Labels anwenden',
                                      ru: 'Применить метки',
                                    ),
                                    onTap: () => runAction(
                                      () => _applyLabelsFromNoteSurface(note),
                                    ),
                                  ),
                                  _NoteActionTile(
                                    icon: note.isPinned
                                        ? Icons.push_pin
                                        : Icons.push_pin_outlined,
                                    label: note.isPinned
                                        ? localizedText(
                                            context,
                                            en: 'Unpin note',
                                            ar: 'إلغاء تثبيت الملاحظة',
                                            de: 'Notiz lösen',
                                            ru: 'Открепить заметку',
                                          )
                                        : localizedText(
                                            context,
                                            en: 'Pin note',
                                            ar: 'تثبيت الملاحظة',
                                            de: 'Notiz anheften',
                                            ru: 'Закрепить заметку',
                                          ),
                                    onTap: () => runAction(() async {
                                      await ref
                                          .read(notesRepositoryProvider)
                                          .togglePin(note.id);
                                    }),
                                  ),
                                  _NoteActionTile(
                                    icon: Icons.copy_outlined,
                                    label: localizedText(
                                      context,
                                      en: 'Duplicate note',
                                      ar: 'نسخ الملاحظة',
                                      de: 'Notiz duplizieren',
                                      ru: 'Дублировать заметку',
                                    ),
                                    onTap: () => runAction(() async {
                                      await ref
                                          .read(notesRepositoryProvider)
                                          .duplicateNote(note.id);
                                      _showSnack(
                                        localizedText(
                                          context,
                                          en: 'Note duplicated.',
                                          ar: 'تم نسخ الملاحظة.',
                                          de: 'Notiz dupliziert.',
                                          ru: 'Заметка продублирована.',
                                        ),
                                      );
                                    }),
                                  ),
                                  const _MenuDivider(),
                                  _NoteActionTile(
                                    icon: Icons.ios_share_rounded,
                                    label: localizedText(
                                      context,
                                      en: 'Export note',
                                      ar: 'تصدير الملاحظة',
                                      de: 'Notiz exportieren',
                                      ru: 'Экспорт заметки',
                                    ),
                                    onTap: () => runAction(
                                      () => _showExportNoteDialog(note),
                                    ),
                                  ),
                                  _NoteActionTile(
                                    icon: Icons.archive_outlined,
                                    label: localizedText(
                                      context,
                                      en: 'Archive note',
                                      ar: 'أرشفة الملاحظة',
                                      de: 'Notiz archivieren',
                                      ru: 'Архивировать заметку',
                                    ),
                                    onTap: () => runAction(() async {
                                      await ref
                                          .read(notesRepositoryProvider)
                                          .archiveNote(note.id);
                                      _showSnack(
                                        localizedText(
                                          context,
                                          en: 'Note archived.',
                                          ar: 'تمت أرشفة الملاحظة.',
                                          de: 'Notiz archiviert.',
                                          ru: 'Заметка архивирована.',
                                        ),
                                      );
                                    }),
                                  ),
                                  _NoteActionTile(
                                    icon: Icons.delete_outline_rounded,
                                    label: localizedText(
                                      context,
                                      en: 'Move to trash',
                                      ar: 'نقل إلى المهملات',
                                      de: 'In den Papierkorb verschieben',
                                      ru: 'Переместить в корзину',
                                    ),
                                    destructive: true,
                                    onTap: () => runAction(() async {
                                      await _moveNoteToTrash(note);
                                      _showSnack(
                                        localizedText(
                                          context,
                                          en: 'Note moved to trash.',
                                          ar: 'تم نقل الملاحظة إلى المهملات.',
                                          de: 'Notiz in den Papierkorb verschoben.',
                                          ru: 'Заметка перемещена в корзину.',
                                        ),
                                      );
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

  Future<void> _openLabelsDialog() async {
    await showDialog<void>(
      context: context,
      builder: (context) => const LabelManagementDialog.manage(),
    );
  }

  void _showAiReviewSheet(BuildContext context, Note note) {
    _unfocusSearch();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      enableDrag: true,
      showDragHandle: true,
      useSafeArea: true,
      backgroundColor: AppTheme.sheetSurfaceColor(context),
      shape: AppTheme.bottomSheetShape(),
      builder: (context) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.92,
        minChildSize: 0.35,
        maxChildSize: 0.92,
        builder: (context, scrollController) => AiNoteReviewSheet(
          note: note,
          scrollController: scrollController,
        ),
      ),
    );
  }

  void _showAddNoteDialog(BuildContext context) {
    _unfocusSearch();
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
    AppTopNotification.show(
      context,
      message: message,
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
    required this.renderMode,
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
  final _NotesRenderMode renderMode;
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
    final performanceMode = ref.watch(
      noteCardPerformanceModeProvider(
        (
          noteId: note.id,
          aiStatus: note.aiStatus,
          renderMode: renderMode,
        ),
      ),
    );
    final pendingSuggestionCount =
        ref.watch(pendingSuggestionCountForVisibleNoteProvider(note.id));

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

class _NotesFrameStats {
  int frameCount = 0;
  int framesOver16ms = 0;
  int framesOver33ms = 0;
  int _buildMsTotal = 0;
  int _rasterMsTotal = 0;
  int _frameMsTotal = 0;
  int maxBuildMs = 0;
  int maxRasterMs = 0;
  int maxFrameMs = 0;

  void addAll(List<NotesFrameSample> samples) {
    for (final sample in samples) {
      final buildMs = sample.buildDuration.inMicroseconds / 1000;
      final rasterMs = sample.rasterDuration.inMicroseconds / 1000;
      final frameMs = sample.totalSpan.inMicroseconds / 1000;
      frameCount += 1;
      if (frameMs > 16) {
        framesOver16ms += 1;
      }
      if (frameMs > 33) {
        framesOver33ms += 1;
      }
      _buildMsTotal += buildMs.round();
      _rasterMsTotal += rasterMs.round();
      _frameMsTotal += frameMs.round();
      if (buildMs > maxBuildMs) {
        maxBuildMs = buildMs.round();
      }
      if (rasterMs > maxRasterMs) {
        maxRasterMs = rasterMs.round();
      }
      if (frameMs > maxFrameMs) {
        maxFrameMs = frameMs.round();
      }
    }
  }

  int get averageBuildMs => frameCount == 0 ? 0 : (_buildMsTotal / frameCount).round();

  int get averageRasterMs =>
      frameCount == 0 ? 0 : (_rasterMsTotal / frameCount).round();

  int get averageFrameMs =>
      frameCount == 0 ? 0 : (_frameMsTotal / frameCount).round();

  void reset() {
    frameCount = 0;
    framesOver16ms = 0;
    framesOver33ms = 0;
    _buildMsTotal = 0;
    _rasterMsTotal = 0;
    _frameMsTotal = 0;
    maxBuildMs = 0;
    maxRasterMs = 0;
    maxFrameMs = 0;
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
    final color = destructive ? Colors.redAccent : null;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
          child: Row(
            children: [
              Icon(icon, size: 20, color: color),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: color,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MenuDivider extends StatelessWidget {
  const _MenuDivider();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      child: Divider(
        height: 1,
        color: AppTheme.borderColorFor(context, opacity: 0.72),
      ),
    );
  }
}

class _EmptyNotesState extends StatelessWidget {
  const _EmptyNotesState({
    required this.query,
    required this.l10n,
    required this.onCreate,
  });

  final String query;
  final AppLocalizations l10n;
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
              hasQuery ? l10n.notesSearchEmptyTitle : l10n.notesEmptyTitle,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 8),
            Text(
              hasQuery
                  ? l10n.notesSearchEmptySubtitle
                  : l10n.notesEmptySubtitle,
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
