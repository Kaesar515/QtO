import 'package:flutter/material.dart';
import 'package:mind_flow/theme/app_theme.dart';

class AppIconActionButton extends StatelessWidget {
  const AppIconActionButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.active = false,
    this.size = 40,
    this.iconSize = 20,
    this.borderRadius = AppTheme.radiusMd,
  });

  final IconData icon;
  final VoidCallback? onTap;
  final bool active;
  final double size;
  final double iconSize;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(borderRadius),
        child: Ink(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: active
                ? AppTheme.primary.withValues(alpha: 0.14)
                : AppTheme.softSurfaceColor(context),
            borderRadius: BorderRadius.circular(borderRadius),
            border: Border.all(
              color: active
                  ? AppTheme.primary.withValues(alpha: 0.3)
                  : AppTheme.borderColorFor(context, opacity: 0.86),
            ),
          ),
          child: Icon(
            icon,
            size: iconSize,
            color: active
                ? AppTheme.primary
                : AppTheme.mutedTextColor(context, opacity: 0.92),
          ),
        ),
      ),
    );
  }
}
