import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mind_flow/l10n/app_l10n.dart';
import 'package:mind_flow/ai/application/ai_runtime_manager.dart';
import 'package:mind_flow/theme/app_theme.dart';
import 'package:mind_flow/ui/layout/app_breakpoints.dart';
import 'package:mind_flow/ui/widgets/ai_settings_section.dart';

class AiSettingsScreen extends ConsumerWidget {
  const AiSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentAiModelLabel = ref.watch(currentAiModelLabelProvider);
    final l10n = appL10n(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.aiSettingsTitle),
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
              children: [
                DecoratedBox(
              decoration: BoxDecoration(
                color: AppTheme.panelSurfaceColor(context),
                borderRadius: BorderRadius.circular(26),
                border: Border.all(
                  color: AppTheme.borderColorFor(context, opacity: 0.88),
                ),
                boxShadow: AppTheme.panelShadow(context),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.aiSettingsRuntimeTitle,
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.8,
                            color: AppTheme.mutedTextColor(
                              context,
                              opacity: 0.78,
                            ),
                          ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      currentAiModelLabel,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                  ],
                ),
              ),
            ),
                const SizedBox(height: 12),
                const AiSettingsSection(),
              ],
            );
          },
        ),
      ),
    );
  }
}
