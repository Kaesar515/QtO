import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mind_flow/l10n/app_l10n.dart';
import 'package:mind_flow/theme/theme_provider.dart';
import 'package:mind_flow/ui/components/app_dialog_shell.dart';

String themeModeLabel(BuildContext context, ThemeMode mode) {
  final l10n = appL10n(context);
  return switch (mode) {
    ThemeMode.dark => l10n.themeDark,
    ThemeMode.light => l10n.themeLight,
    ThemeMode.system => l10n.themeSystem,
  };
}

Future<void> showThemeModeDialog(
  BuildContext context,
  WidgetRef ref,
  ThemeMode current,
) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) {
      final l10n = appL10n(dialogContext);
      return AppDialogShell(
        title: l10n.chooseThemeTitle,
        icon: Icons.palette_outlined,
        maxWidth: 420,
        maxHeight: 360,
        bodyPadding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _ThemeOption(
              icon: Icons.dark_mode,
              label: l10n.themeDark,
              isSelected: current == ThemeMode.dark,
              onTap: () {
                ref.read(themeModeProvider.notifier).setThemeMode(
                      ThemeMode.dark,
                    );
                Navigator.pop(dialogContext);
              },
            ),
            _ThemeOption(
              icon: Icons.light_mode,
              label: l10n.themeLight,
              isSelected: current == ThemeMode.light,
              onTap: () {
                ref.read(themeModeProvider.notifier).setThemeMode(
                      ThemeMode.light,
                    );
                Navigator.pop(dialogContext);
              },
            ),
            _ThemeOption(
              icon: Icons.brightness_auto,
              label: l10n.themeSystem,
              isSelected: current == ThemeMode.system,
              onTap: () {
                ref.read(themeModeProvider.notifier).setThemeMode(
                      ThemeMode.system,
                    );
                Navigator.pop(dialogContext);
              },
            ),
          ],
        ),
      );
    },
  );
}

class _ThemeOption extends StatelessWidget {
  const _ThemeOption({
    required this.icon,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final accent = isSelected ? const Color(0xFFFFB200) : scheme.onSurface;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
        child: Row(
          children: [
            Icon(icon, color: accent, size: 22),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: accent,
                    ),
              ),
            ),
            if (isSelected)
              const Icon(
                Icons.check_rounded,
                color: Color(0xFFFFB200),
                size: 20,
              ),
          ],
        ),
      ),
    );
  }
}
