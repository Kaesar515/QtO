import 'package:flutter/material.dart';
import 'package:mind_flow/theme/app_theme.dart';

class GlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? backgroundColor;
  final Color? borderColor;
  final List<BoxShadow>? boxShadow;

  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppTheme.spaceLg),
    this.onTap,
    this.backgroundColor,
    this.borderColor,
    this.boxShadow,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.isDark(context);
    final borderRadius = BorderRadius.circular(AppTheme.radiusCard);
    final resolvedBackgroundColor = backgroundColor ??
        (isDark
            ? AppTheme.panelSurfaceColor(context)
            : AppTheme.cardSurfaceColor(context));
    return DecoratedBox(
      decoration: BoxDecoration(
        color: resolvedBackgroundColor,
        borderRadius: borderRadius,
        border: Border.all(
          color: borderColor ??
              (isDark
                  ? AppTheme.borderColorFor(context, opacity: 0.9)
                  : Colors.transparent),
        ),
        boxShadow: boxShadow ?? AppTheme.panelShadow(context),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: borderRadius,
          child: Padding(
            padding: padding,
            child: child,
          ),
        ),
      ),
    );
  }
}
