import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mind_flow/ai/application/ai_cooling_status.dart';
import 'package:mind_flow/ai/application/ai_runtime_control.dart';
import 'package:mind_flow/ai/application/ai_runtime_manager.dart';
import 'package:mind_flow/ai/domain/entities/ai_category.dart';
import 'package:mind_flow/l10n/app_l10n.dart';
import 'package:mind_flow/ai/ai_note_status.dart';
import 'package:mind_flow/ai/application/ai_suggestion_executor.dart';
import 'package:mind_flow/ai/application/ai_chat_service.dart';
import 'package:mind_flow/ai/application/ai_note_processor.dart';
import 'package:mind_flow/database/ai_repository.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/notes_repository.dart';
import 'package:mind_flow/diagnostics/app_diagnostics.dart';
import 'package:mind_flow/diagnostics/ui_performance_diagnostics_flag.dart';
import 'package:mind_flow/theme/app_theme.dart';
import 'package:mind_flow/ui/components/ai_runtime_control_confirmation_dialog.dart';
import 'package:mind_flow/ui/components/app_icon_action_button.dart';
import 'package:mind_flow/ui/components/app_top_notification.dart';
import 'package:mind_flow/ui/components/ai_model_install_prompt.dart';
import 'package:mind_flow/ui/components/glass_card.dart';
import 'package:mind_flow/ui/layout/app_breakpoints.dart';
import 'package:mind_flow/ui/state/ai_note_activity_presentation.dart';
import 'package:mind_flow/ui/state/ai_mode_preferences.dart';
import 'package:mind_flow/ui/state/ai_runtime_action_feedback.dart';
import 'package:mind_flow/ui/state/app_shell_controller.dart';
import 'package:mind_flow/ui/state/ai_runtime_localizations.dart';
import 'package:mind_flow/ui/screens/inbox_screen_performance_probe.dart';
import 'package:mind_flow/ui/screens/notes_screen_performance_probe.dart';
import 'package:mind_flow/ui/widgets/ai_chat_sheet.dart';
import 'package:mind_flow/ui/widgets/ai_note_review_sheet.dart';
import 'package:mind_flow/ui/widgets/slow_pulse_indicator.dart';

final pendingSuggestionsProvider =
    StreamProvider.autoDispose<List<AiSuggestionEntry>>((ref) {
  return ref.watch(aiRepositoryProvider).watchPendingSuggestions();
});

final pendingSuggestionCountProvider = StreamProvider.autoDispose<int>((ref) {
  return ref.watch(aiRepositoryProvider).watchPendingSuggestionCount();
});

final inboxPendingSuggestionNoteIdsProvider =
    Provider.autoDispose<Set<int>>((ref) {
  return ref.watch(
    pendingSuggestionsProvider.select(
      (value) => value.maybeWhen(
        data: (suggestions) =>
            suggestions.map((item) => item.sourceNoteId).toSet(),
        orElse: () => const <int>{},
      ),
    ),
  );
});

final inboxPendingNotesByIdProvider =
    StreamProvider.autoDispose<Map<int, Note>>((ref) {
  final noteIds = ref.watch(inboxPendingSuggestionNoteIdsProvider);
  if (noteIds.isEmpty) {
    return Stream.value(const <int, Note>{});
  }
  return ref.watch(notesRepositoryProvider).watchNotesByIds(noteIds).map(
        (notes) => {for (final note in notes) note.id: note},
      );
});

final inboxActivitySourceNotesProvider =
    StreamProvider.autoDispose<List<Note>>((ref) {
  return ref.watch(notesRepositoryProvider).watchInboxActivityNotes();
});

final inboxPendingSuggestionSectionsProvider =
    Provider.autoDispose<AsyncValue<List<_PendingSuggestionSection>>>((ref) {
  final suggestionsAsync = ref.watch(pendingSuggestionsProvider);
  final notesAsync = ref.watch(inboxPendingNotesByIdProvider);
  return suggestionsAsync.when(
    data: (suggestions) => notesAsync.when(
      data: (notesById) => AsyncValue.data(
        _buildPendingSuggestionSections(
          suggestions,
          notesById,
        ),
      ),
      loading: () => const AsyncValue.loading(),
      error: AsyncValue.error,
    ),
    loading: () => const AsyncValue.loading(),
    error: AsyncValue.error,
  );
});

final inboxPendingSuggestionItemsProvider =
    Provider.autoDispose<AsyncValue<List<_PendingSuggestionListItem>>>((ref) {
  final sectionsAsync = ref.watch(inboxPendingSuggestionSectionsProvider);
  return sectionsAsync.whenData(_flattenPendingSuggestionSections);
});

final inboxActivityNotesProvider =
    Provider.autoDispose<AsyncValue<List<Note>>>((
  ref,
) {
  final notesAsync = ref.watch(inboxActivitySourceNotesProvider);
  final pendingNoteIds = ref.watch(inboxPendingSuggestionNoteIdsProvider);
  return notesAsync.when(
    data: (notes) {
      final activity = notes
          .where(
            (note) =>
                _isInboxActivityStatus(note.aiStatus) &&
                !pendingNoteIds.contains(note.id),
          )
          .toList(growable: false)
        ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
      return AsyncValue.data(activity);
    },
    loading: () => const AsyncValue.loading(),
    error: AsyncValue.error,
  );
});

final inboxRetryableActivityCountProvider =
    Provider.autoDispose<AsyncValue<int>>((ref) {
  final activityAsync = ref.watch(inboxActivityNotesProvider);
  return activityAsync.whenData(
    (notes) => notes
        .where(
          (note) =>
              note.aiStatus == AiNoteStatus.failed ||
              note.aiStatus == AiNoteStatus.retrying,
        )
        .length,
  );
});

typedef CreateAiChatConversation = Future<int> Function();
typedef AiChatSheetBuilder = Widget Function(
  int conversationId, {
  bool readOnly,
  String? readOnlyMessage,
});

final createAiChatConversationProvider = Provider<CreateAiChatConversation>((
  ref,
) {
  return ref.watch(aiChatServiceProvider).createConversation;
});

final aiChatSheetBuilderProvider = Provider<AiChatSheetBuilder>((ref) {
  return (
    conversationId, {
    bool readOnly = false,
    String? readOnlyMessage,
  }) =>
      AiChatSheet(
        initialConversationId: conversationId,
        readOnly: readOnly,
        readOnlyMessage: readOnlyMessage,
      );
});

class InboxScreen extends ConsumerStatefulWidget {
  const InboxScreen({super.key, this.initialNoteId, this.initialNoteRevision});

  final int? initialNoteId;
  final int? initialNoteRevision;

  @override
  ConsumerState<InboxScreen> createState() => _InboxScreenState();
}

class _InboxScreenState extends ConsumerState<InboxScreen> {
  static const Duration _scrollDiagnosticsWindow = Duration(seconds: 3);

  final Set<int> _busySuggestionIds = <int>{};
  bool _handledInitialReview = false;
  DateTime? _scrollDiagnosticsStartedAt;
  int _screenBuildCount = 0;
  int _activityCardBuildCount = 0;
  int _suggestionRowBuildCount = 0;
  int _scrollUpdateCount = 0;
  double _scrollDistancePx = 0;
  double _maxScrollDeltaPx = 0;
  String _lastScrollDirection = 'idle';
  final InboxFrameStats _scrollFrameStats = InboxFrameStats();
  late final NotesFrameSampler _frameSampler;
  late final bool _diagnosticsEnabled;

  @override
  void initState() {
    super.initState();
    _diagnosticsEnabled = ref.read(uiPerformanceDiagnosticsEnabledProvider);
    _frameSampler = ref.read(inboxFrameSamplerProvider);
    if (_diagnosticsEnabled) {
      _frameSampler.addListener(_handleFrameSamples);
    }
  }

  @override
  void dispose() {
    if (_diagnosticsEnabled) {
      _frameSampler.removeListener(_handleFrameSamples);
    }
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant InboxScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialNoteId != widget.initialNoteId ||
        oldWidget.initialNoteRevision != widget.initialNoteRevision) {
      _handledInitialReview = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    _recordScreenBuild();
    ref.listen<AsyncValue<Map<int, Note>>>(inboxPendingNotesByIdProvider, (
      previous,
      next,
    ) {
      final notesById = next.valueOrNull;
      if (notesById != null && mounted) {
        _maybeOpenInitialReview(context, notesById);
      }
    });

    return Scaffold(
      body: SafeArea(
        child: NotificationListener<ScrollNotification>(
          onNotification: _handleScrollNotification,
          child: CustomScrollView(
            slivers: [
              _InboxHeroSliver(
                onRuntimeAction: (action) =>
                    _handleRuntimeControlAction(context, ref, action),
              ),
              const _InboxQueuePanelSliver(),
              _InboxContentSlivers(
                busySuggestionIds: _busySuggestionIds,
                onOpenReview: (note, {noteRevisionOverride}) =>
                    _openReviewSheet(
                  context,
                  ref,
                  note,
                  noteRevisionOverride: noteRevisionOverride,
                ),
                onRetry: (note) => _retryNoteAi(context, ref, note),
                onDismiss: (note) => _dismissNoteAiFailure(context, ref, note),
                onConfirmSuggestion: (suggestion) =>
                    _confirmSuggestion(context, ref, suggestion),
                onRejectSuggestion: (suggestion) =>
                    _rejectSuggestion(context, ref, suggestion),
                onActivityBuildReported: _recordActivityCardBuild,
                onSuggestionBuildReported: _recordSuggestionRowBuild,
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 100)),
            ],
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton(
        heroTag: 'inbox-chat-fab',
        onPressed: () => _openChatSheet(context, ref),
        shape: const CircleBorder(),
        child: const Icon(Icons.chat_bubble_rounded, size: 28),
      ),
    );
  }

  void _recordScreenBuild() {
    if (_scrollDiagnosticsStartedAt == null) {
      return;
    }
    _screenBuildCount += 1;
  }

  void _recordActivityCardBuild() {
    if (_scrollDiagnosticsStartedAt == null) {
      return;
    }
    _activityCardBuildCount += 1;
  }

  void _recordSuggestionRowBuild() {
    if (_scrollDiagnosticsStartedAt == null) {
      return;
    }
    _suggestionRowBuildCount += 1;
  }

  bool _handleScrollNotification(ScrollNotification notification) {
    if (!_diagnosticsEnabled) {
      return false;
    }
    if (notification.depth != 0) {
      return false;
    }

    if (notification is ScrollStartNotification) {
      _scrollDiagnosticsStartedAt ??= DateTime.now();
      _lastScrollDirection = 'start';
      return false;
    }

    if (notification is UserScrollNotification) {
      _lastScrollDirection = notification.direction.name;
      return false;
    }

    if (notification is ScrollUpdateNotification) {
      _scrollDiagnosticsStartedAt ??= DateTime.now();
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
      _flushScrollDiagnostics(
        reason: 'scroll_end',
        force: true,
      );
      return false;
    }

    return false;
  }

  void _handleFrameSamples(List<NotesFrameSample> samples) {
    if (!_diagnosticsEnabled) {
      return;
    }
    if (_scrollDiagnosticsStartedAt == null || samples.isEmpty) {
      return;
    }
    _scrollFrameStats.addAll(samples);
  }

  void _flushScrollDiagnostics({
    required String reason,
    bool force = false,
  }) {
    if (!_diagnosticsEnabled) {
      return;
    }
    final startedAt = _scrollDiagnosticsStartedAt;
    if (startedAt == null) {
      return;
    }
    final now = DateTime.now();
    final elapsed = now.difference(startedAt);
    if (!force && elapsed < _scrollDiagnosticsWindow) {
      return;
    }

    final queueStatus = ref.read(aiNoteQueueStatusProvider).valueOrNull;
    final coolingStatus = ref.read(aiCoolingStatusProvider);
    final runtimeControlStatus =
        ref.read(aiRuntimeControlStatusProvider).valueOrNull ??
            const AiRuntimeControlStatus(
              residency: AiRuntimeResidency.unloaded,
              backgroundQueuePaused: false,
            );
    final activeAiNotes =
        ref.read(inboxActivityNotesProvider).valueOrNull ?? const <Note>[];
    final pendingSections =
        ref.read(inboxPendingSuggestionSectionsProvider).valueOrNull ??
            const <_PendingSuggestionSection>[];
    final pendingSuggestionCount =
        ref.read(pendingSuggestionCountProvider).valueOrNull ?? 0;
    final mediaQuery = MediaQuery.maybeOf(context);

    unawaited(
      ref.read(appDiagnosticsServiceProvider).logEvent(
        scope: 'ui.inbox',
        event: 'scroll_performance_window',
        data: <String, Object?>{
          'reason': reason,
          'windowMs': elapsed.inMilliseconds,
          'scrollUpdateCount': _scrollUpdateCount,
          'scrollDistancePx': _scrollDistancePx.round(),
          'maxScrollDeltaPx': _maxScrollDeltaPx.round(),
          'scrollDirection': _lastScrollDirection,
          'screenBuilds': _screenBuildCount,
          'activityCardBuilds': _activityCardBuildCount,
          'suggestionRowBuilds': _suggestionRowBuildCount,
          'visibleActivityNotes': activeAiNotes.length,
          'pendingSuggestionGroups': pendingSections.length,
          'pendingSuggestions': pendingSuggestionCount,
          'queueDepth':
              (queueStatus?.queuedCount ?? 0) + (queueStatus?.activeCount ?? 0),
          'activeStage': queueStatus?.activeStage,
          'activeElapsedMs': queueStatus?.activeElapsedMs,
          'runtimeResidency': runtimeControlStatus.residency.name,
          'runtimeQueuePaused': runtimeControlStatus.backgroundQueuePaused,
          'coolingKind': coolingStatus.kind.name,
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
    _screenBuildCount = 0;
    _activityCardBuildCount = 0;
    _suggestionRowBuildCount = 0;
    _scrollUpdateCount = 0;
    _scrollDistancePx = 0;
    _maxScrollDeltaPx = 0;
    _lastScrollDirection = 'idle';
    _scrollFrameStats.reset();
  }

  Future<void> _confirmSuggestion(
    BuildContext context,
    WidgetRef ref,
    AiSuggestionEntry suggestion,
  ) async {
    if (_busySuggestionIds.contains(suggestion.id)) {
      return;
    }
    setState(() => _busySuggestionIds.add(suggestion.id));
    try {
      final result = await ref
          .read(aiSuggestionExecutorProvider)
          .applySuggestion(suggestion);
      if (!context.mounted) return;
      AppTopNotification.show(
        context,
        message: result.message,
        tone: result.applied
            ? AppTopNotificationTone.success
            : AppTopNotificationTone.warning,
      );
    } finally {
      if (mounted) {
        setState(() => _busySuggestionIds.remove(suggestion.id));
      } else {
        _busySuggestionIds.remove(suggestion.id);
      }
    }
  }

  Future<void> _rejectSuggestion(
    BuildContext context,
    WidgetRef ref,
    AiSuggestionEntry suggestion,
  ) async {
    await ref.read(aiRepositoryProvider).trashSuggestions([suggestion.id]);
    if (!context.mounted) return;
    AppTopNotification.show(
      context,
      message: localizedText(
        context,
        en: 'Suggestion moved to Trash.',
        ar: 'تم نقل الاقتراح إلى سلة المهملات.',
        de: 'Vorschlag in den Papierkorb verschoben.',
        ru: 'Предложение перемещено в корзину.',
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
        ref.read(aiRepositoryProvider).restoreTrashedSuggestion(suggestion.id);
      },
    );
  }

  Future<void> _retryNoteAi(
    BuildContext context,
    WidgetRef ref,
    Note note,
  ) async {
    unawaited(
      ref.read(appDiagnosticsServiceProvider).logEvent(
        scope: 'ui.inbox',
        event: 'retry_note_ai',
        data: <String, Object?>{
          'noteId': note.id,
          'noteRevision': note.aiRevision,
          'titleChars': note.title.length,
        },
      ),
    );
    await ref.read(queueNoteAiProvider)(note.id);
    if (!context.mounted) return;
    AppTopNotification.show(
      context,
      message: 'AI retry queued for "${note.title}"',
      tone: AppTopNotificationTone.info,
    );
  }

  Future<void> _dismissNoteAiFailure(
    BuildContext context,
    WidgetRef ref,
    Note note,
  ) async {
    unawaited(
      ref.read(appDiagnosticsServiceProvider).logEvent(
        scope: 'ui.inbox',
        event: 'dismiss_note_ai_failure',
        data: <String, Object?>{
          'noteId': note.id,
          'noteRevision': note.aiRevision,
          'titleChars': note.title.length,
        },
      ),
    );
    await ref.read(dismissNoteActivityProvider)(
      noteId: note.id,
      expectedRevision: note.aiRevision,
    );
    if (!context.mounted) return;
    AppTopNotification.show(
      context,
      message: 'Dismissed AI activity for "${note.title}"',
      tone: AppTopNotificationTone.info,
    );
  }

  Future<void> _openReviewSheet(
    BuildContext context,
    WidgetRef ref,
    Note note, {
    int? noteRevisionOverride,
  }) {
    unawaited(
      ref.read(appDiagnosticsServiceProvider).logEvent(
        scope: 'ui.inbox',
        event: 'open_ai_review',
        data: <String, Object?>{
          'noteId': note.id,
          'noteRevision': noteRevisionOverride ?? note.aiRevision,
          'titleChars': note.title.length,
        },
      ),
    );
    return showModalBottomSheet<void>(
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
          noteRevisionOverride: noteRevisionOverride,
          scrollController: scrollController,
        ),
      ),
    );
  }

  Future<void> _openChatSheet(BuildContext context, WidgetRef ref) async {
    final aiWorkAllowed = ref.read(aiWorkAllowedProvider);
    if (!aiWorkAllowed) {
      final rememberedConversationId =
          ref.read(lastActiveChatConversationIdProvider);
      final conversations = ref.read(chatConversationsProvider).valueOrNull ??
          const <AiChatConversation>[];
      final fallbackConversationId =
          conversations.isEmpty ? null : conversations.first.id;
      final conversationId = rememberedConversationId ?? fallbackConversationId;
      if (conversationId == null) {
        AppTopNotification.show(
          context,
          message: localizedText(
            context,
            en: 'Local AI is disabled. Enable it in Settings to start a new chat.',
            ar: 'الذكاء المحلي متوقف. فعّله من الإعدادات لبدء محادثة جديدة.',
            de: 'Lokale KI ist ausgeschaltet. Aktiviere sie in den Einstellungen, um einen neuen Chat zu starten.',
            ru: 'Локальный ИИ выключен. Включите его в настройках, чтобы начать новый чат.',
          ),
          tone: AppTopNotificationTone.warning,
        );
        return;
      }
      ref.read(aiChatSheetOpenProvider.notifier).state = true;
      await showModalBottomSheet<void>(
        context: context,
        useRootNavigator: true,
        isScrollControlled: true,
        backgroundColor: AppTheme.sheetSurfaceColor(context),
        shape: AppTheme.bottomSheetShape(),
        builder: (context) => FractionallySizedBox(
          heightFactor: 0.92,
          child: ref.read(aiChatSheetBuilderProvider)(
            conversationId,
            readOnly: true,
            readOnlyMessage: localizedText(
              context,
              en: 'Local AI is off. Existing chat history stays readable here.',
              ar: 'الذكاء المحلي متوقف. يبقى سجل المحادثة الحالي قابلاً للقراءة هنا.',
              de: 'Lokale KI ist aus. Der bestehende Chatverlauf bleibt hier lesbar.',
              ru: 'Локальный ИИ выключен. Существующая история чата остаётся доступной для чтения.',
            ),
          ),
        ),
      );
      ref.read(aiChatSheetOpenProvider.notifier).state = false;
      return;
    }
    final modelReady = await promptForAiModelInstallIfNeeded(
      context,
      ref,
      source: 'chat_open',
    );
    if (!modelReady || !context.mounted) {
      return;
    }
    final rememberedConversationId = ref.read(
      lastActiveChatConversationIdProvider,
    );
    final conversationId = rememberedConversationId ??
        await ref.read(createAiChatConversationProvider)();
    if (rememberedConversationId == null) {
      ref.read(lastActiveChatConversationIdProvider.notifier).state =
          conversationId;
    }
    if (!context.mounted) return;

    ref.read(aiChatSheetOpenProvider.notifier).state = true;
    await showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: AppTheme.sheetSurfaceColor(context),
      shape: AppTheme.bottomSheetShape(),
      builder: (context) => FractionallySizedBox(
        heightFactor: 0.92,
        child: ref.read(aiChatSheetBuilderProvider)(conversationId),
      ),
    );
    ref.read(aiChatSheetOpenProvider.notifier).state = false;
  }

  void _maybeOpenInitialReview(BuildContext context, Map<int, Note> notesById) {
    if (_handledInitialReview || widget.initialNoteId == null) {
      return;
    }
    final note = notesById[widget.initialNoteId!];
    _handledInitialReview = true;
    if (note == null) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      _openReviewSheet(
        context,
        ref,
        note,
        noteRevisionOverride: widget.initialNoteRevision,
      );
    });
  }

  Future<void> _handleRuntimeControlAction(
    BuildContext context,
    WidgetRef ref,
    AiRuntimeControlAction action,
  ) async {
    final confirmed = await showAiRuntimeControlConfirmationDialog(
      context,
      action,
    );
    if (!confirmed || !context.mounted) {
      return;
    }
    await runAiRuntimeControlActionWithFeedback(context, ref, action);
  }
}

class _InboxHeroSliver extends ConsumerWidget {
  const _InboxHeroSliver({required this.onRuntimeAction});

  final Future<void> Function(AiRuntimeControlAction action) onRuntimeAction;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = appL10n(context);
    final width = MediaQuery.sizeOf(context).width;
    final horizontalInset = responsiveHorizontalInset(width);
    final pendingSuggestionCount =
        ref.watch(pendingSuggestionCountProvider).valueOrNull ?? 0;
    final queueStatus = ref.watch(aiNoteQueueStatusProvider).valueOrNull;
    final coolingStatus = ref.watch(aiCoolingStatusProvider);
    final workStatus = ref.watch(aiRuntimeWorkStatusProvider).valueOrNull;
    final runtimeControlStatus =
        ref.watch(aiRuntimeControlStatusProvider).valueOrNull ??
            const AiRuntimeControlStatus(
              residency: AiRuntimeResidency.unloaded,
              backgroundQueuePaused: false,
            );
    final retryableAiNotes =
        ref.watch(inboxRetryableActivityCountProvider).valueOrNull ?? 0;
    final runtimeControlPresentation = deriveAiRuntimeControlPresentation(
      controlStatus: runtimeControlStatus,
      coolingStatus: coolingStatus,
      queueStatus: queueStatus,
      workStatus: workStatus,
    );
    final runtimeActive = runtimeControlPresentation.statusKind !=
        AiRuntimeControlStatusKind.unloaded;
    final runtimeBadgeLabel = runtimeActive
        ? coolingStatus.isVisible &&
                coolingStatus.kind != AiCoolingStatusKind.quickBreak
            ? l10n.aiInboxActiveWithStatus(
                localizedAiCoolingLabel(context, coolingStatus),
              )
            : l10n.aiInboxActiveLabel
        : l10n.aiInboxInactiveLabel;

    final heroBadges = Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        _HeaderBadge(
          icon: Icons.auto_awesome,
          label: '$pendingSuggestionCount ${l10n.aiInboxPendingLabel}',
          color: AppTheme.primary,
        ),
        _HeaderBadge(
          icon: runtimeActive
              ? Icons.hourglass_top_rounded
              : Icons.pause_circle_outline_rounded,
          label: runtimeBadgeLabel,
          color: _aiActiveBadgeColor(context),
        ),
        if ((queueStatus?.queuedCount ?? 0) > 0 ||
            (queueStatus?.activeCount ?? 0) > 0)
          _HeaderBadge(
            icon: Icons.queue_rounded,
            label: _queueHeaderLabel(queueStatus),
            color: _aiActiveBadgeColor(context),
          ),
        if (retryableAiNotes > 0)
          _HeaderBadge(
            icon: Icons.error_outline_rounded,
            label: '$retryableAiNotes ${l10n.aiInboxRetryableLabel}',
            color: Colors.redAccent,
          ),
      ],
    );

    return SliverToBoxAdapter(
      child: Padding(
        padding: EdgeInsets.all(horizontalInset),
        child: GlassCard(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final compactHeader = constraints.maxWidth < 360;
              final runtimeControl = runtimeControlPresentation.hasAction
                  ? _InboxRuntimeControl(
                      presentation: runtimeControlPresentation,
                      coolingStatus: coolingStatus,
                      onPressed: () =>
                          onRuntimeAction(runtimeControlPresentation.action),
                    )
                  : null;
              final availableTitleWidth = constraints.maxWidth -
                  36 -
                  10 -
                  50 -
                  (runtimeControl == null ? 0 : 34);
              const menuButton = AppIconActionButton(
                key: ValueKey('inbox-settings-menu'),
                icon: Icons.menu_rounded,
                onTap: openAppShellSettingsPanel,
                surface: false,
                size: 36,
                iconSize: 30,
                borderRadius: 14,
              );
              if (compactHeader) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: _InboxHeroSummary(
                            maxTitleWidth: availableTitleWidth
                                .clamp(120.0, constraints.maxWidth)
                                .toDouble(),
                            titleTrailing: runtimeControl,
                            badges: heroBadges,
                          ),
                        ),
                        const SizedBox(width: 10),
                        menuButton,
                      ],
                    ),
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _InboxHeroSummary(
                      maxTitleWidth: availableTitleWidth
                          .clamp(120.0, constraints.maxWidth)
                          .toDouble(),
                      titleTrailing: runtimeControl,
                      badges: heroBadges,
                    ),
                  ),
                  const SizedBox(width: 10),
                  menuButton,
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _InboxHeroSummary extends StatelessWidget {
  const _InboxHeroSummary({
    required this.badges,
    required this.maxTitleWidth,
    this.titleTrailing,
  });

  final Widget badges;
  final double maxTitleWidth;
  final Widget? titleTrailing;

  @override
  Widget build(BuildContext context) {
    final l10n = appL10n(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxTitleWidth),
              child: Text(
                l10n.aiInboxTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.bold,
                  letterSpacing: -0.5,
                ),
              ),
            ),
            if (titleTrailing != null) ...[
              const SizedBox(width: 4),
              Transform.translate(
                offset: const Offset(0, 1),
                child: SizedBox(
                  width: 34,
                  height: 34,
                  child: Center(child: titleTrailing!),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 14),
        badges,
      ],
    );
  }
}

class _InboxQueuePanelSliver extends ConsumerWidget {
  const _InboxQueuePanelSliver();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final queueStatus = ref.watch(aiNoteQueueStatusProvider).valueOrNull;
    final coolingStatus = ref.watch(aiCoolingStatusProvider);
    final runtimeControlStatus =
        ref.watch(aiRuntimeControlStatusProvider).valueOrNull ??
            const AiRuntimeControlStatus(
              residency: AiRuntimeResidency.unloaded,
              backgroundQueuePaused: false,
            );
    final workStatus = ref.watch(aiRuntimeWorkStatusProvider).valueOrNull;
    final retryableAiNotes =
        ref.watch(inboxRetryableActivityCountProvider).valueOrNull ?? 0;
    final runtimeControlPresentation = deriveAiRuntimeControlPresentation(
      controlStatus: runtimeControlStatus,
      coolingStatus: coolingStatus,
      queueStatus: queueStatus,
      workStatus: workStatus,
    );
    final runtimeActive = runtimeControlPresentation.statusKind !=
        AiRuntimeControlStatusKind.unloaded;
    final hasPendingRuntimeWork = (queueStatus?.activeCount ?? 0) > 0 ||
        (queueStatus?.queuedCount ?? 0) > 0;
    final width = MediaQuery.sizeOf(context).width;
    final horizontalInset = responsiveHorizontalInset(width);

    if ((queueStatus?.queuedCount ?? 0) <= 0 &&
        (queueStatus?.activeCount ?? 0) <= 0 &&
        retryableAiNotes <= 0) {
      return const SliverToBoxAdapter(child: SizedBox.shrink());
    }

    return SliverToBoxAdapter(
      child: Padding(
        padding: EdgeInsets.fromLTRB(horizontalInset, 14, horizontalInset, 0),
        child: _AiQueueStatusPanel(
          queueStatus: queueStatus,
          failedCount: retryableAiNotes,
          coolingStatus: coolingStatus,
          showLoadReminder: !runtimeActive && hasPendingRuntimeWork,
        ),
      ),
    );
  }
}

class _InboxContentSlivers extends ConsumerWidget {
  const _InboxContentSlivers({
    required this.busySuggestionIds,
    required this.onOpenReview,
    required this.onRetry,
    required this.onDismiss,
    required this.onConfirmSuggestion,
    required this.onRejectSuggestion,
    this.onActivityBuildReported,
    this.onSuggestionBuildReported,
  });

  final Set<int> busySuggestionIds;
  final Future<void> Function(Note note, {int? noteRevisionOverride})
      onOpenReview;
  final Future<void> Function(Note note) onRetry;
  final Future<void> Function(Note note) onDismiss;
  final Future<void> Function(AiSuggestionEntry suggestion) onConfirmSuggestion;
  final Future<void> Function(AiSuggestionEntry suggestion) onRejectSuggestion;
  final VoidCallback? onActivityBuildReported;
  final VoidCallback? onSuggestionBuildReported;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activityAsync = ref.watch(inboxActivityNotesProvider);
    final pendingSectionsAsync =
        ref.watch(inboxPendingSuggestionSectionsProvider);
    final pendingItemsAsync = ref.watch(inboxPendingSuggestionItemsProvider);
    final width = MediaQuery.sizeOf(context).width;
    final horizontalInset = responsiveHorizontalInset(width);
    final l10n = appL10n(context);

    final activeAiNotes = activityAsync.valueOrNull;
    final pendingSections = pendingSectionsAsync.valueOrNull;
    final pendingSuggestionItems = pendingItemsAsync.valueOrNull;

    if ((activeAiNotes == null ||
            pendingSections == null ||
            pendingSuggestionItems == null) &&
        (activityAsync.isLoading ||
            pendingSectionsAsync.isLoading ||
            pendingItemsAsync.isLoading)) {
      return const SliverFillRemaining(
        hasScrollBody: false,
        child: Center(
          child: CircularProgressIndicator(color: AppTheme.primary),
        ),
      );
    }

    if (activityAsync.hasError) {
      return SliverFillRemaining(
        hasScrollBody: false,
        child: Center(child: Text('Error: ${activityAsync.error}')),
      );
    }
    if (pendingSectionsAsync.hasError) {
      return SliverFillRemaining(
        hasScrollBody: false,
        child: Center(child: Text('Error: ${pendingSectionsAsync.error}')),
      );
    }
    if (pendingItemsAsync.hasError) {
      return SliverFillRemaining(
        hasScrollBody: false,
        child: Center(child: Text('Error: ${pendingItemsAsync.error}')),
      );
    }

    final activityNotes = activeAiNotes ?? const <Note>[];
    final pendingSectionsValue =
        pendingSections ?? const <_PendingSuggestionSection>[];
    final pendingItemsValue =
        pendingSuggestionItems ?? const <_PendingSuggestionListItem>[];

    if (activityNotes.isEmpty && pendingSectionsValue.isEmpty) {
      return SliverFillRemaining(
        hasScrollBody: false,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(48),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.inbox_outlined,
                  size: 64,
                  color: Theme.of(
                    context,
                  ).colorScheme.onSurface.withValues(alpha: 0.24),
                ),
                const SizedBox(height: 16),
                Text(
                  l10n.aiInboxAllClearTitle,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        color: Theme.of(
                          context,
                        ).colorScheme.onSurface.withValues(alpha: 0.4),
                      ),
                ),
                const SizedBox(height: 8),
                Text(
                  l10n.aiInboxAllClearSubtitle,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Theme.of(
                      context,
                    ).colorScheme.onSurface.withValues(alpha: 0.36),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return SliverMainAxisGroup(
      slivers: [
        if (activityNotes.isNotEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding:
                  EdgeInsets.fromLTRB(horizontalInset, 22, horizontalInset, 0),
              child: _InboxSectionHeader(
                icon: Icons.hourglass_top_rounded,
                title: l10n.aiInboxSectionActivityTitle,
              ),
            ),
          ),
        if (activityNotes.isNotEmpty)
          SliverPadding(
            padding:
                EdgeInsets.fromLTRB(horizontalInset, 14, horizontalInset, 8),
            sliver: SliverList(
              delegate: SliverChildBuilderDelegate((context, index) {
                final note = activityNotes[index];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: _AiActivityCard(
                    note: note,
                    onOpenStatus: () => onOpenReview(note),
                    onBuildReported: onActivityBuildReported,
                    onRetry: note.aiStatus == AiNoteStatus.failed
                        ? () => onRetry(note)
                        : null,
                    onDismiss: note.aiStatus == AiNoteStatus.failed
                        ? () => onDismiss(note)
                        : null,
                  ),
                );
              }, childCount: activityNotes.length),
            ),
          ),
        if (pendingSectionsValue.isNotEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding:
                  EdgeInsets.fromLTRB(horizontalInset, 10, horizontalInset, 0),
              child: _InboxSectionHeader(
                icon: Icons.pending_actions_rounded,
                title: l10n.aiInboxSectionPendingTitle,
              ),
            ),
          ),
        if (pendingItemsValue.isNotEmpty)
          SliverPadding(
            padding: EdgeInsets.all(horizontalInset),
            sliver: SliverList(
              delegate: SliverChildBuilderDelegate((context, index) {
                final item = pendingItemsValue[index];
                if (item is _PendingSuggestionHeaderItem) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _PendingSuggestionHeaderCard(
                      key: ValueKey('inbox-pending-header-${item.noteId}'),
                      noteId: item.noteId,
                      note: item.note,
                      suggestionCount: item.suggestionCount,
                      onOpenReview: item.note == null
                          ? null
                          : () => onOpenReview(item.note!),
                    ),
                  );
                }

                final entryItem = item as _PendingSuggestionEntryItem;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: GlassCard(
                    key: ValueKey(
                        'inbox-pending-card-${entryItem.suggestion.id}'),
                    padding: const EdgeInsets.all(14),
                    child: _SuggestionRow(
                      suggestion: entryItem.suggestion,
                      isBusy: busySuggestionIds.contains(
                        entryItem.suggestion.id,
                      ),
                      onConfirm: () =>
                          onConfirmSuggestion(entryItem.suggestion),
                      onReject: () => onRejectSuggestion(entryItem.suggestion),
                      onBuildReported: onSuggestionBuildReported,
                    ),
                  ),
                );
              }, childCount: pendingItemsValue.length),
            ),
          ),
      ],
    );
  }
}

Color _aiActiveBadgeColor(BuildContext context) {
  return AppTheme.isDark(context) ? Colors.cyanAccent : const Color(0xFF007C89);
}

bool _isInboxActivityStatus(String status) {
  return status == AiNoteStatus.queued ||
      status == AiNoteStatus.processing ||
      status == AiNoteStatus.retrying ||
      status == AiNoteStatus.failed;
}

String _queueHeaderLabel(AiNoteQueueStatus? status) {
  final activeCount = status?.activeCount ?? 0;
  final queuedCount = status?.queuedCount ?? 0;
  final stage = _queueStageLabel(status?.activeStage);
  if (activeCount > 0 && stage.isNotEmpty) {
    return '$stage, queued $queuedCount';
  }
  if (activeCount > 0) {
    return 'Processing $activeCount, queued $queuedCount';
  }
  return 'Queued $queuedCount';
}

String _queueStageLabel(String? stage) {
  final normalized = stage?.trim();
  if (normalized == null || normalized.isEmpty) {
    return '';
  }
  return normalized
      .split('_')
      .where((part) => part.isNotEmpty)
      .map((part) => '${part[0].toUpperCase()}${part.substring(1)}')
      .join(' ');
}

List<_PendingSuggestionSection> _buildPendingSuggestionSections(
  List<AiSuggestionEntry> suggestions,
  Map<int, Note> notesById,
) {
  final grouped = <int, List<AiSuggestionEntry>>{};
  for (final suggestion in suggestions) {
    grouped.putIfAbsent(suggestion.sourceNoteId, () => []).add(suggestion);
  }
  return grouped.entries
      .map(
        (entry) => _PendingSuggestionSection(
          noteId: entry.key,
          note: notesById[entry.key],
          suggestions: entry.value,
        ),
      )
      .toList(growable: false);
}

List<_PendingSuggestionListItem> _flattenPendingSuggestionSections(
  List<_PendingSuggestionSection> sections,
) {
  return [
    for (final section in sections) ...[
      _PendingSuggestionHeaderItem(
        noteId: section.noteId,
        note: section.note,
        suggestionCount: section.suggestions.length,
      ),
      for (final suggestion in section.suggestions)
        _PendingSuggestionEntryItem(suggestion: suggestion),
    ],
  ];
}

class _PendingSuggestionSection {
  const _PendingSuggestionSection({
    required this.noteId,
    required this.note,
    required this.suggestions,
  });

  final int noteId;
  final Note? note;
  final List<AiSuggestionEntry> suggestions;
}

sealed class _PendingSuggestionListItem {
  const _PendingSuggestionListItem();
}

class _PendingSuggestionHeaderItem extends _PendingSuggestionListItem {
  const _PendingSuggestionHeaderItem({
    required this.noteId,
    required this.note,
    required this.suggestionCount,
  });

  final int noteId;
  final Note? note;
  final int suggestionCount;
}

class _PendingSuggestionEntryItem extends _PendingSuggestionListItem {
  const _PendingSuggestionEntryItem({required this.suggestion});

  final AiSuggestionEntry suggestion;
}

class _AiQueueStatusPanel extends StatelessWidget {
  const _AiQueueStatusPanel({
    required this.queueStatus,
    required this.failedCount,
    required this.coolingStatus,
    required this.showLoadReminder,
  });

  final AiNoteQueueStatus? queueStatus;
  final int failedCount;
  final AiCoolingStatus coolingStatus;
  final bool showLoadReminder;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final processing = queueStatus?.activeCount ?? 0;
    final queued = queueStatus?.queuedCount ?? 0;
    final maxQueued = queueStatus?.maxQueuedCount ?? 0;
    final activeNoteId = queueStatus?.activeNoteId;
    final activeStage = _queueStageLabel(queueStatus?.activeStage);
    final statusText = [
      '$processing active',
      '$queued queued${maxQueued > 0 ? '/$maxQueued' : ''}',
      if (failedCount > 0) '$failedCount retryable',
    ].join(' • ');

    final suppressActiveCount = showLoadReminder ||
        coolingStatus.kind == AiCoolingStatusKind.hot ||
        coolingStatus.kind == AiCoolingStatusKind.critical ||
        coolingStatus.kind == AiCoolingStatusKind.quickBreak;
    final effectiveStatusText = <String>[
      if (!suppressActiveCount && processing > 0) '$processing active',
      if (queued > 0 || processing == 0)
        '$queued queued${maxQueued > 0 ? '/$maxQueued' : ''}',
      if (failedCount > 0) '$failedCount retryable',
    ].join(' • ');
    final queueStatusText =
        effectiveStatusText.isNotEmpty ? effectiveStatusText : statusText;

    return GlassCard(
      padding: const EdgeInsets.all(12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.auto_awesome_rounded,
            color: AppTheme.primary,
            size: 18,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  localizedText(
                    context,
                    en: 'AI notes',
                    ar: 'ملاحظات الذكاء',
                    de: 'KI-Notizen',
                    ru: 'Заметки ИИ',
                  ),
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  queueStatusText,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.74),
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (showLoadReminder) ...[
                  const SizedBox(height: 8),
                  Text(
                    appL10n(context).aiInboxLoadToContinuePendingWork,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color:
                          theme.colorScheme.onSurface.withValues(alpha: 0.82),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
                if (coolingStatus.isVisible) ...[
                  const SizedBox(height: 8),
                  _QueueDetailChip(
                    label: localizedAiCoolingLabel(context, coolingStatus),
                  ),
                  if (localizedAiCoolingMessage(context, coolingStatus) !=
                      null) ...[
                    const SizedBox(height: 6),
                    Text(
                      localizedAiCoolingMessage(context, coolingStatus)!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color:
                            theme.colorScheme.onSurface.withValues(alpha: 0.76),
                      ),
                    ),
                  ],
                  if (localizedAiCoolingTimerLabel(context, coolingStatus) !=
                      null) ...[
                    const SizedBox(height: 6),
                    Text(
                      localizedAiCoolingTimerLabel(context, coolingStatus)!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ],
                if (activeNoteId != null) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _QueueDetailChip(
                        label:
                            'Now #$activeNoteId${activeStage.isNotEmpty ? ' • $activeStage' : ''}',
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _QueueDetailChip extends StatelessWidget {
  const _QueueDetailChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: AppTheme.primary.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppTheme.primary.withValues(alpha: 0.2)),
      ),
      child: Text(
        label,
        style: theme.textTheme.labelSmall?.copyWith(
          color: theme.colorScheme.onSurface.withValues(alpha: 0.82),
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _HeaderBadge extends StatelessWidget {
  const _HeaderBadge({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.22)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 14),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: color,
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InboxRuntimeControl extends StatelessWidget {
  const _InboxRuntimeControl({
    required this.presentation,
    required this.coolingStatus,
    this.onPressed,
  });

  final AiRuntimeControlPresentation presentation;
  final AiCoolingStatus coolingStatus;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final tooltipLabel = presentation.hasAction
        ? localizedAiRuntimeActionLabel(context, presentation.action)
        : _runtimeStatusTooltipLabel(context, presentation, coolingStatus);
    final actionIcon = presentation.hasAction
        ? switch (presentation.action) {
            AiRuntimeControlAction.load => Icons.play_arrow_rounded,
            AiRuntimeControlAction.unload => Icons.eject_rounded,
            AiRuntimeControlAction.pauseQueue => Icons.pause_rounded,
            AiRuntimeControlAction.resumeQueue => Icons.play_arrow_rounded,
            AiRuntimeControlAction.none => Icons.hourglass_disabled_rounded,
          }
        : switch (presentation.statusKind) {
            AiRuntimeControlStatusKind.cooling =>
              localizedAiCoolingIcon(coolingStatus),
            AiRuntimeControlStatusKind.resting =>
              Icons.power_settings_new_rounded,
            AiRuntimeControlStatusKind.loading => Icons.hourglass_top_rounded,
            AiRuntimeControlStatusKind.unloading => Icons.eject_rounded,
            AiRuntimeControlStatusKind.loaded => Icons.auto_awesome_rounded,
            AiRuntimeControlStatusKind.unloaded =>
              Icons.hourglass_disabled_rounded,
          };
    final iconColor = presentation.hasAction
        ? switch (presentation.action) {
            AiRuntimeControlAction.load => AppTheme.primary,
            AiRuntimeControlAction.resumeQueue => AppTheme.primary,
            AiRuntimeControlAction.pauseQueue => Colors.orangeAccent,
            AiRuntimeControlAction.unload =>
              AppTheme.mutedTextColor(context, opacity: 0.92),
            AiRuntimeControlAction.none =>
              AppTheme.mutedTextColor(context, opacity: 0.58),
          }
        : switch (presentation.statusKind) {
            AiRuntimeControlStatusKind.cooling => Colors.orangeAccent,
            AiRuntimeControlStatusKind.resting =>
              AppTheme.mutedTextColor(context, opacity: 0.72),
            AiRuntimeControlStatusKind.loading => AppTheme.primary,
            AiRuntimeControlStatusKind.unloading =>
              AppTheme.mutedTextColor(context, opacity: 0.72),
            AiRuntimeControlStatusKind.loaded => AppTheme.primary,
            AiRuntimeControlStatusKind.unloaded =>
              AppTheme.mutedTextColor(context, opacity: 0.58),
          };
    final affordanceAlpha = presentation.hasAction ? 0.12 : 0.08;
    final borderAlpha = presentation.hasAction ? 0.26 : 0.16;
    return Tooltip(
      message: tooltipLabel,
      child: Semantics(
        button: presentation.hasAction,
        enabled: presentation.hasAction,
        label: tooltipLabel,
        child: Material(
          key: const ValueKey('inbox-runtime-control'),
          color: Colors.transparent,
          child: InkResponse(
            onTap: onPressed,
            containedInkWell: true,
            radius: 20,
            highlightShape: BoxShape.circle,
            child: SizedBox(
              width: 34,
              height: 34,
              child: Center(
                child: Container(
                  key: const ValueKey('inbox-runtime-control-affordance'),
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: iconColor.withValues(alpha: affordanceAlpha),
                    border: Border.all(
                      color: iconColor.withValues(alpha: borderAlpha),
                    ),
                  ),
                  child: Icon(
                    actionIcon,
                    size: 20,
                    color: iconColor,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

String _runtimeStatusTooltipLabel(
  BuildContext context,
  AiRuntimeControlPresentation presentation,
  AiCoolingStatus coolingStatus,
) {
  if (presentation.statusKind == AiRuntimeControlStatusKind.loaded &&
      presentation.statusLabel != 'AI loaded') {
    return presentation.reason == null
        ? presentation.statusLabel
        : '${presentation.statusLabel}: ${presentation.reason!}';
  }
  final localizedStatus = localizedAiRuntimeStatusLabel(
    context,
    presentation,
    coolingStatus: coolingStatus,
  );
  return presentation.reason == null
      ? localizedStatus
      : '$localizedStatus: ${presentation.reason!}';
}

class _InboxSectionHeader extends StatelessWidget {
  const _InboxSectionHeader({
    required this.icon,
    required this.title,
  });

  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 18, color: AppTheme.primary),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}

class _AiActivityCard extends ConsumerWidget {
  const _AiActivityCard({
    required this.note,
    required this.onOpenStatus,
    this.onBuildReported,
    this.onRetry,
    this.onDismiss,
  });

  final Note note;
  final VoidCallback onOpenStatus;
  final VoidCallback? onBuildReported;
  final VoidCallback? onRetry;
  final VoidCallback? onDismiss;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    onBuildReported?.call();
    final theme = Theme.of(context);
    final coolingStatus = ref.watch(aiCoolingStatusProvider);
    final queueStatus = ref.watch(aiNoteQueueStatusProvider).valueOrNull;
    final workStatus = ref.watch(aiRuntimeWorkStatusProvider).valueOrNull;
    final runtimeControlStatus =
        ref.watch(aiRuntimeControlStatusProvider).valueOrNull ??
            const AiRuntimeControlStatus(
              residency: AiRuntimeResidency.unloaded,
              backgroundQueuePaused: false,
            );
    final presentation = deriveAiNoteActivityPresentation(
      context,
      note: note,
      coolingStatus: coolingStatus,
      runtimeControlStatus: runtimeControlStatus,
      queueStatus: queueStatus,
      workStatus: workStatus,
    );
    return GlassCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: presentation.accent.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: presentation.showPulse
                    ? SlowPulseIndicator(
                        color: presentation.accent,
                        size: 6,
                        haloSize: 14,
                      )
                    : Icon(
                        presentation.icon,
                        color: presentation.accent,
                        size: 15,
                      ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      note.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      presentation.title,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: presentation.accent,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                key: ValueKey('inbox-activity-review-${note.id}'),
                tooltip: 'Review AI note',
                onPressed: onOpenStatus,
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.rate_review_outlined),
              ),
              if (onDismiss != null)
                IconButton(
                  key: ValueKey('inbox-activity-dismiss-${note.id}'),
                  tooltip: 'Dismiss AI activity',
                  onPressed: onDismiss,
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.delete_outline_rounded),
                ),
              if (onRetry != null)
                IconButton(
                  key: ValueKey('inbox-activity-retry-${note.id}'),
                  tooltip: 'Retry AI',
                  onPressed: onRetry,
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.refresh_rounded),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            presentation.message,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(height: 1.35),
          ),
        ],
      ),
    );
  }
}

class _PendingSuggestionHeaderCard extends StatelessWidget {
  const _PendingSuggestionHeaderCard({
    super.key,
    required this.noteId,
    required this.note,
    required this.suggestionCount,
    this.onOpenReview,
  });

  final int noteId;
  final Note? note;
  final int suggestionCount;
  final VoidCallback? onOpenReview;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final title = note?.title ?? 'Note #$noteId';
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: AppTheme.primary.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: const Icon(
              Icons.note_alt_outlined,
              size: 16,
              color: AppTheme.primary,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _pendingSuggestionCountLabel(context, suggestionCount),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
                  ),
                ),
              ],
            ),
          ),
          if (onOpenReview != null)
            IconButton(
              key: ValueKey('inbox-pending-review-$noteId'),
              tooltip: localizedText(
                context,
                en: 'Open AI review',
                ar: 'افتح مراجعة الذكاء',
                de: 'KI-Prüfung öffnen',
                ru: 'Открыть AI-проверку',
              ),
              onPressed: onOpenReview,
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.rate_review_outlined),
            ),
        ],
      ),
    );
  }
}

class _SuggestionRow extends StatelessWidget {
  final AiSuggestionEntry suggestion;
  final bool isBusy;
  final VoidCallback onConfirm;
  final VoidCallback onReject;
  final VoidCallback? onBuildReported;

  const _SuggestionRow({
    required this.suggestion,
    required this.isBusy,
    required this.onConfirm,
    required this.onReject,
    this.onBuildReported,
  });

  @override
  Widget build(BuildContext context) {
    onBuildReported?.call();
    final theme = Theme.of(context);
    final isEvent = suggestion.kind == 'event';
    final accent = isEvent ? Colors.blueAccent : AppTheme.primary;
    final scheduleLabel = _suggestionScheduleLabel(context, suggestion);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(
                isEvent ? Icons.event_outlined : Icons.task_alt_rounded,
                size: 16,
                color: accent,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    localizedAiSuggestionTitle(
                      suggestion.title,
                      kind: suggestion.kind,
                      category: suggestion.category,
                      languageCode:
                          Localizations.localeOf(context).languageCode,
                    ),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _KindChip(
                        text: _localizedSuggestionChipText(
                          context,
                          suggestion.kind,
                        ),
                      ),
                      if (suggestion.category != null)
                        _KindChip(
                          text: _localizedSuggestionChipText(
                            context,
                            suggestion.category!,
                          ),
                        ),
                      if (scheduleLabel.isNotEmpty)
                        _KindChip(text: scheduleLabel),
                    ],
                  ),
                  if (suggestion.details != null &&
                      suggestion.details!.trim().isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      suggestion.details!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurface.withValues(
                          alpha: 0.7,
                        ),
                        height: 1.35,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerRight,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                IconButton(
                  key: ValueKey('inbox-suggestion-reject-${suggestion.id}'),
                  tooltip: localizedText(
                    context,
                    en: 'Delete suggestion',
                    ar: 'حذف الاقتراح',
                    de: 'Vorschlag löschen',
                    ru: 'Удалить предложение',
                  ),
                  onPressed: isBusy ? null : onReject,
                  visualDensity: VisualDensity.compact,
                  style: IconButton.styleFrom(
                    foregroundColor: Colors.redAccent,
                    minimumSize: const Size(32, 32),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  icon: const Icon(Icons.delete_outline_rounded, size: 18),
                ),
                const SizedBox(width: 6),
                FilledButton(
                  key: ValueKey('inbox-suggestion-confirm-${suggestion.id}'),
                  onPressed: isBusy ? null : onConfirm,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppTheme.primary,
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 0,
                    ),
                    minimumSize: const Size(0, 34),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    visualDensity: VisualDensity.compact,
                  ),
                  child: isBusy
                      ? const SizedBox.square(
                          dimension: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.black,
                          ),
                        )
                      : Text(
                          localizedText(
                            context,
                            en: 'Confirm',
                            ar: 'تأكيد',
                            de: 'Bestätigen',
                            ru: 'Подтвердить',
                          ),
                        ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

String _suggestionScheduleLabel(
  BuildContext context,
  AiSuggestionEntry suggestion,
) {
  if (suggestion.startAt != null) {
    return localizedText(
      context,
      en: 'Scheduled',
      ar: 'مجدول',
      de: 'Geplant',
      ru: 'Запланировано',
    );
  }
  if (suggestion.dueAt != null) {
    return localizedText(
      context,
      en: 'Due',
      ar: 'موعد',
      de: 'Fällig',
      ru: 'Срок',
    );
  }
  return '';
}

String _localizedSuggestionChipText(BuildContext context, String raw) {
  final normalized = raw.trim().toLowerCase();
  switch (normalized) {
    case 'task':
      return localizedText(
        context,
        en: 'Task',
        ar: 'مهمة',
        de: 'Aufgabe',
        ru: 'Задача',
      );
    case 'event':
      return localizedText(
        context,
        en: 'Event',
        ar: 'حدث',
        de: 'Termin',
        ru: 'Событие',
      );
    case 'label':
      return localizedText(
        context,
        en: 'Label',
        ar: 'وسم',
        de: 'Label',
        ru: 'Метка',
      );
    case 'routine':
      return localizedText(
        context,
        en: 'Routine',
        ar: 'روتين',
        de: 'Routine',
        ru: 'Рутина',
      );
    case 'work':
      return localizedText(
        context,
        en: 'Work',
        ar: 'عمل',
        de: 'Arbeit',
        ru: 'Работа',
      );
    case 'personal':
      return localizedText(
        context,
        en: 'Personal',
        ar: 'شخصي',
        de: 'Persönlich',
        ru: 'Личное',
      );
    case 'shopping':
      return localizedText(
        context,
        en: 'Shopping',
        ar: 'تسوق',
        de: 'Einkaufen',
        ru: 'Покупки',
      );
    case 'study':
      return localizedText(
        context,
        en: 'Study',
        ar: 'دراسة',
        de: 'Lernen',
        ru: 'Учёба',
      );
    default:
      return raw;
  }
}

String _pendingSuggestionCountLabel(BuildContext context, int count) {
  return localizedText(
    context,
    en: '$count pending suggestion${count == 1 ? '' : 's'}',
    ar: '$count اقتراح${count == 1 ? '' : 'ات'} قيد الانتظار',
    de: '$count ausstehende Vorschläge',
    ru: '$count предложений в ожидании',
  );
}

class _KindChip extends StatelessWidget {
  final String text;

  const _KindChip({required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        color: AppTheme.primary.withValues(alpha: 0.12),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: AppTheme.primary,
          fontWeight: FontWeight.w700,
          fontSize: 12,
        ),
      ),
    );
  }
}
