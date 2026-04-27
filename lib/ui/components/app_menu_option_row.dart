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
    return Container(
      decoration: BoxDecoration(
        color: active ? AppTheme.primary : Colors.transparent,
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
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
                ? Colors.black
                : AppTheme.mutedTextColor(context, opacity: 0.88),
          ),
          const SizedBox(width: AppTheme.spaceSm),
          Text(
            label,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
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
