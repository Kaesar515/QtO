import 'package:flutter/material.dart';
import 'package:mind_flow/l10n/app_l10n.dart';
import 'package:mind_flow/theme/app_theme.dart';

class QuickThemeToggle extends StatelessWidget {
  const QuickThemeToggle({
    super.key,
    required this.mode,
    required this.onChanged,
  });

  final ThemeMode mode;
  final ValueChanged<ThemeMode> onChanged;

  bool _isDarkSelected(BuildContext context) {
    if (mode == ThemeMode.dark) {
      return true;
    }
    if (mode == ThemeMode.light) {
      return false;
    }
    return MediaQuery.platformBrightnessOf(context) == Brightness.dark;
  }

  bool _isLightSelected(BuildContext context) {
    if (mode == ThemeMode.light) {
      return true;
    }
    if (mode == ThemeMode.dark) {
      return false;
    }
    return MediaQuery.platformBrightnessOf(context) == Brightness.light;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = appL10n(context);
    final darkSelected = _isDarkSelected(context);
    final lightSelected = _isLightSelected(context);
    final theme = Theme.of(context);

    return Container(
      key: const ValueKey('quick-theme-toggle'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppTheme.cardSurfaceColor(context),
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        border: Border.all(
          color: AppTheme.borderColorFor(context, opacity: 0.9),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                lightSelected
                    ? Icons.light_mode_rounded
                    : Icons.dark_mode_rounded,
                size: 18,
                color: AppTheme.primary,
              ),
              const SizedBox(width: 8),
              Text(
                darkSelected ? l10n.themeDark : l10n.themeLight,
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: theme.colorScheme.onSurface,
                ),
              ),
            ],
          ),
          Switch.adaptive(
            key: const ValueKey('quick-theme-toggle-switch'),
            value: darkSelected,
            activeThumbColor: Colors.black,
            activeTrackColor: AppTheme.primary,
            onChanged: (enabled) => onChanged(
              enabled ? ThemeMode.dark : ThemeMode.light,
            ),
          ),
        ],
      ),
    );
  }
}
