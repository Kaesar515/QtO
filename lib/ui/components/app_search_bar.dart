import 'package:flutter/material.dart';
import 'package:mind_flow/theme/app_theme.dart';

class AppSearchBar extends StatelessWidget {
  const AppSearchBar({
    super.key,
    required this.controller,
    required this.hintText,
    this.onChanged,
    this.trailing = const <Widget>[],
    this.autofocus = false,
    this.focusNode,
    this.onTapOutside,
    this.textInputAction = TextInputAction.search,
  });

  final TextEditingController controller;
  final String hintText;
  final ValueChanged<String>? onChanged;
  final List<Widget> trailing;
  final bool autofocus;
  final FocusNode? focusNode;
  final TapRegionCallback? onTapOutside;
  final TextInputAction textInputAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      height: 54,
      decoration: BoxDecoration(
        color: AppTheme.searchSurfaceColor(context),
        borderRadius: BorderRadius.circular(AppTheme.radiusSearch),
        border:
            Border.all(color: AppTheme.borderColorFor(context, opacity: 0.92)),
      ),
      child: Row(
        children: [
          const SizedBox(width: 14),
          Icon(
            Icons.search_rounded,
            size: 20,
            color: AppTheme.mutedTextColor(context, opacity: 0.8),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: TextField(
              controller: controller,
              autofocus: autofocus,
              focusNode: focusNode,
              onChanged: onChanged,
              onTapOutside: onTapOutside,
              textInputAction: textInputAction,
              decoration: InputDecoration(
                hintText: hintText,
                hintStyle: theme.textTheme.bodyLarge?.copyWith(
                  color: AppTheme.mutedTextColor(context, opacity: 0.92),
                ),
                border: InputBorder.none,
              ),
              style: theme.textTheme.bodyLarge?.copyWith(
                color: theme.colorScheme.onSurface,
              ),
            ),
          ),
          if (trailing.isNotEmpty) ...[
            const SizedBox(width: 2),
            ...trailing,
            const SizedBox(width: 8),
          ] else
            const SizedBox(width: 14),
        ],
      ),
    );
  }
}
