import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mind_flow/l10n/app_l10n.dart';
import 'package:mind_flow/theme/app_theme.dart';
import 'package:mind_flow/ui/layout/app_breakpoints.dart';
import 'package:mind_flow/ui/widgets/thermal_safety_settings_section.dart';

class ThermalSafetySettingsScreen extends ConsumerWidget {
  const ThermalSafetySettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          localizedText(
            context,
            en: 'Thermal & Safety',
            ar: 'الحرارة والأمان',
            de: 'Thermal & Sicherheit',
            ru: 'Температура и безопасность',
          ),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: Material(
        color: AppTheme.pageBackgroundColor(context),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final padding = responsiveScreenPadding(constraints.maxWidth);
            return ListView(
              padding: EdgeInsets.fromLTRB(
                padding.left,
                8,
                padding.right,
                padding.bottom,
              ),
              children: const [
                ThermalSafetySettingsSection(),
              ],
            );
          },
        ),
      ),
    );
  }
}
