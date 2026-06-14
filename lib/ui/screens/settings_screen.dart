import 'dart:async';

import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mind_flow/app_build_info.dart';
import 'package:mind_flow/ai/application/ai_quality_review_report_service.dart';
import 'package:mind_flow/ai/application/ai_mode_transition_service.dart';
import 'package:mind_flow/ai/application/ai_note_scenario_runner.dart';
import 'package:go_router/go_router.dart';
import 'package:mind_flow/ai/application/ai_runtime_manager.dart';
import 'package:mind_flow/ai/domain/entities/ai_backend_type.dart';
import 'package:mind_flow/database/notes_repository.dart';
import 'package:mind_flow/diagnostics/app_diagnostics.dart';
import 'package:mind_flow/l10n/app_l10n.dart';
import 'package:mind_flow/platform/platform_share_service.dart';
import 'package:mind_flow/theme/app_theme.dart';
import 'package:mind_flow/theme/theme_provider.dart';
import 'package:mind_flow/ui/components/app_dialog_shell.dart';
import 'package:mind_flow/ui/components/app_top_notification.dart';
import 'package:mind_flow/ui/components/guarded_math_confirmation_dialog.dart';
import 'package:mind_flow/ui/components/theme_mode_selector.dart';
import 'package:mind_flow/ui/layout/app_breakpoints.dart';
import 'package:mind_flow/ui/state/beta_features_preferences.dart';
import 'package:mind_flow/ui/state/ai_mode_preferences.dart';
import 'package:mind_flow/ui/state/locale_preferences.dart';
import 'package:mind_flow/ui/state/stats_preferences.dart';
import 'package:mind_flow/ui/widgets/backup_manager_dialog.dart';
import 'package:mind_flow/ui/widgets/note_import_dialog.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final l10n = appL10n(context);
    final themeMode = ref.watch(themeModeProvider);
    final locale = ref.watch(appLocaleProvider);
    final showPersonalScore = ref.watch(showPersonalScoreProvider);
    final betaFeaturesEnabled = ref.watch(betaFeaturesEnabledProvider);
    final aiEnabled = ref.watch(aiEnabledProvider);
    final aiModePhase = ref.watch(aiModePhaseProvider);
    final currentAiModelLabel = ref.watch(currentAiModelLabelProvider);
    final runtimeSelection = ref.watch(aiRuntimeSelectionProvider).valueOrNull;
    final aiQualityReviewEligibility =
        ref.watch(aiQualityReviewEligibilityProvider).valueOrNull;
    final selectedBackendLabel = runtimeSelection == null
        ? 'CPU (llama.cpp)'
        : AiBackendType.fromValue(runtimeSelection.selectedBackend).label;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.settingsTitle),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: Material(
        color: AppTheme.pageBackgroundColor(context),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final padding = responsiveScreenPadding(constraints.maxWidth);
            final textScale = MediaQuery.textScalerOf(context).scale(1);
            final availableWidth = constraints.maxWidth - padding.horizontal;
            final sectionCards = <Widget>[
              _SettingsSectionCard(
                title: l10n.appearanceSectionTitle,
                subtitle: l10n.settingsAppearanceSubtitle,
                children: [
                  _ThemeSettingsTile(
                    title: l10n.themeLabel,
                    subtitle: themeModeLabel(context, themeMode),
                    theme: theme,
                    selector: ThemeModeSelector(
                      mode: themeMode,
                      onChanged: (mode) => ref
                          .read(themeModeProvider.notifier)
                          .setThemeMode(mode),
                    ),
                  ),
                  _SettingsTile(
                    icon: Icons.language_outlined,
                    title: l10n.languageLabel,
                    subtitle: appLocaleLabel(context, locale),
                    theme: theme,
                    onTap: () => _showLanguagePicker(context, ref, locale),
                  ),
                ],
              ),
              _SettingsSectionCard(
                title: l10n.appBehaviorSectionTitle,
                subtitle: l10n.settingsBehaviorSubtitle,
                children: [
                  _SettingsTile(
                    icon: Icons.insights_outlined,
                    title: l10n.settingsShowScoreCardTitle,
                    subtitle: l10n.settingsShowScoreCardSubtitle,
                    theme: theme,
                    trailing: Switch(
                      value: showPersonalScore,
                      onChanged: (value) {
                        ref
                            .read(showPersonalScoreProvider.notifier)
                            .setValue(value);
                      },
                      activeThumbColor: AppTheme.primary,
                    ),
                  ),
                ],
              ),
              _SettingsSectionCard(
                title: localizedText(
                  context,
                  en: 'Experimental',
                  ar: 'تجريبي',
                  de: 'Experimentell',
                  ru: 'Экспериментально',
                ),
                subtitle: localizedText(
                  context,
                  en: 'Try features before they are fully stable.',
                  ar: 'جرّب الميزات قبل أن تصبح مستقرة بالكامل.',
                  de: 'Funktionen testen, bevor sie vollständig stabil sind.',
                  ru: 'Пробуйте функции до их полной стабилизации.',
                ),
                children: [
                  _SettingsTile(
                    icon: Icons.science_outlined,
                    title: localizedText(
                      context,
                      en: 'Beta features',
                      ar: 'ميزات تجريبية',
                      de: 'Beta-Funktionen',
                      ru: 'Бета-функции',
                    ),
                    subtitle: localizedText(
                      context,
                      en: 'Try experimental features before they are fully stable.',
                      ar: 'جرّب الميزات التجريبية قبل أن تصبح مستقرة بالكامل.',
                      de: 'Experimentelle Funktionen vor ihrer finalen Stabilität testen.',
                      ru: 'Пробуйте экспериментальные функции до их полной стабилизации.',
                    ),
                    theme: theme,
                    trailing: Switch(
                      value: betaFeaturesEnabled,
                      onChanged: (value) {
                        ref
                            .read(betaFeaturesEnabledProvider.notifier)
                            .setValue(value);
                      },
                      activeThumbColor: AppTheme.primary,
                    ),
                  ),
                ],
              ),
              _SettingsSectionCard(
                title: l10n.aiSectionTitle,
                subtitle: l10n.settingsAiSubtitle,
                children: [
                  _SettingsTile(
                    icon: Icons.psychology_alt_outlined,
                    title: localizedText(
                      context,
                      en: 'Local AI',
                      ar: 'الذكاء المحلي',
                      de: 'Lokale KI',
                      ru: 'Локальный ИИ',
                    ),
                    subtitle: localizedText(
                      context,
                      en: aiEnabled
                          ? 'Use on-device AI for chat and note refinement.'
                          : 'Run the app without local AI work or model prompts.',
                      ar: aiEnabled
                          ? 'استخدم الذكاء المحلي للدردشة وتنقيح الملاحظات.'
                          : 'استخدم التطبيق بدون عمل ذكاء محلي أو طلبات تنزيل النماذج.',
                      de: aiEnabled
                          ? 'Lokale KI für Chat und Notizverfeinerung auf dem Gerät nutzen.'
                          : 'Die App ohne lokale KI-Arbeit oder Modellabfragen verwenden.',
                      ru: aiEnabled
                          ? 'Использовать локальный ИИ на устройстве для чата и улучшения заметок.'
                          : 'Использовать приложение без локальной ИИ-работы и запросов на модели.',
                    ),
                    theme: theme,
                    trailing: Switch(
                      value: aiEnabled,
                      onChanged: aiModePhase == AiModePhase.disabling ||
                              aiModePhase == AiModePhase.enabling
                          ? null
                          : (value) => _handleLocalAiToggle(
                                context,
                                ref,
                                value: value,
                              ),
                      activeThumbColor: AppTheme.primary,
                    ),
                  ),
                  _SettingsTile(
                    icon: Icons.memory_outlined,
                    title: l10n.aiSettingsTitle,
                    subtitle: '$currentAiModelLabel - $selectedBackendLabel',
                    theme: theme,
                    onTap: () => context.push('/settings/ai'),
                  ),
                ],
              ),
              _SettingsSectionCard(
                title: localizedText(
                  context,
                  en: 'Safety',
                  ar: 'الأمان',
                  de: 'Sicherheit',
                  ru: 'Безопасность',
                ),
                subtitle: localizedText(
                  context,
                  en: 'Thermal protection and local runtime safety',
                  ar: 'الحماية الحرارية وأمان التشغيل المحلي',
                  de: 'Thermoschutz und Sicherheit der lokalen Laufzeit',
                  ru: 'Термозащита и безопасность локальной среды',
                ),
                children: [
                  _SettingsTile(
                    icon: Icons.device_thermostat_rounded,
                    title: localizedText(
                      context,
                      en: 'Thermal & Safety',
                      ar: 'الحرارة والأمان',
                      de: 'Thermal & Sicherheit',
                      ru: 'Температура и безопасность',
                    ),
                    subtitle: localizedText(
                      context,
                      en: 'Cooling, messages, and override controls',
                      ar: 'التبريد والرسائل وعناصر التحكم في التجاوز',
                      de: 'Abkühlung, Hinweise und Übersteuerung',
                      ru: 'Охлаждение, сообщения и управление обходом',
                    ),
                    theme: theme,
                    onTap: () => context.push('/settings/thermal'),
                  ),
                ],
              ),
              _SettingsSectionCard(
                title: l10n.dataManagementSectionTitle,
                subtitle: l10n.settingsDataSubtitle,
                children: [
                  _SettingsTile(
                    icon: Icons.backup_outlined,
                    title: l10n.settingsBackupsTitle,
                    subtitle: l10n.settingsBackupsSubtitle,
                    theme: theme,
                    onTap: () => _openBackupManager(context),
                  ),
                  _SettingsTile(
                    icon: Icons.file_upload_outlined,
                    title: l10n.settingsImportTitle,
                    subtitle: l10n.settingsImportSubtitle,
                    theme: theme,
                    onTap: () => _openNoteImport(context),
                  ),
                  _SettingsTile(
                    icon: Icons.build_circle_outlined,
                    title: l10n.settingsMaintenanceTitle,
                    subtitle: l10n.settingsMaintenanceSubtitle,
                    theme: theme,
                    iconColor: AppTheme.primary,
                    onTap: () => _showMaintenanceToolsDialog(
                      context,
                      ref,
                      aiQualityReviewEligibility: aiQualityReviewEligibility,
                    ),
                  ),
                ],
              ),
              _SettingsSectionCard(
                title: l10n.aboutSectionTitle,
                subtitle: l10n.settingsAboutSubtitle,
                children: [
                  _SettingsTile(
                    icon: Icons.info_outline,
                    title: l10n.appTitle,
                    subtitle: l10n.settingsVersionLabel,
                    theme: theme,
                    onTap: () => _showAboutDialog(
                      context,
                      currentAiModelLabel: currentAiModelLabel,
                      selectedBackendLabel: selectedBackendLabel,
                    ),
                  ),
                  _SettingsTile(
                    icon: Icons.privacy_tip_outlined,
                    title: l10n.settingsPrivacyTitle,
                    subtitle: l10n.settingsPrivacyPlannedSubtitle,
                    theme: theme,
                    onTap: () => _showPlannedSettingDialog(
                      context,
                      title: l10n.settingsPrivacyTitle,
                      message: l10n.settingsPrivacyPlannedMessage,
                    ),
                  ),
                ],
              ),
            ];
            return ListView(
              padding: EdgeInsets.fromLTRB(
                padding.left,
                8,
                padding.right,
                padding.bottom,
              ),
              children: [
                _buildResponsiveSettingsSections(
                  sectionCards,
                  availableWidth: availableWidth,
                  textScale: textScale,
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildResponsiveSettingsSections(
    List<Widget> sections, {
    required double availableWidth,
    required double textScale,
  }) {
    const gap = 18.0;
    final minCardWidth = textScale > 1.2 ? 420.0 : 340.0;
    const maxColumns = 3;
    final columns = math.max(
      1,
      math.min(
        maxColumns,
        ((availableWidth + gap) / (minCardWidth + gap)).floor(),
      ),
    );
    final cardWidth = (availableWidth - gap * (columns - 1)) / columns;

    return Wrap(
      spacing: gap,
      runSpacing: gap,
      children: [
        for (final section in sections)
          SizedBox(
            width: cardWidth,
            child: section,
          ),
      ],
    );
  }

  Future<void> _handleLocalAiToggle(
    BuildContext context,
    WidgetRef ref, {
    required bool value,
  }) async {
    final service = ref.read(aiModeTransitionServiceProvider);
    try {
      if (value) {
        await service.enableAi();
      } else {
        final confirmed = await _confirmDisableLocalAi(context);
        if (confirmed != true || !context.mounted) {
          return;
        }
        await service.disableAi();
      }
    } catch (_) {
      if (!context.mounted) {
        return;
      }
      AppTopNotification.show(
        context,
        message: localizedText(
          context,
          en: 'Could not update the Local AI setting right now.',
          ar: 'تعذر تحديث إعداد الذكاء المحلي الآن.',
          de: 'Die Einstellung für lokale KI konnte gerade nicht aktualisiert werden.',
          ru: 'Не удалось сейчас обновить настройку локального ИИ.',
        ),
        tone: AppTopNotificationTone.error,
      );
    }
  }

  Future<bool?> _confirmDisableLocalAi(BuildContext context) {
    return showDialog<bool>(
      context: context,
      builder: (dialogContext) => AppDialogShell(
        title: localizedText(
          dialogContext,
          en: 'Turn off Local AI?',
          ar: 'إيقاف الذكاء المحلي؟',
          de: 'Lokale KI ausschalten?',
          ru: 'Выключить локальный ИИ?',
        ),
        icon: Icons.psychology_alt_outlined,
        maxWidth: 460,
        maxHeight: 280,
        child: Column(
          mainAxisSize: MainAxisSize.max,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: SingleChildScrollView(
                child: Text(
                  localizedText(
                    dialogContext,
                    en: 'Notes, tasks, routines, suggestions, and chat history stay available. New AI work, startup warmup, and model prompts stop. Any model download already in progress keeps running.',
                    ar: 'ستبقى الملاحظات والمهام والروتين والاقتراحات وسجل المحادثة متاحة. سيتوقف عمل الذكاء الجديد والتهيئة عند البدء وطلبات تنزيل النماذج. أي تنزيل نموذج بدأ بالفعل سيستمر.',
                    de: 'Notizen, Aufgaben, Routinen, Vorschläge und Chatverlauf bleiben verfügbar. Neue KI-Arbeit, Start-Warmup und Modellabfragen stoppen. Ein bereits laufender Modelldownload läuft weiter.',
                    ru: 'Заметки, задачи, рутины, предложения и история чата останутся доступными. Новая работа ИИ, стартовый прогрев и запросы модели остановятся. Уже начатая загрузка модели продолжит выполняться.',
                  ),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(false),
                  child: Text(appL10n(context).commonCancel),
                ),
                const SizedBox(width: 12),
                FilledButton(
                  onPressed: () => Navigator.of(dialogContext).pop(true),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppTheme.primary,
                    foregroundColor: Colors.black,
                  ),
                  child: Text(
                    localizedText(
                      dialogContext,
                      en: 'Turn Off',
                      ar: 'إيقاف',
                      de: 'Ausschalten',
                      ru: 'Выключить',
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _showPlannedSettingDialog(
    BuildContext context, {
    required String title,
    required String message,
  }) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AppDialogShell(
        title: title,
        icon: Icons.schedule_rounded,
        maxWidth: 440,
        maxHeight: 260,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(message),
            const SizedBox(height: 18),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                style: FilledButton.styleFrom(
                  backgroundColor: AppTheme.primary,
                  foregroundColor: Colors.black,
                ),
                child: Text(appL10n(context).commonOk),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showAboutDialog(
    BuildContext context, {
    required String currentAiModelLabel,
    required String selectedBackendLabel,
  }) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AppDialogShell(
        title: appL10n(context).appTitle,
        icon: Icons.info_outline_rounded,
        maxWidth: 440,
        maxHeight: 360,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                localizedText(
                  context,
                  en:
                      'QtO keeps notes, tasks, routines, and AI processing local on the device.',
                  ar:
                      'يحفظ QtO الملاحظات والمهام والروتين ومعالجة الذكاء محليًا على الجهاز.',
                  de:
                      'QtO speichert Notizen, Aufgaben, Routinen und die KI-Verarbeitung lokal auf dem Gerät.',
                  ru:
                      'QtO хранит заметки, задачи, рутины и обработку ИИ локально на устройстве.',
                ),
              ),
              const SizedBox(height: 12),
              Text(
                localizedText(
                  context,
                  en: 'Version: $mindFlowAppVersion ($mindFlowBuildStamp)',
                  ar: 'الإصدار: $mindFlowAppVersion ($mindFlowBuildStamp)',
                  de: 'Version: $mindFlowAppVersion ($mindFlowBuildStamp)',
                  ru: 'Версия: $mindFlowAppVersion ($mindFlowBuildStamp)',
                ),
              ),
              const SizedBox(height: 4),
              Text(
                localizedText(
                  context,
                  en: 'Local AI: $currentAiModelLabel',
                  ar: 'الذكاء المحلي: $currentAiModelLabel',
                  de: 'Lokale KI: $currentAiModelLabel',
                  ru: 'Локальный ИИ: $currentAiModelLabel',
                ),
              ),
              const SizedBox(height: 4),
              Text(
                localizedText(
                  context,
                  en: 'Current backend: $selectedBackendLabel',
                  ar: 'الواجهة الحالية: $selectedBackendLabel',
                  de: 'Aktuelles Backend: $selectedBackendLabel',
                  ru: 'Текущий бэкенд: $selectedBackendLabel',
                ),
              ),
              const SizedBox(height: 18),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppTheme.primary,
                    foregroundColor: Colors.black,
                  ),
                  child: Text(appL10n(context).commonOk),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showClearDataDialog(BuildContext context, WidgetRef ref) {
    showDialog(
      context: context,
      builder: (dialogContext) {
        return AppDialogShell(
          title: appL10n(context).settingsClearAllDataConfirmTitle,
          icon: Icons.delete_forever_outlined,
          maxWidth: 480,
          maxHeight: 320,
          bodyPadding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(appL10n(context).settingsClearAllDataConfirmMessage),
                const SizedBox(height: 18),
                OverflowBar(
                  alignment: MainAxisAlignment.end,
                  spacing: 8,
                  overflowSpacing: 8,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(dialogContext),
                      child: Text(appL10n(context).commonCancel),
                    ),
                    FilledButton(
                      onPressed: () async {
                        Navigator.pop(dialogContext);
                        final confirmed = await _showFinalClearDataConfirm(
                          context,
                        );
                        if (!confirmed) {
                          return;
                        }
                        final db = ref.read(databaseProvider);
                        await db.delete(db.notes).go();
                        await db.delete(db.tasks).go();
                        await db.delete(db.routineItems).go();
                        await db.delete(db.routineLogs).go();
                        await db.delete(db.aiJobs).go();
                        await db.delete(db.aiSuggestions).go();
                        await db.delete(db.eventSuggestions).go();
                        await db.delete(db.aiRuntimeEvents).go();
                        await db.delete(db.aiRuntimeSelections).go();
                        await db.delete(db.aiRuntimeProfiles).go();
                        await db.delete(db.aiModelLibrary).go();
                        await ref
                            .read(appDiagnosticsServiceProvider)
                            .clearTemporaryDiagnostics();

                        if (context.mounted) {
                          AppTopNotification.show(
                            context,
                            message:
                                appL10n(context).settingsClearAllDataSuccess,
                            tone: AppTopNotificationTone.success,
                          );
                        }
                      },
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.redAccent,
                        foregroundColor: Colors.white,
                      ),
                      child: Text(appL10n(context).commonContinue),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showMaintenanceToolsDialog(
    BuildContext context,
    WidgetRef ref, {
    required AiQualityReviewEligibility? aiQualityReviewEligibility,
  }) {
    final l10n = appL10n(context);
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AppDialogShell(
          title: l10n.settingsMaintenanceTitle,
          icon: Icons.build_circle_outlined,
          maxWidth: 560,
          maxHeight: 760,
          child: SingleChildScrollView(
            child: Column(
              children: [
                _DebugActionTile(
                  icon: Icons.bug_report_outlined,
                  title: l10n.settingsExportDiagnosticsTitle,
                  subtitle: l10n.settingsExportDiagnosticsSubtitle,
                  onTap: () {
                    Navigator.pop(dialogContext);
                    unawaited(_exportDiagnosticsLog(context, ref));
                  },
                ),
                Divider(
                  height: 1,
                  color: AppTheme.borderColorFor(context, opacity: 0.72),
                ),
                _DebugActionTile(
                  icon: Icons.cleaning_services_outlined,
                  title: l10n.settingsClearDiagnosticsTitle,
                  subtitle: l10n.settingsClearDiagnosticsSubtitle,
                  onTap: () {
                    Navigator.pop(dialogContext);
                    unawaited(_clearDiagnostics(context, ref));
                  },
                ),
                if (!kReleaseMode || aiQualityReviewEligibility != null) ...[
                  Divider(
                    height: 1,
                    color: AppTheme.borderColorFor(context, opacity: 0.72),
                  ),
                  _DebugActionTile(
                    icon: Icons.rate_review_outlined,
                    title: l10n.settingsExportAiQualityReviewTitle,
                    subtitle: _aiQualityReviewSubtitle(
                      context,
                      aiQualityReviewEligibility,
                    ),
                    onTap: () {
                      Navigator.pop(dialogContext);
                      unawaited(
                        _confirmAndExportAiQualityReview(context, ref),
                      );
                    },
                  ),
                ],
                if (!kReleaseMode) ...[
                  Divider(
                    height: 1,
                    color: AppTheme.borderColorFor(context, opacity: 0.72),
                  ),
                  _DebugActionTile(
                    icon: Icons.science_outlined,
                    title: l10n.settingsAiScenarioToolsTitle,
                    subtitle: l10n.settingsAiScenarioToolsSubtitle,
                    onTap: () {
                      Navigator.pop(dialogContext);
                      _showAiScenarioToolsDialog(context, ref);
                    },
                  ),
                ],
                Divider(
                  height: 20,
                  color: AppTheme.borderColorFor(context, opacity: 0.72),
                ),
                _DebugActionTile(
                  icon: Icons.delete_forever_outlined,
                  title: l10n.settingsClearAllDataTitle,
                  subtitle: l10n.settingsClearAllDataSubtitle,
                  iconColor: Colors.redAccent,
                  onTap: () {
                    Navigator.pop(dialogContext);
                    _showClearDataDialog(context, ref);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showAiScenarioToolsDialog(BuildContext context, WidgetRef ref) {
    final l10n = appL10n(context);
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AppDialogShell(
          title: l10n.settingsAiScenarioToolsTitle,
          icon: Icons.science_outlined,
          maxWidth: 560,
          maxHeight: 720,
          child: SingleChildScrollView(
            child: Column(
              children: [
                for (final mode in const <AiScenarioRunMode>[
                  AiScenarioRunMode.actionRecallSmoke,
                  AiScenarioRunMode.smokeSequential,
                  AiScenarioRunMode.coverageSequential,
                  AiScenarioRunMode.coverageRepeated,
                  AiScenarioRunMode.loadWaves,
                ]) ...[
                  _DebugActionTile(
                    tileKey: ValueKey<String>(
                      'ai-scenario-${mode.analyticsValue}',
                    ),
                    icon: _scenarioIcon(mode),
                    title: mode.settingsTitle,
                    subtitle: mode.settingsSubtitle,
                    onTap: () {
                      Navigator.pop(dialogContext);
                      unawaited(_runAiScenarioTest(context, ref, mode: mode));
                    },
                  ),
                  if (mode != AiScenarioRunMode.loadWaves)
                    Divider(
                      height: 1,
                      color: AppTheme.borderColorFor(context, opacity: 0.72),
                    ),
                ],
                Divider(
                  height: 20,
                  color: AppTheme.borderColorFor(context, opacity: 0.72),
                ),
                _DebugActionTile(
                  icon: Icons.cleaning_services_outlined,
                  title: l10n.settingsScenarioCleanupTitle,
                  subtitle: l10n.settingsScenarioCleanupSubtitle,
                  iconColor: Colors.redAccent,
                  onTap: () {
                    Navigator.pop(dialogContext);
                    unawaited(_cleanupAiScenarioNotes(context, ref));
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showLanguagePicker(
    BuildContext context,
    WidgetRef ref,
    Locale? current,
  ) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        final l10n = appL10n(dialogContext);
        return AppDialogShell(
          title: l10n.chooseLanguageTitle,
          icon: Icons.language_outlined,
          maxWidth: 420,
          maxHeight: 420,
          bodyPadding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _LanguageOption(
                label: l10n.languageSystemDefault,
                isSelected: current == null,
                onTap: () {
                  ref.read(appLocaleProvider.notifier).setLocale(null);
                  Navigator.pop(dialogContext);
                },
              ),
              for (final locale in supportedAppLocales)
                _LanguageOption(
                  label: appLocaleLabel(dialogContext, locale),
                  isSelected: current?.languageCode == locale.languageCode,
                  onTap: () {
                    ref.read(appLocaleProvider.notifier).setLocale(locale);
                    Navigator.pop(dialogContext);
                  },
                ),
            ],
          ),
        );
      },
    );
  }

  Future<bool> _showFinalClearDataConfirm(BuildContext context) async {
    return showGuardedMathConfirmationDialog(
      context,
      message: appL10n(context).settingsFinalConfirmationMessage,
      confirmLabel: appL10n(context).settingsDeleteEverythingAction,
    );
  }

  void _openBackupManager(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (context) => const BackupManagerDialog(),
    );
  }

  void _openNoteImport(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (context) => const NoteImportDialog(),
    );
  }

  Future<void> _exportDiagnosticsLog(
      BuildContext context, WidgetRef ref) async {
    AppTopNotification.show(
      context,
      message: localizedText(
        context,
        en: 'Preparing temporary diagnostics export...',
        ar: 'جارٍ تجهيز تصدير التشخيصات المؤقتة...',
        de: 'Temporärer Diagnoseexport wird vorbereitet...',
        ru: 'Подготавливается временный экспорт диагностики...',
      ),
      tone: AppTopNotificationTone.info,
    );

    try {
      final diagnostics = ref.read(appDiagnosticsServiceProvider);
      final activeModel = ref.read(aiRuntimeActiveModelProvider).valueOrNull;
      final runtimeSelection = ref.read(aiRuntimeSelectionProvider).valueOrNull;
      final currentAiModelLabel = ref.read(currentAiModelLabelProvider);
      final selectedBackend = runtimeSelection == null
          ? null
          : AiBackendType.fromValue(runtimeSelection.selectedBackend);
      await diagnostics.logEvent(
        scope: 'diagnostics',
        event: 'export_requested',
        data: <String, Object?>{
          'currentAiModelLabel': currentAiModelLabel,
          'deviceKey': ref.read(aiRuntimeManagerProvider).deviceKey,
          'selectedBackend': runtimeSelection?.selectedBackend,
          'selectedBackendLabel': selectedBackend == null
              ? 'CPU (llama.cpp)'
              : selectedBackend.label,
          'activeModelId': activeModel?.modelId,
          'activeModelDisplayName': activeModel?.displayName,
          'activeModelFileName': activeModel?.modelFileName,
          'activeModelQuantization': activeModel?.quantization,
          'activeModelInstallSource': activeModel?.installSource,
          'activeModelInstallState': activeModel?.installState,
          'activeModelExpectedSizeBytes': activeModel?.expectedSizeBytes,
          'activeModelInstalledPath': activeModel?.installedPath,
        },
      );
      final exportPath = await diagnostics.exportCombinedLog();
      final shared = await ref.read(platformShareServiceProvider).shareFile(
            filePath: exportPath,
            mimeType: 'text/markdown',
            subject: localizedText(
              context,
              en: 'QtO diagnostics export',
              ar: 'تصدير تشخيصات QtO',
              de: 'QtO-Diagnoseexport',
              ru: 'Экспорт диагностики QtO',
            ),
            text: localizedText(
              context,
              en: 'Temporary diagnostics export for debugging AI/UI regressions.',
              ar: 'تصدير تشخيصات مؤقت لتتبّع أخطاء الذكاء والواجهة.',
              de:
                  'Temporärer Diagnoseexport zum Prüfen von KI- und UI-Regressionen.',
              ru:
                  'Временный экспорт диагностики для проверки регрессий ИИ и интерфейса.',
            ),
            chooserTitle: localizedText(
              context,
              en: 'Export diagnostics log',
              ar: 'تصدير سجل التشخيص',
              de: 'Diagnoseprotokoll exportieren',
              ru: 'Экспорт журнала диагностики',
            ),
          );

      if (!context.mounted) {
        return;
      }
      AppTopNotification.show(
        context,
        message: shared
            ? localizedText(
                context,
                en: 'Diagnostics export is ready and the share sheet is open.',
                ar: 'تصدير التشخيص جاهز وورقة المشاركة مفتوحة.',
                de:
                    'Der Diagnoseexport ist bereit und das Teilen-Menü ist geöffnet.',
                ru: 'Экспорт диагностики готов, и окно общего доступа открыто.',
              )
            : localizedText(
                context,
                en: 'Diagnostics export saved to:\n$exportPath',
                ar: 'تم حفظ تصدير التشخيص في:\n$exportPath',
                de: 'Diagnoseexport gespeichert unter:\n$exportPath',
                ru: 'Экспорт диагностики сохранён в:\n$exportPath',
              ),
        tone: AppTopNotificationTone.success,
        duration: const Duration(seconds: 5),
      );
    } catch (error) {
      if (!context.mounted) {
        return;
      }
      AppTopNotification.show(
        context,
        message: localizedText(
          context,
          en: 'Failed to export diagnostics log: $error',
          ar: 'تعذّر تصدير سجل التشخيص: $error',
          de: 'Diagnoseprotokoll konnte nicht exportiert werden: $error',
          ru: 'Не удалось экспортировать журнал диагностики: $error',
        ),
        tone: AppTopNotificationTone.error,
      );
    }
  }

  Future<void> _confirmAndExportAiQualityReview(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final eligibility =
        await ref.read(aiQualityReviewEligibilityProvider.future);
    if (!context.mounted) {
      return;
    }
    if (!eligibility.canExport) {
      await _showAiQualityReviewUnavailableDialog(
        context,
        eligibility: eligibility,
      );
      return;
    }
    final confirmed = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AppDialogShell(
            title: localizedText(
              context,
              en: 'Export AI Quality Review?',
              ar: 'تصدير مراجعة جودة الذكاء؟',
              de: 'KI-Qualitätsprüfung exportieren?',
              ru: 'Экспортировать проверку качества ИИ?',
            ),
            icon: Icons.rate_review_outlined,
            maxWidth: 520,
            maxHeight: 520,
            bodyPadding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Flexible(
                  child: SingleChildScrollView(
                    child: Text(
                      eligibility.scenarioOnlyExportAvailable
                          ? localizedText(
                              context,
                              en:
                                  'This creates a separate local report with raw note input, refined output, and AI suggestions for manual review. It is not part of diagnostics.\n\nNo reviewed real notes are available yet, so this export will include reviewed scenario-test notes for certification/debugging.\n\nEligible reviewed notes: ${eligibility.eligibleRealNoteCount}\nScenario-reviewed notes: ${eligibility.excludedScenarioNoteCount}',
                              ar:
                                  'ينشئ هذا تقريرًا محليًا منفصلًا يتضمن إدخال الملاحظة الخام والمخرجات المنقحة واقتراحات الذكاء للمراجعة اليدوية. هذا ليس جزءًا من التشخيصات.\n\nلا توجد ملاحظات حقيقية مُراجَعة متاحة بعد، لذلك سيشمل هذا التصدير ملاحظات سيناريو اختبار تمت مراجعتها لأغراض الاعتماد والتصحيح.\n\nالملاحظات المُراجَعة المؤهلة: ${eligibility.eligibleRealNoteCount}\nملاحظات السيناريو المُراجَعة: ${eligibility.excludedScenarioNoteCount}',
                              de:
                                  'Dadurch wird ein separater lokaler Bericht mit rohem Notizeingang, verfeinerter Ausgabe und KI-Vorschlägen für die manuelle Prüfung erstellt. Er gehört nicht zur Diagnose.\n\nEs sind noch keine geprüften echten Notizen verfügbar, daher enthält dieser Export geprüfte Szenario-Testnotizen für Zertifizierung und Debugging.\n\nGeeignete geprüfte Notizen: ${eligibility.eligibleRealNoteCount}\nGeprüfte Szenario-Notizen: ${eligibility.excludedScenarioNoteCount}',
                              ru:
                                  'Это создаст отдельный локальный отчёт с исходным текстом заметки, уточнённым результатом и предложениями ИИ для ручной проверки. Он не относится к диагностике.\n\nПока нет доступных проверенных реальных заметок, поэтому этот экспорт будет содержать проверенные сценарные заметки для сертификации и отладки.\n\nПодходящие проверенные заметки: ${eligibility.eligibleRealNoteCount}\nПроверенные заметки сценария: ${eligibility.excludedScenarioNoteCount}',
                            )
                          : localizedText(
                              context,
                              en:
                                  'This creates a separate local report with raw note input, refined output, and AI suggestions for manual review. It is not part of diagnostics.\n\nEligible reviewed notes: ${eligibility.eligibleRealNoteCount}'
                                  '${eligibility.excludedScenarioNoteCount > 0 ? '\nScenario-reviewed notes excluded from this export mode: ${eligibility.excludedScenarioNoteCount}' : ''}',
                              ar:
                                  'ينشئ هذا تقريرًا محليًا منفصلًا يتضمن إدخال الملاحظة الخام والمخرجات المنقحة واقتراحات الذكاء للمراجعة اليدوية. هذا ليس جزءًا من التشخيصات.\n\nالملاحظات المُراجَعة المؤهلة: ${eligibility.eligibleRealNoteCount}'
                                  '${eligibility.excludedScenarioNoteCount > 0 ? '\nملاحظات السيناريو المُراجَعة المستبعدة من هذا التصدير: ${eligibility.excludedScenarioNoteCount}' : ''}',
                              de:
                                  'Dadurch wird ein separater lokaler Bericht mit rohem Notizeingang, verfeinerter Ausgabe und KI-Vorschlägen für die manuelle Prüfung erstellt. Er gehört nicht zur Diagnose.\n\nGeeignete geprüfte Notizen: ${eligibility.eligibleRealNoteCount}'
                                  '${eligibility.excludedScenarioNoteCount > 0 ? '\nGeprüfte Szenario-Notizen, die in diesem Exportmodus ausgeschlossen sind: ${eligibility.excludedScenarioNoteCount}' : ''}',
                              ru:
                                  'Это создаст отдельный локальный отчёт с исходным текстом заметки, уточнённым результатом и предложениями ИИ для ручной проверки. Он не относится к диагностике.\n\nПодходящие проверенные заметки: ${eligibility.eligibleRealNoteCount}'
                                  '${eligibility.excludedScenarioNoteCount > 0 ? '\nПроверенные заметки сценария, исключённые из этого режима экспорта: ${eligibility.excludedScenarioNoteCount}' : ''}',
                            ),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.of(dialogContext).pop(false),
                      child: Text(appL10n(context).commonCancel),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: () => Navigator.of(dialogContext).pop(true),
                      child: Text(
                        localizedText(
                          context,
                          en: 'Export',
                          ar: 'تصدير',
                          de: 'Exportieren',
                          ru: 'Экспорт',
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ) ??
        false;
    if (!confirmed || !context.mounted) {
      return;
    }
    await _exportAiQualityReview(context, ref);
  }

  Future<void> _exportAiQualityReview(
    BuildContext context,
    WidgetRef ref,
  ) async {
    AppTopNotification.show(
      context,
      message: localizedText(
        context,
        en: 'Preparing AI quality review export...',
        ar: 'جارٍ تجهيز تصدير مراجعة جودة الذكاء...',
        de: 'Export der KI-Qualitätsprüfung wird vorbereitet...',
        ru: 'Подготавливается экспорт проверки качества ИИ...',
      ),
      tone: AppTopNotificationTone.info,
    );

    try {
      final export =
          await ref.read(aiQualityReviewReportServiceProvider).exportReport();
      final shared = await ref.read(platformShareServiceProvider).shareFile(
            filePath: export.markdownPath,
            mimeType: 'text/markdown',
            subject: localizedText(
              context,
              en: 'QtO AI quality review',
              ar: 'مراجعة جودة الذكاء في QtO',
              de: 'QtO-KI-Qualitätsprüfung',
              ru: 'Проверка качества ИИ в QtO',
            ),
            text: localizedText(
              context,
              en:
                  'Local-only AI quality review export with raw note input/output for manual evaluation.',
              ar:
                  'تصدير محلي فقط لمراجعة جودة الذكاء مع مدخلات ومخرجات الملاحظة الخام للتقييم اليدوي.',
              de:
                  'Nur lokaler Export der KI-Qualitätsprüfung mit rohen Notizeingaben und -ausgaben zur manuellen Bewertung.',
              ru:
                  'Только локальный экспорт проверки качества ИИ с исходным вводом и выводом заметки для ручной оценки.',
            ),
            chooserTitle: localizedText(
              context,
              en: 'Export AI quality review',
              ar: 'تصدير مراجعة جودة الذكاء',
              de: 'KI-Qualitätsprüfung exportieren',
              ru: 'Экспорт проверки качества ИИ',
            ),
          );

      if (!context.mounted) {
        return;
      }
      AppTopNotification.show(
        context,
        message: shared
            ? localizedText(
                context,
                en:
                    'AI quality review export is ready for ${export.noteCount} note(s) and the share sheet is open.',
                ar:
                    'تصدير مراجعة جودة الذكاء جاهز لعدد ${export.noteCount} من الملاحظات وورقة المشاركة مفتوحة.',
                de:
                    'Der Export der KI-Qualitätsprüfung ist für ${export.noteCount} Notiz(en) bereit und das Teilen-Menü ist geöffnet.',
                ru:
                    'Экспорт проверки качества ИИ готов для ${export.noteCount} заметок, и окно общего доступа открыто.',
              )
            : localizedText(
                context,
                en:
                    'AI quality review export saved to:\n${export.markdownPath}',
                ar:
                    'تم حفظ تصدير مراجعة جودة الذكاء في:\n${export.markdownPath}',
                de:
                    'Export der KI-Qualitätsprüfung gespeichert unter:\n${export.markdownPath}',
                ru:
                    'Экспорт проверки качества ИИ сохранён в:\n${export.markdownPath}',
              ),
        tone: AppTopNotificationTone.success,
        duration: const Duration(seconds: 6),
      );
    } on StateError {
      final eligibility =
          await ref.read(aiQualityReviewEligibilityProvider.future);
      if (!context.mounted) {
        return;
      }
      await _showAiQualityReviewUnavailableDialog(
        context,
        eligibility: eligibility,
      );
    } catch (error) {
      if (!context.mounted) {
        return;
      }
      AppTopNotification.show(
        context,
        message: localizedText(
          context,
          en: 'Failed to export AI quality review: $error',
          ar: 'تعذّر تصدير مراجعة جودة الذكاء: $error',
          de: 'Die KI-Qualitätsprüfung konnte nicht exportiert werden: $error',
          ru: 'Не удалось экспортировать проверку качества ИИ: $error',
        ),
        tone: AppTopNotificationTone.error,
      );
    }
  }

  Future<void> _showAiQualityReviewUnavailableDialog(
    BuildContext context, {
    required AiQualityReviewEligibility eligibility,
  }) {
    return showDialog<void>(
      context: context,
      builder: (dialogContext) => AppDialogShell(
        title: localizedText(
          context,
          en: 'AI quality review unavailable',
          ar: 'مراجعة جودة الذكاء غير متاحة',
          de: 'KI-Qualitätsprüfung nicht verfügbar',
          ru: 'Проверка качества ИИ недоступна',
        ),
        icon: Icons.info_outline_rounded,
        maxWidth: 500,
        maxHeight: 420,
        bodyPadding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Flexible(
              child: SingleChildScrollView(
                child: Text(
                  localizedText(
                    context,
                    en:
                        'There are no reviewed notes to export yet.\n\n'
                        'Eligible reviewed notes: ${eligibility.eligibleRealNoteCount}\n'
                        'Scenario-reviewed notes: ${eligibility.excludedScenarioNoteCount}\n\n'
                        'Create or review at least one AI-processed note, or run a scenario test that completes AI review output.',
                    ar:
                        'لا توجد ملاحظات مُراجَعة لتصديرها بعد.\n\n'
                        'الملاحظات المُراجَعة المؤهلة: ${eligibility.eligibleRealNoteCount}\n'
                        'ملاحظات السيناريو المُراجَعة: ${eligibility.excludedScenarioNoteCount}\n\n'
                        'أنشئ أو راجع ملاحظة واحدة على الأقل تمت معالجتها بالذكاء، أو شغّل اختبار سيناريو يُكمل مخرجات مراجعة الذكاء.',
                    de:
                        'Es sind noch keine geprüften Notizen zum Exportieren vorhanden.\n\n'
                        'Geeignete geprüfte Notizen: ${eligibility.eligibleRealNoteCount}\n'
                        'Geprüfte Szenario-Notizen: ${eligibility.excludedScenarioNoteCount}\n\n'
                        'Erstelle oder prüfe mindestens eine KI-verarbeitete Notiz oder führe einen Szenariotest aus, der die KI-Prüfungsausgabe abschließt.',
                    ru:
                        'Пока нет проверенных заметок для экспорта.\n\n'
                        'Подходящие проверенные заметки: ${eligibility.eligibleRealNoteCount}\n'
                        'Проверенные заметки сценария: ${eligibility.excludedScenarioNoteCount}\n\n'
                        'Создайте или проверьте хотя бы одну заметку, обработанную ИИ, либо запустите сценарный тест, который завершит вывод проверки ИИ.',
                  ),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: Text(appL10n(context).commonOk),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _runAiScenarioTest(
    BuildContext context,
    WidgetRef ref, {
    required AiScenarioRunMode mode,
  }) async {
    final shouldWarnForGpuRun = mode.isCoverage || mode.isLoad;
    final backendUsage = shouldWarnForGpuRun
        ? await ref.read(aiRuntimeBackendUsageSnapshotProvider.future)
        : null;
    if (!context.mounted) {
      return;
    }
    if (shouldWarnForGpuRun &&
        backendUsage != null &&
        backendUsage.shouldWarnForLongScenario) {
      final action = await showDialog<String>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(
            localizedText(
              context,
              en:
                  mode.isLoad ? 'Run Load Test On GPU?' : 'Run Coverage On GPU?',
              ar:
                  mode.isLoad
                      ? 'تشغيل اختبار التحميل على المعالج الرسومي؟'
                      : 'تشغيل اختبار التغطية على المعالج الرسومي؟',
              de:
                  mode.isLoad
                      ? 'Lasttest auf der GPU ausführen?'
                      : 'Abdeckungstest auf der GPU ausführen?',
              ru:
                  mode.isLoad
                      ? 'Запустить тест нагрузки на GPU?'
                      : 'Запустить тест покрытия на GPU?',
            ),
          ),
          content: Text(
            localizedText(
              context,
              en:
                  'This run can stress the device if GPU note work stays active for the full scenario.\n\n'
                  'Selected backend: ${backendUsage.selectedBackend.label}\n'
                  'Manual override: ${backendUsage.manualOverrideBackend?.label ?? 'None'}\n'
                  'Effective note backend: ${backendUsage.effectiveNoteBackend.label}\n\n'
                  'CPU is safer for long certification or load runs on some devices.',
              ar:
                  'قد يجهد هذا التشغيل الجهاز إذا بقيت معالجة الملاحظات على المعالج الرسومي نشطة طوال السيناريو.\n\n'
                  'الواجهة المحددة: ${backendUsage.selectedBackend.label}\n'
                  'التجاوز اليدوي: ${backendUsage.manualOverrideBackend?.label ?? 'لا يوجد'}\n'
                  'واجهة الملاحظات الفعلية: ${backendUsage.effectiveNoteBackend.label}\n\n'
                  'المعالج المركزي أكثر أمانًا في بعض الأجهزة عند تشغيل اختبارات الاعتماد أو التحميل الطويلة.',
              de:
                  'Dieser Lauf kann das Gerät belasten, wenn die Notizverarbeitung auf der GPU während des gesamten Szenarios aktiv bleibt.\n\n'
                  'Gewähltes Backend: ${backendUsage.selectedBackend.label}\n'
                  'Manuelle Übersteuerung: ${backendUsage.manualOverrideBackend?.label ?? 'Keine'}\n'
                  'Effektives Notiz-Backend: ${backendUsage.effectiveNoteBackend.label}\n\n'
                  'Die CPU ist auf manchen Geräten für lange Zertifizierungs- oder Lastläufe sicherer.',
              ru:
                  'Этот запуск может нагрузить устройство, если обработка заметок на GPU останется активной на протяжении всего сценария.\n\n'
                  'Выбранный бэкенд: ${backendUsage.selectedBackend.label}\n'
                  'Ручное переопределение: ${backendUsage.manualOverrideBackend?.label ?? 'Нет'}\n'
                  'Фактический бэкенд заметок: ${backendUsage.effectiveNoteBackend.label}\n\n'
                  'На некоторых устройствах CPU безопаснее для длинных сертификационных или нагрузочных прогонов.',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop('cancel'),
              child: Text(appL10n(context).commonCancel),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop('switch_cpu'),
              child: Text(
                localizedText(
                  context,
                  en: 'Switch To CPU',
                  ar: 'التبديل إلى المعالج المركزي',
                  de: 'Zu CPU wechseln',
                  ru: 'Переключить на CPU',
                ),
              ),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop('continue'),
              child: Text(appL10n(context).commonContinue),
            ),
          ],
        ),
      );
      if (action == null || action == 'cancel' || !context.mounted) {
        return;
      }
      await ref.read(appDiagnosticsServiceProvider).logEvent(
        scope: 'ai.scenario',
        event: 'backend_user_choice',
        data: <String, Object?>{
          'mode': mode.analyticsValue,
          'choice': action,
          'selectedBackend': backendUsage.selectedBackend.value,
          'manualOverrideBackend': backendUsage.manualOverrideBackend?.value,
          'effectiveNoteBackend': backendUsage.effectiveNoteBackend.value,
        },
      );
      if (action == 'switch_cpu') {
        await ref.read(aiRuntimeManagerProvider).setManualOverride(
              AiBackendType.llamaCpu,
            );
      }
      if (!context.mounted) {
        return;
      }
    }

    AppTopNotification.show(
      context,
      message: mode.pendingMessage,
      tone: AppTopNotificationTone.info,
    );

    try {
      final export = await ref.read(aiNoteScenarioRunnerProvider).run(
            mode: mode,
          );
      final diagnosticsPath =
          await ref.read(appDiagnosticsServiceProvider).exportCombinedLog();
      if (!context.mounted) {
        return;
      }
      AppTopNotification.show(
        context,
        message: _scenarioExportBannerMessage(context, export),
        tone:
            export.passed == export.scenarioCount
                ? AppTopNotificationTone.success
                : AppTopNotificationTone.warning,
        duration: const Duration(seconds: 6),
      );
      await _showScenarioExportDetails(
        context,
        export,
        diagnosticsPath: diagnosticsPath,
      );
    } catch (error) {
      if (!context.mounted) {
        return;
      }
      AppTopNotification.show(
        context,
        message: localizedText(
          context,
          en: 'AI scenario test failed: $error',
          ar: 'فشل اختبار سيناريو الذكاء: $error',
          de: 'KI-Szenariotest fehlgeschlagen: $error',
          ru: 'Сценарный тест ИИ завершился ошибкой: $error',
        ),
        tone: AppTopNotificationTone.error,
      );
    }
  }

  String _scenarioExportBannerMessage(
    BuildContext context,
    AiScenarioRunExport export,
  ) {
    final hasFailures = export.passed != export.scenarioCount;
    return localizedText(
      context,
      en:
          hasFailures
              ? 'Scenario report exported with failures. Open details for saved file paths.'
              : 'Scenario report exported. Open details for saved file paths.',
      ar:
          hasFailures
              ? 'تم تصدير تقرير السيناريو مع حالات فشل. افتح التفاصيل لمسارات الملفات المحفوظة.'
              : 'تم تصدير تقرير السيناريو. افتح التفاصيل لمسارات الملفات المحفوظة.',
      de:
          hasFailures
              ? 'Der Szenariobericht wurde mit Fehlern exportiert. Öffne die Details für die gespeicherten Dateipfade.'
              : 'Der Szenariobericht wurde exportiert. Öffne die Details für die gespeicherten Dateipfade.',
      ru:
          hasFailures
              ? 'Отчёт сценария экспортирован с ошибками. Откройте детали, чтобы увидеть сохранённые пути файлов.'
              : 'Отчёт сценария экспортирован. Откройте детали, чтобы увидеть сохранённые пути файлов.',
    );
  }

  Future<void> _showScenarioExportDetails(
    BuildContext context,
    AiScenarioRunExport export, {
    required String diagnosticsPath,
  }) {
    return showDialog<void>(
      context: context,
      builder:
          (dialogContext) => AppDialogShell(
            title: localizedText(
              context,
              en: 'Scenario export details',
              ar: 'تفاصيل تصدير السيناريو',
              de: 'Details zum Szenarioexport',
              ru: 'Детали экспорта сценария',
            ),
            icon: Icons.description_outlined,
            maxWidth: 520,
            maxHeight: 520,
            bodyPadding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    localizedText(
                      context,
                      en:
                          '${export.passed}/${export.scenarioCount} passed in ${export.mode}.',
                      ar:
                          'نجح ${export.passed} من ${export.scenarioCount} في ${export.mode}.',
                      de:
                          '${export.passed}/${export.scenarioCount} bestanden in ${export.mode}.',
                      ru:
                          '${export.passed}/${export.scenarioCount} успешно в режиме ${export.mode}.',
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    localizedText(
                      context,
                      en: 'Report path',
                      ar: 'مسار التقرير',
                      de: 'Berichtspfad',
                      ru: 'Путь к отчёту',
                    ),
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 6),
                  SelectableText(export.markdownPath),
                  const SizedBox(height: 14),
                  Text(
                    localizedText(
                      context,
                      en: 'Diagnostics path',
                      ar: 'مسار التشخيص',
                      de: 'Diagnosepfad',
                      ru: 'Путь к диагностике',
                    ),
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 6),
                  SelectableText(diagnosticsPath),
                  const SizedBox(height: 18),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () => Navigator.of(dialogContext).pop(),
                      child: Text(
                        localizedText(
                          context,
                          en: 'Close',
                          ar: 'إغلاق',
                          de: 'Schließen',
                          ru: 'Закрыть',
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
    );
  }

  Future<void> _clearDiagnostics(
    BuildContext context,
    WidgetRef ref,
  ) async {
    try {
      await ref.read(appDiagnosticsServiceProvider).clearTemporaryDiagnostics();
      if (!context.mounted) {
        return;
      }
      AppTopNotification.show(
        context,
        message: localizedText(
          context,
          en: 'Temporary diagnostics were cleared.',
          ar: 'تم مسح سجلات التشخيص المؤقتة.',
          de: 'Temporäre Diagnosedaten wurden gelöscht.',
          ru: 'Временные диагностические данные удалены.',
        ),
        tone: AppTopNotificationTone.success,
      );
    } catch (error) {
      if (!context.mounted) {
        return;
      }
      AppTopNotification.show(
        context,
        message: localizedText(
          context,
          en: 'Failed to clear diagnostics: $error',
          ar: 'تعذّر مسح التشخيصات: $error',
          de: 'Diagnosedaten konnten nicht gelöscht werden: $error',
          ru: 'Не удалось очистить диагностику: $error',
        ),
        tone: AppTopNotificationTone.error,
      );
    }
  }

  Future<void> _cleanupAiScenarioNotes(
    BuildContext context,
    WidgetRef ref,
  ) async {
    try {
      final deleted =
          await ref.read(aiNoteScenarioRunnerProvider).cleanupScenarioNotes();
      if (!context.mounted) {
        return;
      }
      AppTopNotification.show(
        context,
        message: localizedText(
          context,
          en: 'Removed $deleted synthetic scenario notes.',
          ar: 'تمت إزالة $deleted ملاحظات سيناريو اصطناعية.',
          de: '$deleted synthetische Szenario-Notizen wurden entfernt.',
          ru: 'Удалено $deleted синтетических сценарных заметок.',
        ),
        tone: AppTopNotificationTone.success,
      );
    } catch (error) {
      if (!context.mounted) {
        return;
      }
      AppTopNotification.show(
        context,
        message: localizedText(
          context,
          en: 'Failed to clean scenario notes: $error',
          ar: 'تعذّر تنظيف ملاحظات السيناريو: $error',
          de: 'Szenario-Notizen konnten nicht bereinigt werden: $error',
          ru: 'Не удалось очистить сценарные заметки: $error',
        ),
        tone: AppTopNotificationTone.error,
      );
    }
  }

  String _aiQualityReviewSubtitle(
    BuildContext context,
    AiQualityReviewEligibility? eligibility,
  ) {
    if (eligibility == null) {
      return localizedText(
        context,
        en: 'Checking reviewed-note eligibility...',
        ar: 'جارٍ التحقق من أهلية الملاحظات المُراجَعة...',
        de: 'Berechtigung für geprüfte Notizen wird geprüft...',
        ru: 'Проверяется доступность проверенных заметок...',
      );
    }
    if (!eligibility.canExport) {
      return localizedText(
        context,
        en: 'No reviewed notes available yet',
        ar: 'لا توجد ملاحظات مُراجَعة متاحة بعد',
        de: 'Noch keine geprüften Notizen verfügbar',
        ru: 'Пока нет доступных проверенных заметок',
      );
    }
    if (eligibility.scenarioOnlyExportAvailable) {
      return localizedText(
        context,
        en:
            'Scenario-reviewed notes available: ${eligibility.excludedScenarioNoteCount}',
        ar:
            'ملاحظات سيناريو مُراجَعة متاحة: ${eligibility.excludedScenarioNoteCount}',
        de:
            'Geprüfte Szenario-Notizen verfügbar: ${eligibility.excludedScenarioNoteCount}',
        ru:
            'Доступны проверенные заметки сценария: ${eligibility.excludedScenarioNoteCount}',
      );
    }
    return eligibility.excludedScenarioNoteCount > 0
        ? localizedText(
            context,
            en:
                'Eligible reviewed notes: ${eligibility.eligibleRealNoteCount} - Scenario-reviewed notes: ${eligibility.excludedScenarioNoteCount}',
            ar:
                'الملاحظات المُراجَعة المؤهلة: ${eligibility.eligibleRealNoteCount} - ملاحظات السيناريو المُراجَعة: ${eligibility.excludedScenarioNoteCount}',
            de:
                'Geeignete geprüfte Notizen: ${eligibility.eligibleRealNoteCount} - Geprüfte Szenario-Notizen: ${eligibility.excludedScenarioNoteCount}',
            ru:
                'Подходящие проверенные заметки: ${eligibility.eligibleRealNoteCount} - Проверенные заметки сценария: ${eligibility.excludedScenarioNoteCount}',
          )
        : localizedText(
            context,
            en:
                'Eligible reviewed notes: ${eligibility.eligibleRealNoteCount}',
            ar:
                'الملاحظات المُراجَعة المؤهلة: ${eligibility.eligibleRealNoteCount}',
            de:
                'Geeignete geprüfte Notizen: ${eligibility.eligibleRealNoteCount}',
            ru:
                'Подходящие проверенные заметки: ${eligibility.eligibleRealNoteCount}',
          );
  }

  IconData _scenarioIcon(AiScenarioRunMode mode) {
    return switch (mode) {
      AiScenarioRunMode.actionRecallSmoke =>
        Icons.playlist_add_check_circle_outlined,
      AiScenarioRunMode.smokeSequential => Icons.science_outlined,
      AiScenarioRunMode.coverageSequential => Icons.speed_outlined,
      AiScenarioRunMode.coverageRepeated => Icons.fact_check_outlined,
      AiScenarioRunMode.loadWaves => Icons.bolt_outlined,
    };
  }
}

class _ThemeSettingsTile extends StatelessWidget {
  const _ThemeSettingsTile({
    required this.title,
    required this.subtitle,
    required this.theme,
    required this.selector,
  });

  final String title;
  final String subtitle;
  final ThemeData theme;
  final Widget selector;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: AppTheme.softSurfaceColor(context),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: AppTheme.borderColorFor(context, opacity: 0.82),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 54,
                    height: 54,
                    decoration: BoxDecoration(
                      color: AppTheme.cardSurfaceColor(context),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Icon(
                      Icons.dark_mode_outlined,
                      color: AppTheme.mutedTextColor(context, opacity: 0.94),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: theme.textTheme.bodyLarge?.copyWith(
                            color: theme.colorScheme.onSurface,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: AppTheme.mutedTextColor(
                              context,
                              opacity: 0.86,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              selector,
            ],
          ),
        ),
      ),
    );
  }
}

class _SettingsSectionCard extends StatelessWidget {
  const _SettingsSectionCard({
    required this.title,
    required this.subtitle,
    required this.children,
  });

  final String title;
  final String subtitle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppTheme.panelSurfaceColor(context),
        borderRadius: BorderRadius.circular(26),
        border: Border.all(
          color: AppTheme.borderColorFor(context, opacity: 0.88),
        ),
        boxShadow: AppTheme.panelShadow(context),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.8,
                    color: AppTheme.mutedTextColor(context, opacity: 0.78),
                  ),
            ),
            const SizedBox(height: 8),
            Text(
              subtitle,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppTheme.mutedTextColor(context, opacity: 0.82),
                    height: 1.35,
                  ),
            ),
            const SizedBox(height: 10),
            ...children,
          ],
        ),
      ),
    );
  }
}

class _SettingsTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final ThemeData theme;
  final Widget? trailing;
  final Color? iconColor;
  final VoidCallback? onTap;

  const _SettingsTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.theme,
    this.trailing,
    this.iconColor,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: AppTheme.softSurfaceColor(context),
        borderRadius: BorderRadius.circular(22),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(22),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: AppTheme.borderColorFor(context, opacity: 0.82),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: AppTheme.cardSurfaceColor(context),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: AppTheme.borderColorFor(context, opacity: 0.72),
                    ),
                  ),
                  child: Icon(
                    icon,
                    color: iconColor ??
                        theme.colorScheme.onSurface.withValues(alpha: 0.76),
                    size: 20,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: theme.colorScheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        style: TextStyle(
                          color: theme.colorScheme.onSurface
                              .withValues(alpha: 0.58),
                          fontSize: 13,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                trailing ??
                    Icon(
                      Icons.chevron_right_rounded,
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.3),
                    ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DebugActionTile extends StatelessWidget {
  const _DebugActionTile({
    this.tileKey,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.iconColor,
  });

  final Key? tileKey;
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final resolvedIconColor =
        iconColor ?? AppTheme.mutedTextColor(context, opacity: 0.94);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: tileKey,
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppTheme.softSurfaceColor(context),
                  borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                ),
                child: Icon(icon, color: resolvedIconColor, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: AppTheme.mutedTextColor(context, opacity: 0.86),
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: AppTheme.mutedTextColor(context, opacity: 0.8),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LanguageOption extends StatelessWidget {
  const _LanguageOption({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accent =
        isSelected ? AppTheme.primary : Theme.of(context).colorScheme.onSurface;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
        child: Row(
          children: [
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
                color: AppTheme.primary,
                size: 20,
              ),
          ],
        ),
      ),
    );
  }
}

