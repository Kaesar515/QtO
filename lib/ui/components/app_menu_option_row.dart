import 'package:flutter/material.dart';
import 'package:mind_flow/theme/app_theme.dart';

class AppMenuOptionRow extends StatelessWidget {
  const AppMenuOptionRow({
    super.key,
    required this.icon,
    required this.label,
    required this.active,
  });

  final IconData icon;
  final String label;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      child: Container(
        decoration: BoxDecoration(
          color: active
              ? AppTheme.primary.withValues(alpha: 0.16)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(AppTheme.radiusMd),
          border: Border.all(
            color: active
                ? AppTheme.primary.withValues(alpha: 0.32)
                : Colors.transparent,
            width: active ? 1.2 : 1,
          ),
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: AppTheme.spaceSm,
          vertical: 11,
        ),
        child: Row(
          children: [
            Icon(
              icon,
              color: active
                  ? AppTheme.primary
                  : AppTheme.mutedTextColor(context, opacity: 0.88),
            ),
            const SizedBox(width: AppTheme.spaceSm),
            Expanded(
              child: Text(
                label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: active
                          ? AppTheme.primary
                          : Theme.of(context).colorScheme.onSurface,
                      fontWeight: FontWeight.w700,
                    ),
              ),
            ),
            if (active)
              const Padding(
                padding: EdgeInsetsDirectional.only(start: AppTheme.spaceSm),
                child: Icon(
                  Icons.check_rounded,
                  size: 18,
                  color: AppTheme.primary,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
