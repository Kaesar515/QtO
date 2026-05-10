import 'package:flutter/material.dart';
import 'package:mind_flow/ai/application/ai_runtime_control.dart';
import 'package:mind_flow/l10n/app_l10n.dart';
import 'package:mind_flow/l10n/app_localizations.dart';
import 'package:mind_flow/ui/components/app_dialog_shell.dart';
import 'package:mind_flow/ui/state/ai_runtime_localizations.dart';

Future<bool> showAiRuntimeControlConfirmationDialog(
  BuildContext context,
  AiRuntimeControlAction action,
) async {
  final details = _runtimeControlDialogDetails(action);
  if (details == null) {
    return true;
  }
  final l10n = appL10n(context);
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AppDialogShell(
      title: details.title(l10n),
      icon: details.icon,
      maxWidth: 420,
      maxHeight: 260,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(details.message(l10n)),
          const SizedBox(height: 18),
          OverflowBar(
            alignment: MainAxisAlignment.end,
            spacing: 8,
            children: [
              OutlinedButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: Text(l10n.commonCancel),
              ),
              FilledButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: Text(
                  localizedAiRuntimeActionLabel(dialogContext, action),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
  return confirmed ?? false;
}

_RuntimeControlDialogDetails? _runtimeControlDialogDetails(
  AiRuntimeControlAction action,
) {
  return switch (action) {
    AiRuntimeControlAction.load => const _RuntimeControlDialogDetails(
        title: _loadDialogTitle,
        message: _loadDialogMessage,
        icon: Icons.play_arrow_rounded,
      ),
    AiRuntimeControlAction.unload => const _RuntimeControlDialogDetails(
        title: _unloadDialogTitle,
        message: _unloadDialogMessage,
        icon: Icons.eject_rounded,
      ),
    _ => null,
  };
}

String _loadDialogTitle(AppLocalizations l10n) => l10n.aiRuntimeLoadDialogTitle;
String _loadDialogMessage(AppLocalizations l10n) =>
    l10n.aiRuntimeLoadDialogMessage;
String _unloadDialogTitle(AppLocalizations l10n) =>
    l10n.aiRuntimeUnloadDialogTitle;
String _unloadDialogMessage(AppLocalizations l10n) =>
    l10n.aiRuntimeUnloadDialogMessage;

class _RuntimeControlDialogDetails {
  const _RuntimeControlDialogDetails({
    required this.title,
    required this.message,
    required this.icon,
  });

  final String Function(AppLocalizations l10n) title;
  final String Function(AppLocalizations l10n) message;
  final IconData icon;
}
