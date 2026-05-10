import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mind_flow/ai/application/ai_note_processor.dart';
import 'package:mind_flow/ai/application/ai_runtime_control.dart';
import 'package:mind_flow/ai/application/ai_runtime_manager.dart';
import 'package:mind_flow/l10n/app_l10n.dart';
import 'package:mind_flow/ui/components/app_dialog_shell.dart';
import 'package:mind_flow/ui/components/app_top_notification.dart';

Future<void> runAiRuntimeControlActionWithFeedback(
  BuildContext context,
  WidgetRef ref,
  AiRuntimeControlAction action,
) async {
  var loadingShown = false;
  var dialogStillOpen = false;
  if (context.mounted) {
    loadingShown = true;
    dialogStillOpen = true;
    unawaited(
      showDialog<void>(
        context: context,
        barrierDismissible: true,
        builder: (dialogContext) =>
            _AiRuntimeActionPendingDialog(action: action),
      ).then((_) {
        dialogStillOpen = false;
      }),
    );
    await Future<void>.delayed(const Duration(milliseconds: 80));
  }

  try {
    await runAiRuntimeControlAction(ref, action);
    if (loadingShown && dialogStillOpen && context.mounted) {
      Navigator.of(context, rootNavigator: true).pop();
    }
    if (context.mounted) {
      AppTopNotification.show(
        context,
        message: runtimeActionSuccessMessage(context, action),
        tone: AppTopNotificationTone.success,
      );
    }
  } catch (error) {
    if (loadingShown && dialogStillOpen && context.mounted) {
      Navigator.of(context, rootNavigator: true).pop();
    }
    if (context.mounted) {
      AppTopNotification.show(
        context,
        message: '$error',
        tone: AppTopNotificationTone.error,
      );
    }
  }
}

Future<void> runAiRuntimeControlAction(
  WidgetRef ref,
  AiRuntimeControlAction action,
) async {
  final noteProcessor = ref.read(aiNoteProcessorProvider);
  switch (action) {
    case AiRuntimeControlAction.load:
      await ref.read(loadAiRuntimeControlProvider)();
      return noteProcessor.setManualRuntimeProcessingBlocked(false);
    case AiRuntimeControlAction.unload:
      await noteProcessor.setManualRuntimeProcessingBlocked(
        true,
        reason:
            'AI is unloaded until you load it again from AI Inbox or AI Settings.',
      );
      await noteProcessor.yieldActiveBackgroundWork(
        reason: 'manual_runtime_unload',
      );
      return ref.read(unloadAiRuntimeControlProvider)();
    case AiRuntimeControlAction.pauseQueue:
      return ref.read(setAiRuntimeQueuePausedControlProvider)(true);
    case AiRuntimeControlAction.resumeQueue:
      return ref.read(setAiRuntimeQueuePausedControlProvider)(false);
    case AiRuntimeControlAction.none:
      return Future<void>.value();
  }
}

String runtimeActionPendingMessage(
  BuildContext context,
  AiRuntimeControlAction action,
) {
  return switch (action) {
    AiRuntimeControlAction.load => localizedText(
        context,
        en: 'Loading the current AI runtime...',
        ar: 'جارٍ تحميل محرك الذكاء الحالي...',
        de: 'Aktuelle KI-Laufzeit wird geladen...',
        ru: 'Загрузка текущей среды ИИ...',
      ),
    AiRuntimeControlAction.unload => localizedText(
        context,
        en: 'Unloading the current AI runtime...',
        ar: 'جارٍ إخراج محرك الذكاء الحالي...',
        de: 'Aktuelle KI-Laufzeit wird entladen...',
        ru: 'Выгрузка текущей среды ИИ...',
      ),
    AiRuntimeControlAction.pauseQueue => localizedText(
        context,
        en: 'Pausing background AI after the current note finishes...',
        ar: 'سيتـم إيقاف الذكاء الخلفي بعد انتهاء الملاحظة الحالية...',
        de: 'Hintergrund-KI wird nach der aktuellen Notiz pausiert...',
        ru: 'Фоновый ИИ будет приостановлен после текущей заметки...',
      ),
    AiRuntimeControlAction.resumeQueue => localizedText(
        context,
        en: 'Resuming the background AI queue...',
        ar: 'جارٍ استئناف قائمة الذكاء الخلفية...',
        de: 'Hintergrund-KI-Warteschlange wird fortgesetzt...',
        ru: 'Возобновление фоновой очереди ИИ...',
      ),
    AiRuntimeControlAction.none => localizedText(
        context,
        en: 'Updating AI runtime control...',
        ar: 'جارٍ تحديث التحكم في محرك الذكاء...',
        de: 'KI-Laufzeitsteuerung wird aktualisiert...',
        ru: 'Обновление управления средой ИИ...',
      ),
  };
}

String runtimeActionSuccessMessage(
  BuildContext context,
  AiRuntimeControlAction action,
) {
  return switch (action) {
    AiRuntimeControlAction.load => localizedText(
        context,
        en: 'AI runtime loaded.',
        ar: 'تم تحميل محرك الذكاء.',
        de: 'KI-Laufzeit geladen.',
        ru: 'Среда ИИ загружена.',
      ),
    AiRuntimeControlAction.unload => localizedText(
        context,
        en: 'AI runtime unloaded.',
        ar: 'تم إخراج محرك الذكاء.',
        de: 'KI-Laufzeit entladen.',
        ru: 'Среда ИИ выгружена.',
      ),
    AiRuntimeControlAction.pauseQueue => localizedText(
        context,
        en: 'Background AI will pause after the current note.',
        ar: 'سيتوقف الذكاء الخلفي بعد الملاحظة الحالية.',
        de: 'Hintergrund-KI pausiert nach der aktuellen Notiz.',
        ru: 'Фоновый ИИ будет остановлен после текущей заметки.',
      ),
    AiRuntimeControlAction.resumeQueue => localizedText(
        context,
        en: 'Background AI queue resumed.',
        ar: 'تم استئناف قائمة الذكاء الخلفية.',
        de: 'Hintergrund-KI-Warteschlange fortgesetzt.',
        ru: 'Фоновая очередь ИИ возобновлена.',
      ),
    AiRuntimeControlAction.none => localizedText(
        context,
        en: 'AI runtime control updated.',
        ar: 'تم تحديث التحكم في محرك الذكاء.',
        de: 'KI-Laufzeitsteuerung aktualisiert.',
        ru: 'Управление средой ИИ обновлено.',
      ),
  };
}

class _AiRuntimeActionPendingDialog extends StatelessWidget {
  const _AiRuntimeActionPendingDialog({required this.action});

  final AiRuntimeControlAction action;

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: true,
      child: AppDialogShell(
        title: 'Working',
        icon: Icons.hourglass_top_rounded,
        maxWidth: 360,
        maxHeight: 180,
        bodyPadding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
        child: Row(
          children: [
            const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2.4),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                runtimeActionPendingMessage(
                  context,
                  action,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
