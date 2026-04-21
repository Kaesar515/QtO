import 'package:flutter/material.dart';
import 'package:mind_flow/theme/app_theme.dart';

class AppDialogShell extends StatelessWidget {
  const AppDialogShell({
    super.key,
    required this.title,
    required this.child,
    this.icon,
    this.actions = const <Widget>[],
    this.maxWidth = 960,
    this.maxHeight = 720,
    this.bodyPadding = const EdgeInsets.fromLTRB(20, 18, 20, 20),
    this.headerPadding = const EdgeInsets.fromLTRB(20, 18, 20, 18),
  });

  final String title;
  final IconData? icon;
  final List<Widget> actions;
  final Widget child;
  final double maxWidth;
  final double maxHeight;
  final EdgeInsetsGeometry bodyPadding;
  final EdgeInsetsGeometry headerPadding;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(20),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: maxWidth,
          maxHeight: maxHeight,
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: AppTheme.panelSurfaceColor(context),
            borderRadius: BorderRadius.circular(30),
            border: Border.all(
              color: AppTheme.borderColorFor(context, opacity: 0.92),
            ),
            boxShadow: AppTheme.panelShadow(context),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: headerPadding,
                child: Row(
                  children: [
                    if (icon != null) ...[
                      Icon(icon, color: AppTheme.primary, size: 24),
                      const SizedBox(width: 12),
                    ],
                    Expanded(
                      child: Text(
                        title,
                        style: theme.textTheme.titleMedium?.copyWith(
                          letterSpacing: 2,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    ...actions,
                  ],
                ),
              ),
              Divider(
                height: 1,
                color: AppTheme.borderColorFor(context, opacity: 0.8),
              ),
              Flexible(
                child: Padding(
                  padding: bodyPadding,
                  child: child,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
