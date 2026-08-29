import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mind_flow/ai/application/ai_mode_transition_service.dart';
import 'package:mind_flow/ai/application/ai_runtime_manager.dart';
import 'package:mind_flow/ai/model_install_source.dart';
import 'package:mind_flow/ai/model_presentation.dart';
import 'package:mind_flow/database/ai_runtime_repository.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/diagnostics/app_diagnostics.dart';
import 'package:mind_flow/platform/android_managed_model_download_bridge.dart';
import 'package:mind_flow/ui/components/app_dialog_shell.dart';
import 'package:mind_flow/ui/components/app_top_notification.dart';
import 'package:mind_flow/ui/components/metered_model_download_confirmation.dart';
import 'package:mind_flow/ui/state/ai_mode_preferences.dart';

final aiModelInstallPromptOpenProvider = StateProvider<bool>((ref) => false);

Future<bool> promptForAiModelInstallIfNeeded(
  BuildContext context,
  WidgetRef ref, {
  required String source,
}) async {
  if (!ref.read(aiWorkAllowedProvider)) {
    unawaited(
      ref.read(appDiagnosticsServiceProvider).logEvent(
        scope: 'ai.model_install_prompt',
        event: 'prompt_skipped',
        data: const <String, Object?>{'reason': 'ai_disabled'},
      ),
    );
    return false;
  }
  if (ref.read(aiModelInstallPromptOpenProvider)) {
    return false;
  }

  final repository = ref.read(aiRuntimeRepositoryProvider);
  await repository.ensureBundledModelsSeeded();
  final models = await repository.getModels();
  if (!releaseModelInstallPromptRequired(models)) {
    return true;
  }

  final proModel = qtoProModel(models);
  final baseModel = qtoBaseModel(models);
  if (proModel == null || baseModel == null || !context.mounted) {
    return false;
  }

  ref.read(aiModelInstallPromptOpenProvider.notifier).state = true;
  try {
    final action = await showDialog<_InstallChoice>(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) {
        return _AiModelInstallPromptDialog(
          proModel: proModel,
          baseModel: baseModel,
          source: source,
        );
      },
    );

    if (action == null || action == _InstallChoice.later || !context.mounted) {
      return false;
    }
    if (action == _InstallChoice.disableAi) {
      try {
        await ref.read(aiModeTransitionServiceProvider).disableAi();
      } catch (_) {
        if (context.mounted) {
          AppTopNotification.show(
            context,
            message: 'Could not turn off Local AI right now.',
            tone: AppTopNotificationTone.error,
          );
        }
      }
      return false;
    }

    final runtimeManager = ref.read(aiRuntimeManagerProvider);
    return switch (action) {
      _InstallChoice.pro => _installOneModel(
          context,
          ref: ref,
          runtimeManager: runtimeManager,
          repository: repository,
          model: proModel,
          activateAfterInstall: true,
        ),
      _InstallChoice.base => _installOneModel(
          context,
          ref: ref,
          runtimeManager: runtimeManager,
          repository: repository,
          model: baseModel,
          activateAfterInstall: true,
        ),
      _InstallChoice.both => _installBothModels(
          context,
          ref: ref,
          runtimeManager: runtimeManager,
          repository: repository,
          proModel: proModel,
          baseModel: baseModel,
        ),
      _InstallChoice.disableAi => false,
      _InstallChoice.later => false,
    };
  } finally {
    ref.read(aiModelInstallPromptOpenProvider.notifier).state = false;
  }
}

Future<bool> _installOneModel(
  BuildContext context, {
  required WidgetRef ref,
  required AiRuntimeManager runtimeManager,
  required AiRuntimeRepository repository,
  required AiManagedModel model,
  required bool activateAfterInstall,
}) async {
  try {
    var allowMetered = false;
    if (model.installSource == AiModelInstallSource.appManagedDownload) {
      final decision = await confirmManagedModelDownloadNetwork(
        context,
        bridge: ref.read(androidManagedModelDownloadBridgeProvider),
        modelDisplayName: model.displayName,
        expectedSizeBytes: model.expectedSizeBytes,
      );
      if (!decision.proceed || !context.mounted) {
        return false;
      }
      allowMetered = decision.allowMetered;
    }
    AppTopNotification.show(
      context,
      message: 'Preparing ${model.displayName}...',
    );
    await runtimeManager.installModel(
      model.modelId,
      allowMetered: allowMetered,
    );
    if (activateAfterInstall) {
      await runtimeManager.switchActiveModel(model.modelId);
    }
    if (!context.mounted) {
      return !releaseModelInstallPromptRequired(await repository.getModels());
    }
    AppTopNotification.show(
      context,
      message: '${model.displayName} is ready.',
      tone: AppTopNotificationTone.success,
    );
    return !releaseModelInstallPromptRequired(await repository.getModels());
  } catch (error) {
    if (context.mounted) {
      AppTopNotification.show(
        context,
        message: 'Could not install ${model.displayName}.',
        tone: AppTopNotificationTone.error,
      );
    }
    return false;
  }
}

Future<bool> _installBothModels(
  BuildContext context, {
  required WidgetRef ref,
  required AiRuntimeManager runtimeManager,
  required AiRuntimeRepository repository,
  required AiManagedModel proModel,
  required AiManagedModel baseModel,
}) async {
  var baseReady = false;
  var proReady = false;

  baseReady = await _installOneModel(
    context,
    ref: ref,
    runtimeManager: runtimeManager,
    repository: repository,
    model: baseModel,
    activateAfterInstall: false,
  );
  if (!context.mounted) {
    return baseReady;
  }
  proReady = await _installOneModel(
    context,
    ref: ref,
    runtimeManager: runtimeManager,
    repository: repository,
    model: proModel,
    activateAfterInstall: false,
  );
  if (!context.mounted) {
    return proReady || baseReady;
  }

  if (proReady) {
    await runtimeManager.switchActiveModel(proModel.modelId);
  } else if (baseReady) {
    await runtimeManager.switchActiveModel(baseModel.modelId);
  }

  if (!context.mounted) {
    return proReady || baseReady;
  }
  if (proReady || baseReady) {
    AppTopNotification.show(
      context,
      message: proReady
          ? '${proModel.displayName} is active. ${baseModel.displayName} is also available.'
          : '${baseModel.displayName} is active.',
      tone: AppTopNotificationTone.success,
    );
  }
  return proReady || baseReady;
}

enum _InstallChoice { pro, base, both, disableAi, later }

class _AiModelInstallPromptDialog extends StatelessWidget {
  const _AiModelInstallPromptDialog({
    required this.proModel,
    required this.baseModel,
    required this.source,
  });

  final AiManagedModel proModel;
  final AiManagedModel baseModel;
  final String source;

  @override
  Widget build(BuildContext context) {
    return AppDialogShell(
      title: 'Install local AI',
      icon: Icons.download_rounded,
      maxWidth: 540,
      maxHeight: 520,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            source == 'chat_open'
                ? 'To chat with AI, install a model on this phone first.'
                : 'Choose which local AI model you want ready on this phone.',
          ),
          const SizedBox(height: 16),
          _InstallOptionCard(
            title: proModel.displayName,
            subtitle: 'Best quality',
            sizeLabel: formatManagedModelSizeGb(proModel.expectedSizeBytes),
            onTap: () => Navigator.of(context).pop(_InstallChoice.pro),
          ),
          const SizedBox(height: 12),
          _InstallOptionCard(
            title: baseModel.displayName,
            subtitle: 'Smaller download',
            sizeLabel: formatManagedModelSizeGb(baseModel.expectedSizeBytes),
            onTap: () => Navigator.of(context).pop(_InstallChoice.base),
          ),
          const Spacer(),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            alignment: WrapAlignment.end,
            children: [
              TextButton(
                onPressed: () =>
                    Navigator.of(context).pop(_InstallChoice.disableAi),
                child: const Text('Use app without AI'),
              ),
              OutlinedButton(
                onPressed: () =>
                    Navigator.of(context).pop(_InstallChoice.later),
                child: const Text('Later'),
              ),
              FilledButton.tonal(
                onPressed: () => Navigator.of(context).pop(_InstallChoice.both),
                child: const Text('Install Both'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _InstallOptionCard extends StatelessWidget {
  const _InstallOptionCard({
    required this.title,
    required this.subtitle,
    required this.sizeLabel,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final String sizeLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Ink(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color:
                Theme.of(context).colorScheme.outline.withValues(alpha: 0.25),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(subtitle),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Text(
                sizeLabel,
                style: Theme.of(context).textTheme.labelLarge,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
