import 'package:flutter/material.dart';
import 'package:mind_flow/l10n/app_l10n.dart';
import 'package:mind_flow/theme/app_theme.dart';

class AiReviewBulkActions extends StatelessWidget {
  const AiReviewBulkActions({
    super.key,
    required this.isSubmitting,
    required this.canSubmit,
    required this.onDelete,
    required this.onAddSelected,
    required this.onAddAndClearRest,
  });

  final bool isSubmitting;
  final bool canSubmit;
  final VoidCallback? onDelete;
  final VoidCallback? onAddSelected;
  final VoidCallback? onAddAndClearRest;

  @override
  Widget build(BuildContext context) {
    final l10n = appL10n(context);
    const busyIndicator = SizedBox(
      width: 18,
      height: 18,
      child: CircularProgressIndicator(strokeWidth: 2),
    );

    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: canSubmit ? onDelete : null,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      const Icon(Icons.delete_outline_rounded, size: 18),
                      const SizedBox(width: 8),
                      Flexible(child: Text(l10n.commonDelete)),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  onPressed: canSubmit ? onAddSelected : null,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppTheme.primary,
                    foregroundColor: Colors.black,
                  ),
                  child: isSubmitting
                      ? busyIndicator
                      : Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            const Icon(Icons.playlist_add_rounded, size: 18),
                            const SizedBox(width: 8),
                            Flexible(child: Text(l10n.aiReviewAddSelected)),
                          ],
                        ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.center,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: canSubmit ? onAddAndClearRest : null,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppTheme.primary,
                    side: BorderSide(
                      color: AppTheme.primary.withValues(alpha: 0.3),
                    ),
                  ),
                  child: isSubmitting
                      ? busyIndicator
                      : Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            const Icon(
                              Icons.playlist_add_check_circle_outlined,
                              size: 18,
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(l10n.aiReviewAddAndClearRest),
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
  }
}
