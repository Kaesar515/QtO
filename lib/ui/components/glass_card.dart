import 'package:flutter/material.dart';
import 'package:mind_flow/theme/app_theme.dart';

class GlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Ink(
          decoration: BoxDecoration(
            color: AppTheme.panelSurfaceColor(context),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: AppTheme.borderColorFor(context, opacity: 0.9),
            ),
            boxShadow: AppTheme.panelShadow(context),
          ),
          padding: padding,
          child: child,
        ),
      ),
    );
  }
}
