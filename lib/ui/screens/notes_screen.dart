import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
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
import 'package:mind_flow/database/note_list_query.dart';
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
import 'package:mind_flow/ui/state/beta_features_preferences.dart';
import 'package:mind_flow/ui/screens/notes_screen_performance_probe.dart';
import 'package:mind_flow/ui/widgets/ai_note_review_sheet.dart';
import 'package:mind_flow/ui/widgets/label_management_dialog.dart';
import 'package:mind_flow/ui/widgets/note_card.dart';
import 'package:mind_flow/ui/widgets/note_editor_dialog.dart';
import 'package:mind_flow/ui/widgets/task_editor_dialog.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

const _notesHeaderLogoAsset = 'assets/logo/qto_logo_icon_square.png';
const _notesListCardHeight = 208.0;
const _notesListGap = 12.0;
const _notesListItemExtent = _notesListCardHeight + _notesListGap;

final visibleNoteRowsProvider = StreamProvider.autoDispose
    .family<List<VisibleNoteRow>, NotesListQuery>((ref, query) {
  return ref.watch(notesRepositoryProvider).watchVisibleNoteRows(query: query);
});

final noteCardNoteStreamProvider =
    StreamProvider.autoDispose.family<Note?, int>((ref, noteId) {
  return ref.watch(notesRepositoryProvider).watchNoteByIdStream(noteId);
});

final noteCardViewDataProvider =
    Provider.autoDispose.family<_NoteCardViewData?, int>((ref, noteId) {
  final note = ref.watch(noteCardNoteStreamProvider(noteId)).valueOrNull;
  if (note == null) {
    return null;
  }
  return _NoteCardViewData.fromNote(note);
});

final noteCardAttachmentPathsProvider = Provider.autoDispose
    .family<_NoteAttachmentPathSnapshot, int>((ref, noteId) {
  return ref.watch(
    noteAttachmentsProvider(noteId).select((value) {
      final attachments = value.valueOrNull;
      if (attachments == null || attachments.isEmpty) {
        return const _NoteAttachmentPathSnapshot.empty();
      }
      return _NoteAttachmentPathSnapshot(
        attachments
            .map((attachment) => attachment.filePath)
            .toList(growable: false),
      );
    }),
  );
});

final pendingSuggestionCountsByNoteProvider =
    StreamProvider.autoDispose<Map<int, int>>((ref) {
  return ref.watch(aiRepositoryProvider).watchPendingSuggestionCountsByNote();
});

final pendingSuggestionCountStreamProvider =
    StreamProvider.autoDispose.family<int, int>((ref, noteId) {
  return ref.watch(aiRepositoryProvider).watchPendingSuggestionCountForNote(
        noteId,
      );
});

final pendingSuggestionCountForVisibleNoteProvider =
    Provider.autoDispose.family<int, int>((ref, noteId) {
  return ref.watch(
    pendingSuggestionCountStreamProvider(noteId).select(
      (value) => value.valueOrNull ?? 0,
    ),
  );
});

final noteQueuePresentationProvider = Provider.autoDispose
    .family<({bool isActive, bool isQueued, String? activeStage}), int>(
        (ref, noteId) {
  return ref.watch(
    aiNoteQueueStatusProvider.select((value) {
      final status = value.valueOrNull;
      final queuedSet = status?.queuedNoteIdSet ?? const <int>{};
      return (
        isActive: status?.activeNoteId == noteId,
        isQueued: queuedSet.contains(noteId),
        activeStage:
            status?.activeNoteId == noteId ? status?.activeStage : null,
      );
    }),
  );
});

final noteAiFlowLabelProvider =
    Provider.autoDispose.family<String?, ({int noteId, String aiStatus})>(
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

final noteCardPerformanceModeProvider = Provider.autoDispose.family<
    NoteCardPerformanceMode,
    ({int noteId, String aiStatus, _NotesRenderMode renderMode})>(
  (ref, args) {
    final hasLiveAiState = switch (args.aiStatus) {
      AiNoteStatus.processing ||
      AiNoteStatus.queued ||
      AiNoteStatus.retrying =>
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
      return switch (args.renderMode) {
        _NotesRenderMode.normal => NoteCardPerformanceMode.normal,
        _NotesRenderMode.queueActive => NoteCardPerformanceMode.queueActive,
        _NotesRenderMode.queueHot => NoteCardPerformanceMode.queueHot,
      };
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

@immutable
class _NotesCacheBudget {
  const _NotesCacheBudget({
    required this.listExtentMultiplier,
    required this.gridExtentPx,
  });

  final double listExtentMultiplier;
  final double gridExtentPx;
}

@immutable
class _NoteCardViewData {
  const _NoteCardViewData({
    required this.id,
    required this.title,
    required this.originalText,
    required this.refinedText,
    required this.tagPreview,
    required this.isPinned,
    required this.aiStatus,
    required this.colorIndex,
    required this.isChecklist,
    required this.createdAt,
    required this.updatedAt,
    required this.manualOrder,
  });

  factory _NoteCardViewData.fromNote(Note note) {
    return _NoteCardViewData(
      id: note.id,
      title: note.title,
      originalText: note.originalText,
      refinedText: note.refinedText,
      tagPreview: _buildNoteTagPreview(note.tags),
      isPinned: note.isPinned,
      aiStatus: note.aiStatus,
      colorIndex: note.colorIndex,
      isChecklist: note.isChecklist,
      createdAt: note.createdAt,
      updatedAt: note.updatedAt,
      manualOrder: note.manualOrder,
    );
  }

  factory _NoteCardViewData.fromVisibleRow(VisibleNoteRow row) {
    return _NoteCardViewData(
      id: row.id,
      title: row.title,
      originalText: row.originalText,
      refinedText: row.refinedText,
      tagPreview: _buildNoteTagPreview(row.tags),
      isPinned: row.isPinned,
      aiStatus: row.aiStatus,
      colorIndex: row.colorIndex,
      isChecklist: row.isChecklist,
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
      manualOrder: row.manualOrder,
    );
  }

  final int id;
  final String title;
  final String originalText;
  final String? refinedText;
  final List<String> tagPreview;
  final bool isPinned;
  final String aiStatus;
  final int? colorIndex;
  final bool isChecklist;
  final DateTime createdAt;
  final DateTime updatedAt;
  final int manualOrder;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is _NoteCardViewData &&
          other.id == id &&
          other.title == title &&
          other.originalText == originalText &&
          other.refinedText == refinedText &&
          listEquals(other.tagPreview, tagPreview) &&
          other.isPinned == isPinned &&
          other.aiStatus == aiStatus &&
          other.colorIndex == colorIndex &&
          other.isChecklist == isChecklist &&
          other.createdAt == createdAt &&
          other.updatedAt == updatedAt &&
          other.manualOrder == manualOrder;

  @override
  int get hashCode => Object.hash(
        id,
        title,
        originalText,
        refinedText,
        Object.hashAll(tagPreview),
        isPinned,
        aiStatus,
        colorIndex,
        isChecklist,
        createdAt,
        updatedAt,
        manualOrder,
      );
}

List<String> _buildNoteTagPreview(String? rawTags) {
  final decoded = decodeStoredLabels(rawTags);
  if (decoded.isEmpty) {
    return const <String>[];
  }
  return decoded.take(3).toList(growable: false);
}

@immutable
class _NoteAttachmentPathSnapshot {
  const _NoteAttachmentPathSnapshot(this.paths);

  const _NoteAttachmentPathSnapshot.empty() : paths = const <String>[];

  final List<String> paths;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is _NoteAttachmentPathSnapshot && listEquals(other.paths, paths);

  @override
  int get hashCode => Object.hashAll(paths);
}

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

extension _NotesSortModeRepositoryMapping on _NotesSortMode {
  NotesSortMode toRepositorySortMode() {
    return switch (this) {
      _NotesSortMode.modified => NotesSortMode.modified,
      _NotesSortMode.created => NotesSortMode.created,
      _NotesSortMode.manual => NotesSortMode.manual,
    };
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
  static const int _initialVisiblePageSize = 40;
  static const int _visiblePageSizeStep = 40;
  static const double _loadMoreExtentAfterThreshold = 600;

  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  Timer? _searchDebounce;

  _NotesViewMode _viewMode = _NotesViewMode.list;
  _NotesSortMode _sortMode = _NotesSortMode.modified;
  int _visiblePageSize = _initialVisiblePageSize;
  int _lastVisibleRowCount = 0;
  bool _visiblePageRequestPending = false;
  bool _visibleRowsExhausted = false;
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
  final Set<int> _changedNoteIdsInWindow = <int>{};
  final Set<int> _changedProjectionNoteIdsInWindow = <int>{};
  Map<int, VisibleNoteRow> _lastVisibleRowsById = <int, VisibleNoteRow>{};
  List<int> _lastOrderedVisibleNoteIds = const <int>[];
  int _orderedIdEmissionCount = 0;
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

  bool _canShowOriginal({
    required String originalText,
    required String? refinedText,
  }) {
    final refined = refinedText?.trim() ?? '';
    final original = originalText.trim();
    return refined.isNotEmpty && original.isNotEmpty && refined != original;
  }

  bool _isShowingOriginal({
    required int noteId,
    required String originalText,
    required String? refinedText,
  }) {
    if (!_canShowOriginal(
      originalText: originalText,
      refinedText: refinedText,
    )) {
      return false;
    }
    return _showOriginalByNoteId[noteId] ?? false;
  }

  void _setShowOriginal(
    int noteId,
    bool showOriginal, {
    required String originalText,
    required String? refinedText,
  }) {
    if (!_canShowOriginal(
      originalText: originalText,
      refinedText: refinedText,
    )) {
      return;
    }
    setState(() {
      _showOriginalByNoteId[noteId] = showOriginal;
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

  void _resetVisiblePageState() {
    _visiblePageSize = _initialVisiblePageSize;
    _lastVisibleRowCount = 0;
    _visiblePageRequestPending = false;
    _visibleRowsExhausted = false;
  }

  void _resetVisiblePageStateIfNeeded() {
    if (_visiblePageSize == _initialVisiblePageSize &&
        _lastVisibleRowCount == 0 &&
        !_visiblePageRequestPending &&
        !_visibleRowsExhausted) {
      return;
    }
    if (!mounted) {
      _resetVisiblePageState();
      return;
    }
    setState(_resetVisiblePageState);
  }

  void _trackVisiblePageRows(List<VisibleNoteRow> rows) {
    final nextCount = rows.length;
    final exhausted = nextCount < _visiblePageSize;
    if (_visiblePageRequestPending && nextCount != _lastVisibleRowCount) {
      _visiblePageRequestPending = false;
    }
    if (_visiblePageRequestPending && exhausted) {
      _visiblePageRequestPending = false;
    }
    _lastVisibleRowCount = nextCount;
    _visibleRowsExhausted = exhausted;
  }

  void _maybeLoadMoreVisibleRows(ScrollMetrics metrics) {
    if (metrics.extentAfter >= _loadMoreExtentAfterThreshold) {
      return;
    }
    if (_visibleRowsExhausted ||
        _visiblePageRequestPending ||
        _lastVisibleRowCount < _visiblePageSize) {
      return;
    }
    if (!mounted) {
      return;
    }
    setState(() {
      _visiblePageSize += _visiblePageSizeStep;
      _visiblePageRequestPending = true;
    });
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
            'viewMode': _effectiveViewMode().name,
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
          'viewMode': _effectiveViewMode().name,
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

  Future<Note?> _loadCurrentNote(int noteId) {
    return ref.read(notesRepositoryProvider).getNoteById(noteId);
  }

  Future<void> _withCurrentNote(
    int noteId,
    FutureOr<void> Function(Note note) action,
  ) async {
    final note = await _loadCurrentNote(noteId);
    if (note == null) {
      return;
    }
    await action(note);
  }

  Future<void> _moveNoteToTrash(Note note) async {
    await ref
        .read(aiNoteProcessorProvider)
        .cancelQueuedNoteIds(<int>{note.id}, reason: 'note_trashed');
    await ref.read(notesRepositoryProvider).moveToTrash(note.id);
    if (!mounted) {
      return;
    }
    AppTopNotification.show(
      context,
      message: localizedText(
        context,
        en: 'Note moved to Trash.',
        ar: 'تم نقل الملاحظة إلى سلة المهملات.',
        de: 'Notiz in den Papierkorb verschoben.',
        ru: 'Заметка перемещена в корзину.',
      ),
      tone: AppTopNotificationTone.info,
      actionLabel: localizedText(
        context,
        en: 'Undo',
        ar: 'تراجع',
        de: 'Rückgängig',
        ru: 'Отменить',
      ),
      onActionPressed: () {
        ref.read(notesRepositoryProvider).restoreFromTrash(note.id);
      },
    );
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
    if (notification.depth != 0) {
      return false;
    }

    if (notification is ScrollUpdateNotification ||
        notification is ScrollEndNotification) {
      _maybeLoadMoreVisibleRows(notification.metrics);
    }
    final diagnosticsEnabled =
        ref.read(uiPerformanceDiagnosticsEnabledProvider);

    if (notification is ScrollStartNotification) {
      _unfocusSearch();
      _setScrollingState(true);
      if (diagnosticsEnabled) {
        _scrollDiagnosticsStartedAt ??= DateTime.now();
        _ensureRebuildWindow(_lastQueueStatus);
      }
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
      if (diagnosticsEnabled) {
        _scrollDiagnosticsStartedAt ??= DateTime.now();
        _ensureRebuildWindow(_lastQueueStatus);
        _scrollUpdateCount += 1;
        final delta = (notification.scrollDelta ?? 0).abs();
        _scrollDistancePx += delta;
        if (delta > _maxScrollDeltaPx) {
          _maxScrollDeltaPx = delta;
        }
        _flushScrollDiagnostics(reason: 'scroll_window_rollover');
      }
      return false;
    }

    if (notification is ScrollEndNotification) {
      if (diagnosticsEnabled) {
        _flushScrollDiagnostics(reason: 'scroll_end', force: true);
      }
      _setScrollingState(false);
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
    final runtimeDiagnostics = _safeRuntimeDiagnosticsSnapshot();
    unawaited(
      ref.read(appDiagnosticsServiceProvider).logEvent(
        scope: 'ui.notes',
        event: 'scroll_performance_window',
        data: <String, Object?>{
          'reason': reason,
          'windowMs': elapsed.inMilliseconds,
          'viewMode': _effectiveViewMode().name,
          'renderMode': _renderMode.name,
          'scrollUpdateCount': _scrollUpdateCount,
          'scrollDistancePx': _scrollDistancePx.round(),
          'maxScrollDeltaPx': _maxScrollDeltaPx.round(),
          'scrollDirection': _lastScrollDirection,
          'scrollReducedPaint': _isActivelyScrolling,
          'screenBuilds': _screenBuildCount,
          'noteCardBuilds': _noteCardBuildCount,
          'uniqueVisibleNotes': _rebuiltNoteIds.length,
          'visibleNoteCount': _lastOrderedVisibleNoteIds.length,
          'changedNoteCount': _changedNoteIdsInWindow.length,
          'changedProjectionNoteCount':
              _changedProjectionNoteIdsInWindow.length,
          'changedNoteIds': _changedNoteIdsInWindow.toList(growable: false),
          'changedProjectionNoteIds':
              _changedProjectionNoteIdsInWindow.toList(growable: false),
          'orderedIdEmissionCount': _orderedIdEmissionCount,
          'queueDepth': _queueDepth(status),
          'activeStage': status?.activeStage,
          'activeElapsedMs': status?.activeElapsedMs,
          'runtimeResidency': runtimeDiagnostics['runtimeResidency'],
          'runtimeBusy': runtimeDiagnostics['runtimeBusy'],
          'runtimeBusyReason': runtimeDiagnostics['runtimeBusyReason'],
          'runtimeResting': runtimeDiagnostics['runtimeResting'],
          'runtimeWarmCount': runtimeDiagnostics['runtimeWarmCount'],
          'runtimeRestEntryCount': runtimeDiagnostics['runtimeRestEntryCount'],
          'memoryPressureDeferredCount':
              runtimeDiagnostics['memoryPressureDeferredCount'],
          'memoryPressureReleaseCount':
              runtimeDiagnostics['memoryPressureReleaseCount'],
          'scenarioRunActive': runtimeDiagnostics['scenarioRunActive'],
          'scenarioRunId': runtimeDiagnostics['scenarioRunId'],
          'scenarioMode': runtimeDiagnostics['scenarioMode'],
          'parallelSupported': runtimeDiagnostics['parallelSupported'],
          'benchmarkActive': runtimeDiagnostics['benchmarkActive'],
          'activeWorkTypes': runtimeDiagnostics['activeWorkTypes'],
          'activeInferenceCount': runtimeDiagnostics['activeInferenceCount'],
          'activeNoteInferenceCount':
              runtimeDiagnostics['activeNoteInferenceCount'],
          'activeBackgroundInferenceCount':
              runtimeDiagnostics['activeBackgroundInferenceCount'],
          'activeDetachedBackgroundEngineCount':
              runtimeDiagnostics['activeDetachedBackgroundEngineCount'],
          'usingBackgroundEngine': runtimeDiagnostics['usingBackgroundEngine'],
          'scenarioRouteLockActive':
              runtimeDiagnostics['scenarioRouteLockActive'],
          'scenarioRouteLockBackend':
              runtimeDiagnostics['scenarioRouteLockBackend'],
          'scenarioRouteLockReason':
              runtimeDiagnostics['scenarioRouteLockReason'],
          'frameSampleCount': _scrollFrameStats.frameCount,
          'framesOver16ms': _scrollFrameStats.framesOver16ms,
          'framesOver33ms': _scrollFrameStats.framesOver33ms,
          'avgBuildMs': _scrollFrameStats.averageBuildMs,
          'maxBuildMs': _scrollFrameStats.maxBuildMs,
          'avgRasterMs': _scrollFrameStats.averageRasterMs,
          'maxRasterMs': _scrollFrameStats.maxRasterMs,
          'avgFrameMs': _scrollFrameStats.averageFrameMs,
          'maxFrameMs': _scrollFrameStats.maxFrameMs,
          if (mediaQuery != null)
            'viewportWidth': mediaQuery.size.width.round(),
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
    if (_isActivelyScrolling == value) {
      return;
    }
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
    if (_noteCardBuildCount == 0 &&
        _screenBuildCount == 0 &&
        _changedNoteIdsInWindow.isEmpty &&
        _changedProjectionNoteIdsInWindow.isEmpty &&
        _orderedIdEmissionCount == 0) {
      _rebuildWindowStartedAt = now;
      return;
    }

    final status = _lastQueueStatus;
    final runtimeDiagnostics = _safeRuntimeDiagnosticsSnapshot();
    unawaited(
      ref.read(appDiagnosticsServiceProvider).logEvent(
        scope: 'ui.notes',
        event: 'rebuild_pressure_window',
        data: <String, Object?>{
          'reason': reason,
          'windowMs': elapsed.inMilliseconds,
          'viewMode': _effectiveViewMode().name,
          'renderMode': _renderMode.name,
          'screenBuilds': _screenBuildCount,
          'noteCardBuilds': _noteCardBuildCount,
          'uniqueVisibleNotes': _rebuiltNoteIds.length,
          'visibleNoteCount': _lastOrderedVisibleNoteIds.length,
          'changedNoteCount': _changedNoteIdsInWindow.length,
          'changedProjectionNoteCount':
              _changedProjectionNoteIdsInWindow.length,
          'changedNoteIds': _changedNoteIdsInWindow.toList(growable: false),
          'changedProjectionNoteIds':
              _changedProjectionNoteIdsInWindow.toList(growable: false),
          'orderedIdEmissionCount': _orderedIdEmissionCount,
          'activeStage': status?.activeStage,
          'activeElapsedMs': status?.activeElapsedMs,
          'queueDepth': _queueDepth(status),
          'maxQueueDepthSeen': _maxQueueDepthSeenInWindow,
          'maxActiveElapsedMsSeen': _maxActiveElapsedMsSeen,
          'runtimeResidency': runtimeDiagnostics['runtimeResidency'],
          'runtimeBusy': runtimeDiagnostics['runtimeBusy'],
          'runtimeBusyReason': runtimeDiagnostics['runtimeBusyReason'],
          'runtimeResting': runtimeDiagnostics['runtimeResting'],
          'runtimeWarmCount': runtimeDiagnostics['runtimeWarmCount'],
          'runtimeRestEntryCount': runtimeDiagnostics['runtimeRestEntryCount'],
          'memoryPressureDeferredCount':
              runtimeDiagnostics['memoryPressureDeferredCount'],
          'memoryPressureReleaseCount':
              runtimeDiagnostics['memoryPressureReleaseCount'],
          'scenarioRunActive': runtimeDiagnostics['scenarioRunActive'],
          'scenarioRunId': runtimeDiagnostics['scenarioRunId'],
          'scenarioMode': runtimeDiagnostics['scenarioMode'],
          'parallelSupported': runtimeDiagnostics['parallelSupported'],
          'benchmarkActive': runtimeDiagnostics['benchmarkActive'],
          'activeWorkTypes': runtimeDiagnostics['activeWorkTypes'],
          'activeInferenceCount': runtimeDiagnostics['activeInferenceCount'],
          'activeNoteInferenceCount':
              runtimeDiagnostics['activeNoteInferenceCount'],
          'activeBackgroundInferenceCount':
              runtimeDiagnostics['activeBackgroundInferenceCount'],
          'activeDetachedBackgroundEngineCount':
              runtimeDiagnostics['activeDetachedBackgroundEngineCount'],
          'usingBackgroundEngine': runtimeDiagnostics['usingBackgroundEngine'],
          'scenarioRouteLockActive':
              runtimeDiagnostics['scenarioRouteLockActive'],
          'scenarioRouteLockBackend':
              runtimeDiagnostics['scenarioRouteLockBackend'],
          'scenarioRouteLockReason':
              runtimeDiagnostics['scenarioRouteLockReason'],
        },
      ),
    );

    _rebuildWindowStartedAt = now;
    _screenBuildCount = 0;
    _noteCardBuildCount = 0;
    _maxQueueDepthSeenInWindow = _queueDepth(status);
    _maxActiveElapsedMsSeen = status?.activeElapsedMs ?? 0;
    _rebuiltNoteIds.clear();
    _changedNoteIdsInWindow.clear();
    _changedProjectionNoteIdsInWindow.clear();
    _orderedIdEmissionCount = 0;
  }

  bool _queueIsBusy(AiNoteQueueStatus? status) => _queueDepth(status) > 0;

  bool _shouldCollectBuildDiagnostics() {
    if (!ref.read(uiPerformanceDiagnosticsEnabledProvider)) {
      return false;
    }
    return _queueIsBusy(_lastQueueStatus) ||
        _scrollDiagnosticsStartedAt != null;
  }

  int _queueDepth(AiNoteQueueStatus? status) =>
      (status?.queuedCount ?? 0) + (status?.activeCount ?? 0);

  Map<String, Object?> _safeRuntimeDiagnosticsSnapshot() {
    try {
      return ref.read(aiRuntimeManagerProvider).currentPerformanceDiagnostics();
    } catch (_) {
      return const <String, Object?>{};
    }
  }

  void _recordVisibleRowsAttribution(List<VisibleNoteRow> rows) {
    final currentRowsById = <int, VisibleNoteRow>{
      for (final row in rows) row.id: row,
    };
    final orderedVisibleNoteIds =
        rows.map((row) => row.id).toList(growable: false);

    if (ref.read(uiPerformanceDiagnosticsEnabledProvider) &&
        _shouldCollectBuildDiagnostics()) {
      final changedNoteIds = _collectChangedIds<VisibleNoteRow>(
        _lastVisibleRowsById,
        currentRowsById,
      );
      if (changedNoteIds.isNotEmpty) {
        _changedNoteIdsInWindow.addAll(changedNoteIds);
      }
      if (!listEquals(_lastOrderedVisibleNoteIds, orderedVisibleNoteIds)) {
        _orderedIdEmissionCount += 1;
      }
    }

    _lastVisibleRowsById = currentRowsById;
    _lastOrderedVisibleNoteIds = orderedVisibleNoteIds;
  }

  List<int> _collectChangedIds<T>(
    Map<int, T> previous,
    Map<int, T> current,
  ) {
    final ids = <int>{
      ...previous.keys,
      ...current.keys,
    }.toList(growable: false)
      ..sort();
    return ids
        .where((id) => previous[id] != current[id])
        .toList(growable: false);
  }

  _NotesRenderMode _deriveRenderMode(AiNoteQueueStatus? status) {
    final activeCount = status?.activeCount ?? 0;
    final queuedCount = status?.queuedCount ?? 0;
    final hasActiveWork = activeCount > 0;
    final hasBlockedPendingWork =
        (status?.isPaused ?? false) && queuedCount > 0;

    if (!hasActiveWork && !hasBlockedPendingWork) {
      return _NotesRenderMode.normal;
    }

    if (hasBlockedPendingWork && !hasActiveWork) {
      return _NotesRenderMode.queueActive;
    }

    final runtimePressureLevel = status?.runtimePressureLevel ?? 0;
    final activeElapsedMs = status?.activeElapsedMs ?? 0;
    final hasBacklog = queuedCount > 0;
    final hasLargeBacklog =
        activeCount + queuedCount >= _hotQueueDepthThreshold;

    if (hasLargeBacklog ||
        (hasBacklog && runtimePressureLevel > 1) ||
        (hasBacklog && activeElapsedMs > 25000)) {
      return _NotesRenderMode.queueHot;
    }
    return _NotesRenderMode.queueActive;
  }

  _NotesCacheBudget _cacheBudgetForRenderMode() {
    return switch (_renderMode) {
      _NotesRenderMode.normal => const _NotesCacheBudget(
          listExtentMultiplier: 7,
          gridExtentPx: 320,
        ),
      _NotesRenderMode.queueActive => const _NotesCacheBudget(
          listExtentMultiplier: 6,
          gridExtentPx: 180,
        ),
      _NotesRenderMode.queueHot => const _NotesCacheBudget(
          listExtentMultiplier: 6,
          gridExtentPx: 120,
        ),
    };
  }

  _NotesViewMode _effectiveViewMode() {
    final betaFeaturesEnabled = ref.read(betaFeaturesEnabledProvider);
    return betaFeaturesEnabled ? _viewMode : _NotesViewMode.list;
  }

  double _cacheExtentForRenderMode(_NotesViewMode effectiveViewMode) {
    final budget = _cacheBudgetForRenderMode();
    if (effectiveViewMode == _NotesViewMode.list) {
      return _notesListItemExtent * budget.listExtentMultiplier;
    }
    return budget.gridExtentPx;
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
    ref.listen<String>(searchQueryProvider, (previous, next) {
      if (previous == next) {
        return;
      }
      _resetVisiblePageStateIfNeeded();
    });
    ref.listen<String?>(selectedLabelProvider, (previous, next) {
      if (previous == next) {
        return;
      }
      _resetVisiblePageStateIfNeeded();
    });
    _recordScreenBuild();
    _reportNotesScreenBuild(ref, 'screen');
    final searchQuery = ref.watch(searchQueryProvider);
    final selectedLabel = ref.watch(selectedLabelProvider);
    final betaFeaturesEnabled = ref.watch(betaFeaturesEnabledProvider);
    final effectiveViewMode =
        betaFeaturesEnabled ? _viewMode : _NotesViewMode.list;
    final visibleRowsAsync = ref.watch(
      visibleNoteRowsProvider(
        NotesListQuery(
          sortMode: _sortMode.toRepositorySortMode(),
          searchQuery: searchQuery,
          selectedLabel: selectedLabel,
          pageSize: _visiblePageSize,
        ),
      ),
    );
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
                    child: _buildTopBar(
                      context,
                      betaFeaturesEnabled: betaFeaturesEnabled,
                      effectiveViewMode: effectiveViewMode,
                    ),
                  ),
                  _buildPinnedLabelsBar(context),
                  Expanded(
                    child: visibleRowsAsync.when(
                      data: (rows) {
                        _trackVisiblePageRows(rows);
                        _recordVisibleRowsAttribution(rows);

                        final pinnedIds = <int>[];
                        final regularIds = <int>[];
                        final visibleRowsById = <int, VisibleNoteRow>{
                          for (final row in rows) row.id: row,
                        };
                        for (final row in rows) {
                          if (row.isPinned) {
                            pinnedIds.add(row.id);
                          } else {
                            regularIds.add(row.id);
                          }
                        }
                        final visibleIds =
                            rows.map((row) => row.id).toList(growable: false);

                        if (visibleIds.isEmpty) {
                          return _EmptyNotesState(
                            query: searchQuery,
                            l10n: l10n,
                            onCreate: () => _showAddNoteDialog(context),
                          );
                        }

                        return NotificationListener<ScrollNotification>(
                          onNotification: _handleScrollNotification,
                          child: CustomScrollView(
                            cacheExtent:
                                _cacheExtentForRenderMode(effectiveViewMode),
                            slivers: [
                              if (pinnedIds.isNotEmpty)
                                ..._buildNoteSectionSlivers(
                                  context: context,
                                  screenPadding: screenPadding,
                                  visibleRowsById: visibleRowsById,
                                  sectionNoteIds: pinnedIds,
                                  renderMode: renderMode,
                                  effectiveViewMode: effectiveViewMode,
                                ),
                              if (pinnedIds.isNotEmpty && regularIds.isNotEmpty)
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
                              if (regularIds.isNotEmpty)
                                ..._buildNoteSectionSlivers(
                                  context: context,
                                  screenPadding: screenPadding,
                                  visibleRowsById: visibleRowsById,
                                  sectionNoteIds: regularIds,
                                  renderMode: renderMode,
                                  effectiveViewMode: effectiveViewMode,
                                ),
                              const SliverToBoxAdapter(
                                child: SizedBox(height: 110),
                              ),
                            ],
                          ),
                        );
                      },
                      loading: () => const Center(
                        child:
                            CircularProgressIndicator(color: AppTheme.primary),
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

  Widget _buildTopBar(
    BuildContext context, {
    required bool betaFeaturesEnabled,
    required _NotesViewMode effectiveViewMode,
  }) {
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
              if (betaFeaturesEnabled)
                AppIconActionButton(
                  icon: effectiveViewMode == _NotesViewMode.grid
                      ? Icons.view_agenda_outlined
                      : Icons.grid_view_rounded,
                  active: false,
                  onTap: () {
                    setState(() {
                      _viewMode = effectiveViewMode == _NotesViewMode.grid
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
                onSelected: (mode) {
                  if (_sortMode == mode) {
                    return;
                  }
                  setState(() {
                    _sortMode = mode;
                    _resetVisiblePageState();
                  });
                },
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
    final screenPadding =
        responsiveScreenPadding(MediaQuery.sizeOf(context).width);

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
    required Map<int, VisibleNoteRow> visibleRowsById,
    required List<int> sectionNoteIds,
    required _NotesRenderMode renderMode,
    required _NotesViewMode effectiveViewMode,
  }) {
    if (sectionNoteIds.isEmpty) {
      return const <Widget>[];
    }

    if (effectiveViewMode == _NotesViewMode.list) {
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
                final noteId = sectionNoteIds[index];
                return Align(
                  alignment: Alignment.topCenter,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: _notesListGap),
                    child: SizedBox(
                      height: _notesListCardHeight,
                      child: _buildReorderableCard(
                        context: context,
                        noteId: noteId,
                        visibleRowsById: visibleRowsById,
                        sectionNoteIds: sectionNoteIds,
                        renderMode: renderMode,
                        effectiveViewMode: effectiveViewMode,
                        width: listItemWidth,
                      ),
                    ),
                  ),
                );
              },
              childCount: sectionNoteIds.length,
            ),
          ),
        ),
      ];
    }

    final viewportWidth = MediaQuery.sizeOf(context).width;
    final textScaleFactor = MediaQuery.textScalerOf(context).scale(1.0);
    final gridWidth = viewportWidth - screenPadding.horizontal;
    final maxColumns = viewportWidth >= 1200
        ? 4
        : viewportWidth >= 700
            ? 3
            : 2;
    final spacing = viewportWidth >= 700 ? 18.0 : 16.0;
    final targetCardWidth = viewportWidth >= 700 ? 300.0 : 150.0;
    var columnCount = viewportWidth >= 700
        ? ((gridWidth + spacing) / (targetCardWidth + spacing)).floor()
        : maxColumns;
    if (columnCount < 1) {
      columnCount = 1;
    }
    columnCount = columnCount.clamp(1, maxColumns);
    var itemWidth = (gridWidth - ((columnCount - 1) * spacing)) / columnCount;
    if (columnCount > 1 && itemWidth < 150) {
      columnCount = 1;
      itemWidth = gridWidth;
    }
    final gridHeightBoost = textScaleFactor > 1
        ? ((textScaleFactor - 1) * 60).clamp(0, 36).toDouble()
        : 0.0;
    final mainAxisExtent =
        (viewportWidth >= 700 ? 310.0 : 300.0) + gridHeightBoost;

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
              final noteId = sectionNoteIds[index];
              return _buildReorderableCard(
                context: context,
                noteId: noteId,
                visibleRowsById: visibleRowsById,
                sectionNoteIds: sectionNoteIds,
                renderMode: renderMode,
                effectiveViewMode: effectiveViewMode,
                width: itemWidth,
              );
            },
            childCount: sectionNoteIds.length,
          ),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columnCount,
            mainAxisExtent: mainAxisExtent,
            mainAxisSpacing: spacing,
            crossAxisSpacing: spacing,
          ),
        ),
      ),
    ];
  }

  Widget _buildReorderableCard({
    required BuildContext context,
    required int noteId,
    required Map<int, VisibleNoteRow> visibleRowsById,
    required List<int> sectionNoteIds,
    required _NotesRenderMode renderMode,
    required _NotesViewMode effectiveViewMode,
    required double width,
  }) {
    if (_draggingNoteId == null) {
      return _buildNoteCard(
        context: context,
        noteId: noteId,
        initialSnapshot: _NoteCardViewData.fromVisibleRow(
          visibleRowsById[noteId]!,
        ),
        sectionNoteIds: sectionNoteIds,
        renderMode: renderMode,
        effectiveViewMode: effectiveViewMode,
        width: width,
        dragging: false,
      );
    }

    return DragTarget<int>(
      onWillAcceptWithDetails: (details) => details.data != noteId,
      onAcceptWithDetails: (details) {
        _reorderNotes(
          draggedId: details.data,
          targetId: noteId,
          sectionNoteIds: sectionNoteIds,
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
              noteId: noteId,
              initialSnapshot: _NoteCardViewData.fromVisibleRow(
                visibleRowsById[noteId]!,
              ),
              sectionNoteIds: sectionNoteIds,
              renderMode: renderMode,
              effectiveViewMode: effectiveViewMode,
              width: width,
              dragging: _draggingNoteId == noteId,
            ),
          ),
        );
      },
    );
  }

  Widget _buildNoteCard({
    required BuildContext context,
    required int noteId,
    required _NoteCardViewData initialSnapshot,
    required List<int> sectionNoteIds,
    required _NotesRenderMode renderMode,
    required _NotesViewMode effectiveViewMode,
    required double width,
    bool dragging = false,
    bool includeDragHandle = true,
  }) {
    return RepaintBoundary(
      child: _ScopedNoteCard(
        key: ValueKey(noteId),
        noteId: noteId,
        initialSnapshot: initialSnapshot,
        resolveShowOriginal: (note) => _isShowingOriginal(
          noteId: note.id,
          originalText: note.originalText,
          refinedText: note.refinedText,
        ),
        onVersionChanged: (note, showOriginal) => _setShowOriginal(
          note.id,
          showOriginal,
          originalText: note.originalText,
          refinedText: note.refinedText,
        ),
        viewMode: effectiveViewMode == _NotesViewMode.grid
            ? NoteCardViewMode.grid
            : NoteCardViewMode.list,
        gridCompactHeader:
            effectiveViewMode == _NotesViewMode.grid ? width < 170 : null,
        renderMode: renderMode,
        dragging: dragging,
        onBuildReported: () => _recordNoteCardBuild(noteId),
        onTap: (attachments) {
          _unfocusSearch();
          unawaited(
            _withCurrentNote(noteId, (note) async {
              if (!mounted) {
                return;
              }
              _showEditNoteDialog(
                context,
                note,
                attachments,
                showOriginal: _isShowingOriginal(
                  noteId: note.id,
                  originalText: note.originalText,
                  refinedText: note.refinedText,
                ),
              );
            }),
          );
        },
        onLongPressStart: (details, attachments, pendingSuggestionCount) {
          unawaited(
            _withCurrentNote(
              noteId,
              (note) => _showNoteActionsSheet(
                context: context,
                globalPosition: details.globalPosition,
                note: note,
                attachments: attachments,
                pendingSuggestionCount: pendingSuggestionCount,
              ),
            ),
          );
        },
        onPin: () => ref.read(notesRepositoryProvider).togglePin(noteId),
        onCopy: () =>
            unawaited(_withCurrentNote(noteId, (note) => _copyNote(note))),
        onSend: () => unawaited(
          _withCurrentNote(noteId, (note) => _showExportNoteDialog(note)),
        ),
        onDelete: () => unawaited(
          _withCurrentNote(noteId, (note) => _moveNoteToTrash(note)),
        ),
        onReviewAi: () {
          _unfocusSearch();
          unawaited(
            _withCurrentNote(
                noteId, (note) => _showAiReviewSheet(context, note)),
          );
        },
        onAiStatusTap: () {
          _unfocusSearch();
          unawaited(
            _withCurrentNote(
                noteId, (note) => _showAiReviewSheet(context, note)),
          );
        },
        dragHandle: includeDragHandle
            ? _buildDragHandle(
                context: context,
                noteId: noteId,
                initialSnapshot: initialSnapshot,
                sectionNoteIds: sectionNoteIds,
                renderMode: renderMode,
                effectiveViewMode: effectiveViewMode,
                width: width,
              )
            : null,
      ),
    );
  }

  Widget _buildDragHandle({
    required BuildContext context,
    required int noteId,
    required _NoteCardViewData initialSnapshot,
    required List<int> sectionNoteIds,
    required _NotesRenderMode renderMode,
    required _NotesViewMode effectiveViewMode,
    required double width,
  }) {
    return LongPressDraggable<int>(
      data: noteId,
      delay: _noteDragHandleDelay,
      maxSimultaneousDrags: 1,
      dragAnchorStrategy: (_, __, ___) => Offset(width / 2, 12),
      onDragStarted: () => setState(() => _draggingNoteId = noteId),
      onDragCompleted: () => setState(() => _draggingNoteId = null),
      onDraggableCanceled: (_, __) => setState(() => _draggingNoteId = null),
      onDragEnd: (_) => setState(() => _draggingNoteId = null),
      feedback: Material(
        color: Colors.transparent,
        child: SizedBox(
          width: width,
          child: _buildNoteCard(
            context: context,
            noteId: noteId,
            initialSnapshot: initialSnapshot,
            sectionNoteIds: sectionNoteIds,
            renderMode: renderMode,
            effectiveViewMode: effectiveViewMode,
            width: width,
            dragging: true,
            includeDragHandle: false,
          ),
        ),
      ),
      child: Container(
        key: ValueKey('note-drag-handle-$noteId'),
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

  Future<void> _reorderNotes({
    required int draggedId,
    required int targetId,
    required List<int> sectionNoteIds,
  }) async {
    final visibleIds = sectionNoteIds.toList(growable: true);
    final fromIndex = visibleIds.indexOf(draggedId);
    final toIndex = visibleIds.indexOf(targetId);
    if (fromIndex == -1 || toIndex == -1 || fromIndex == toIndex) {
      return;
    }

    final movedId = visibleIds.removeAt(fromIndex);
    visibleIds.insert(toIndex, movedId);

    final allNoteIds = await ref
        .read(notesRepositoryProvider)
        .getActiveSourceOrderIdsForReorder(
          selectedLabel: ref.read(selectedLabelProvider),
        );

    final reorderedIds = <int>[];
    var visibleIndex = 0;
    final sectionNoteIdSet = sectionNoteIds.toSet();
    for (final noteId in allNoteIds) {
      if (sectionNoteIdSet.contains(noteId)) {
        reorderedIds.add(visibleIds[visibleIndex]);
        visibleIndex += 1;
      } else {
        reorderedIds.add(noteId);
      }
    }

    await ref.read(notesRepositoryProvider).replaceManualOrder(reorderedIds);
    if (mounted) {
      setState(() {
        _sortMode = _NotesSortMode.manual;
        _resetVisiblePageState();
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
      handoff.editorOpened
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
    final menuWidth = math
        .min(
          preferredMenuWidth,
          math.max(overlayBox.size.width - (horizontalMargin * 2), 0.0),
        )
        .toDouble();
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
            note.id,
            version == NoteEditorContentVersion.original,
            originalText: note.originalText,
            refinedText: note.refinedText,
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
    required this.noteId,
    required this.initialSnapshot,
    required this.resolveShowOriginal,
    required this.onVersionChanged,
    required this.viewMode,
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
    required this.gridCompactHeader,
    this.dragHandle,
  });

  final int noteId;
  final _NoteCardViewData initialSnapshot;
  final bool Function(_NoteCardViewData note) resolveShowOriginal;
  final void Function(_NoteCardViewData note, bool showOriginal)
      onVersionChanged;
  final NoteCardViewMode viewMode;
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
  final bool? gridCompactHeader;
  final Widget? dragHandle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final liveNote = ref.watch(noteCardViewDataProvider(noteId));
    final note = liveNote ?? initialSnapshot;
    _reportNotesScreenBuild(ref, 'note:${note.id}');
    onBuildReported();
    final attachmentPaths = ref.watch(noteCardAttachmentPathsProvider(note.id));
    final performanceMode = ref.watch(
      noteCardPerformanceModeProvider(
        (
          noteId: note.id,
          aiStatus: note.aiStatus,
          renderMode: renderMode,
        ),
      ),
    );
    final showOriginal = resolveShowOriginal(note);
    int? colorIndex = note.colorIndex;
    if (colorIndex == null && note.tagPreview.isNotEmpty) {
      final labelColorDefaults =
          ref.watch(labelColorDefaultsProvider).asData?.value ??
              const <String, int>{};
      colorIndex = resolveDefaultNoteColorForLabels(
        note.tagPreview,
        colorDefaults: labelColorDefaults,
      );
    }

    List<NoteAttachment> currentAttachments() =>
        ref.read(noteAttachmentsProvider(note.id)).valueOrNull ??
        const <NoteAttachment>[];

    return NoteCard(
      title: note.title,
      content: note.refinedText ?? '',
      originalContent: note.originalText,
      showOriginal: showOriginal,
      onVersionChanged: (value) => onVersionChanged(note, value),
      isPinned: note.isPinned,
      viewMode: viewMode,
      aiStatus: note.aiStatus,
      aiFlowChipSlot: _NoteCardAiFlowChipSlot(
        noteId: note.id,
        aiStatus: note.aiStatus,
        compact: viewMode == NoteCardViewMode.grid,
      ),
      statusBadgeBuilder: (context, compact) => _NoteCardStatusBadgeSlot(
        noteId: note.id,
        compact: compact,
        onReviewAi: onReviewAi,
      ),
      aiStateControlBuilder: (context, config) => _NoteCardAiStateControlSlot(
        noteId: note.id,
        aiStatus: note.aiStatus,
        config: config,
      ),
      performanceMode: performanceMode,
      gridCompactHeader: gridCompactHeader,
      attachmentPaths: attachmentPaths.paths,
      colorIndex: colorIndex,
      isChecklist: note.isChecklist,
      tagPreview: note.tagPreview,
      dragging: dragging,
      onTap: () => onTap(currentAttachments()),
      onLongPressStart: (details) => onLongPressStart(
        details,
        currentAttachments(),
        ref.read(pendingSuggestionCountForVisibleNoteProvider(note.id)),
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

class _NoteCardAiFlowChipSlot extends ConsumerWidget {
  const _NoteCardAiFlowChipSlot({
    required this.noteId,
    required this.aiStatus,
    required this.compact,
  });

  final int noteId;
  final String aiStatus;
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final aiFlowLabel = ref.watch(
      noteAiFlowLabelProvider(
        (
          noteId: noteId,
          aiStatus: aiStatus,
        ),
      ),
    );
    final trimmed = aiFlowLabel?.trim();
    if (trimmed == null || trimmed.isEmpty) {
      return const SizedBox.shrink();
    }
    _reportNotesScreenBuild(ref, 'note-flow:$noteId');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 6),
        NoteCardAiFlowChip(
          label: trimmed,
          compact: compact,
        ),
      ],
    );
  }
}

class _NoteCardStatusBadgeSlot extends ConsumerWidget {
  const _NoteCardStatusBadgeSlot({
    required this.noteId,
    required this.compact,
    required this.onReviewAi,
  });

  final int noteId;
  final bool compact;
  final VoidCallback onReviewAi;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pendingSuggestionCount =
        ref.watch(pendingSuggestionCountForVisibleNoteProvider(noteId));
    _reportNotesScreenBuild(ref, 'note-status:$noteId');
    if (pendingSuggestionCount <= 0) {
      return const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: NoteCardStatusBadge(
            text: '$pendingSuggestionCount',
            icon: Icons.auto_awesome_rounded,
            color: AppTheme.primary,
            onTap: onReviewAi,
            compact: compact,
          ),
        ),
        const SizedBox(height: 4),
      ],
    );
  }
}

class _NoteCardAiStateControlSlot extends ConsumerWidget {
  const _NoteCardAiStateControlSlot({
    required this.noteId,
    required this.aiStatus,
    required this.config,
  });

  final int noteId;
  final String aiStatus;
  final NoteCardAiStateControlConfig config;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final aiIndicatorMode = switch (aiStatus) {
      AiNoteStatus.processing ||
      AiNoteStatus.queued ||
      AiNoteStatus.retrying =>
        ref.watch(
          noteCardAiIndicatorModeProvider(
            (
              noteId: noteId,
              aiStatus: aiStatus,
            ),
          ),
        ),
      _ => NoteCardAiIndicatorMode.idle,
    };
    _reportNotesScreenBuild(ref, 'note-ai:$noteId');
    return NoteCardAiStateControl(
      config: config,
      aiIndicatorMode: aiIndicatorMode,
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

  int get averageBuildMs =>
      frameCount == 0 ? 0 : (_buildMsTotal / frameCount).round();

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
