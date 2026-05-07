import 'package:flutter/material.dart';
import 'package:mind_flow/l10n/app_l10n.dart';
import 'package:mind_flow/ui/components/app_dialog_shell.dart';

Future<bool> showGuardedMathConfirmationDialog(
  BuildContext context, {
  required String message,
  required String confirmLabel,
  Color confirmBackgroundColor = Colors.redAccent,
  Color confirmForegroundColor = Colors.white,
}) async {
  return await showDialog<bool>(
        context: context,
        builder: (_) => _GuardedMathConfirmationDialog(
          message: message,
          confirmLabel: confirmLabel,
          confirmBackgroundColor: confirmBackgroundColor,
          confirmForegroundColor: confirmForegroundColor,
        ),
      ) ??
      false;
}

class _GuardedMathConfirmationDialog extends StatefulWidget {
  const _GuardedMathConfirmationDialog({
    required this.message,
    required this.confirmLabel,
    required this.confirmBackgroundColor,
    required this.confirmForegroundColor,
  });

  final String message;
  final String confirmLabel;
  final Color confirmBackgroundColor;
  final Color confirmForegroundColor;

  @override
  State<_GuardedMathConfirmationDialog> createState() =>
      _GuardedMathConfirmationDialogState();
}

class _GuardedMathConfirmationDialogState
    extends State<_GuardedMathConfirmationDialog> {
  late final TextEditingController _controller;

  bool get _canConfirm => _controller.text.trim() == '4';

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController()..addListener(_handleChanged);
  }

  @override
  void dispose() {
    _controller
      ..removeListener(_handleChanged)
      ..dispose();
    super.dispose();
  }

  void _handleChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = appL10n(context);
    return AppDialogShell(
      title: l10n.settingsFinalConfirmationTitle,
      icon: Icons.warning_amber_rounded,
      maxWidth: 460,
      maxHeight: 420,
      bodyPadding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.message),
            const SizedBox(height: 12),
            Text(
              l10n.settingsFinalConfirmationQuestion,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _controller,
              autofocus: true,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                hintText: l10n.settingsFinalConfirmationHint,
              ),
            ),
            const SizedBox(height: 18),
            OverflowBar(
              alignment: MainAxisAlignment.end,
              spacing: 8,
              overflowSpacing: 8,
              children: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: Text(l10n.commonCancel),
                ),
                FilledButton(
                  onPressed:
                      _canConfirm ? () => Navigator.of(context).pop(true) : null,
                  style: FilledButton.styleFrom(
                    backgroundColor: widget.confirmBackgroundColor,
                    foregroundColor: widget.confirmForegroundColor,
                  ),
                  child: Text(widget.confirmLabel),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
