import 'package:flutter/material.dart';
import 'package:mind_flow/l10n/app_l10n.dart';
import 'package:mind_flow/theme/app_theme.dart';

String themeModeLabel(BuildContext context, ThemeMode mode) {
  final l10n = appL10n(context);
  return switch (mode) {
    ThemeMode.dark => l10n.themeDark,
    ThemeMode.light => l10n.themeLight,
    ThemeMode.system => l10n.themeSystem,
  };
}

class ThemeModeSelector extends StatelessWidget {
  const ThemeModeSelector({
    super.key,
    required this.mode,
    required this.onChanged,
    this.compact = false,
  });

  final ThemeMode mode;
  final ValueChanged<ThemeMode> onChanged;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final l10n = appL10n(context);
    final theme = Theme.of(context);

    ButtonStyle segmentStyle({
      required bool selected,
      required bool first,
      required bool last,
    }) {
      return ButtonStyle(
        padding: WidgetStatePropertyAll(
          EdgeInsets.symmetric(
            horizontal: compact ? 10 : 14,
            vertical: compact ? 10 : 12,
          ),
        ),
        backgroundColor: WidgetStateProperty.resolveWith((states) {
          if (selected) {
            return AppTheme.primary.withValues(alpha: 0.18);
          }
          return AppTheme.cardSurfaceColor(context);
        }),
        foregroundColor: WidgetStateProperty.resolveWith((states) {
          if (selected) {
            return AppTheme.primary;
          }
          return theme.colorScheme.onSurface.withValues(alpha: 0.82);
        }),
        side: WidgetStateProperty.resolveWith((states) {
          final color = selected
              ? AppTheme.primary.withValues(alpha: 0.44)
              : AppTheme.borderColorFor(context, opacity: 0.88);
          return BorderSide(color: color);
        }),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.horizontal(
              left: Radius.circular(first ? 18 : 10),
              right: Radius.circular(last ? 18 : 10),
            ),
          ),
        ),
        textStyle: WidgetStatePropertyAll(
          theme.textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w700,
            letterSpacing: 0.2,
          ),
        ),
      );
    }

    Widget buildSegment({
      required ThemeMode value,
      required IconData icon,
      required String label,
      required bool first,
      required bool last,
    }) {
      final selected = mode == value;
      return Expanded(
        child: OutlinedButton.icon(
          key: ValueKey('theme-mode-${value.name}'),
          onPressed: () => onChanged(value),
          icon: Icon(icon, size: compact ? 16 : 18),
          label: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          style: segmentStyle(
            selected: selected,
            first: first,
            last: last,
          ),
        ),
      );
    }

    return Row(
      children: [
        buildSegment(
          value: ThemeMode.dark,
          icon: Icons.dark_mode,
          label: l10n.themeDark,
          first: true,
          last: false,
        ),
        const SizedBox(width: 8),
        buildSegment(
          value: ThemeMode.light,
          icon: Icons.light_mode,
          label: l10n.themeLight,
          first: false,
          last: false,
        ),
        const SizedBox(width: 8),
        buildSegment(
          value: ThemeMode.system,
          icon: Icons.brightness_auto,
          label: l10n.themeSystem,
          first: false,
          last: true,
        ),
      ],
    );
  }
}
