import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:mind_flow/ai/application/ai_cooling_status.dart';
import 'package:mind_flow/ai/application/ai_thermal_guard.dart';
import 'package:mind_flow/l10n/app_l10n.dart';
import 'package:mind_flow/theme/app_theme.dart';
import 'package:mind_flow/ui/components/app_dialog_shell.dart';
import 'package:mind_flow/ui/components/app_top_notification.dart';
import 'package:mind_flow/ui/components/guarded_math_confirmation_dialog.dart';
import 'package:mind_flow/ui/state/ai_runtime_localizations.dart';
import 'package:mind_flow/ui/state/ai_thermal_guard_preferences.dart';

class ThermalSafetySettingsSection extends ConsumerWidget {
  const ThermalSafetySettingsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final thermalStateAsync = ref.watch(aiThermalGuardStateProvider);
    final thermalOverrideEnabled = ref.watch(aiThermalOverrideEnabledProvider);
    final thermalMessagesEnabled = ref.watch(aiThermalMessagesEnabledProvider);

    return _SettingsSectionCard(
      title: localizedText(
        context,
        en: 'Thermal & Safety',
        ar: 'الحرارة والأمان',
        de: 'Thermal & Sicherheit',
        ru: 'Температура и безопасность',
      ),
      child: thermalStateAsync.when(
        data: (thermalState) {
          final snapshot = thermalState.snapshot;
          final coolingStatus = buildAiCoolingStatus(thermalState: thermalState);
          final blockedUntil = thermalState.blockedUntil;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _thermalSummaryLine(context, thermalState, coolingStatus),
                style: theme.textTheme.bodyMedium,
              ),
              if (coolingStatus.message != null) ...[
                const SizedBox(height: 8),
                Text(
                  localizedAiCoolingMessage(context, coolingStatus)!,
                  style: theme.textTheme.bodySmall,
                ),
              ],
              if (blockedUntil != null) ...[
                const SizedBox(height: 4),
                Text(
                  localizedText(
                    context,
                    en:
                        'Cooling active until ${DateFormat.Hm().format(blockedUntil.toLocal())}.',
                    ar:
                        'التبريد نشط حتى ${DateFormat.Hm().format(blockedUntil.toLocal())}.',
                    de:
                        'Abkühlung aktiv bis ${DateFormat.Hm().format(blockedUntil.toLocal())}.',
                    ru:
                        'Охлаждение активно до ${DateFormat.Hm().format(blockedUntil.toLocal())}.',
                  ),
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Text(
                localizedText(
                  context,
                  en:
                      'Battery: ${snapshot.batteryTempC?.toStringAsFixed(1) ?? 'Unavailable'} C • ${snapshot.batteryLevel?.toString() ?? 'Unavailable'}%',
                  ar:
                      'البطارية: ${snapshot.batteryTempC?.toStringAsFixed(1) ?? 'غير متاح'} C • ${snapshot.batteryLevel?.toString() ?? 'غير متاح'}%',
                  de:
                      'Akku: ${snapshot.batteryTempC?.toStringAsFixed(1) ?? 'Nicht verfügbar'} C • ${snapshot.batteryLevel?.toString() ?? 'Nicht verfügbar'}%',
                  ru:
                      'Батарея: ${snapshot.batteryTempC?.toStringAsFixed(1) ?? 'Недоступно'} C • ${snapshot.batteryLevel?.toString() ?? 'Недоступно'}%',
                ),
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 4),
              Text(
                localizedText(
                  context,
                  en: 'Charging: ${snapshot.charging ? 'Yes' : 'No'}',
                  ar: 'الشحن: ${snapshot.charging ? 'نعم' : 'لا'}',
                  de: 'Laden: ${snapshot.charging ? 'Ja' : 'Nein'}',
                  ru: 'Зарядка: ${snapshot.charging ? 'Да' : 'Нет'}',
                ),
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 14),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                activeThumbColor: Colors.black,
                activeTrackColor: AppTheme.primary,
                title: Text(
                  localizedText(
                    context,
                    en: 'Show thermal messages',
                    ar: 'إظهار رسائل الحرارة',
                    de: 'Thermomeldungen anzeigen',
                    ru: 'Показывать термосообщения',
                  ),
                ),
                subtitle: Text(
                  localizedText(
                    context,
                    en: 'Show a short app message when AI must slow down or pause.',
                    ar: 'أظهر رسالة قصيرة عندما يحتاج الذكاء إلى الإبطاء أو التوقف.',
                    de:
                        'Zeigt eine kurze Meldung, wenn die KI langsamer werden oder pausieren muss.',
                    ru:
                        'Показывать короткое сообщение, когда ИИ нужно замедлиться или остановиться.',
                  ),
                ),
                value: thermalMessagesEnabled,
                onChanged: (value) => ref
                    .read(aiThermalMessagesEnabledProvider.notifier)
                    .setValue(value),
              ),
              const SizedBox(height: 8),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                activeTrackColor: Colors.orange.shade700,
                title: Text(
                  localizedText(
                    context,
                    en: 'Allow risky thermal override',
                    ar: 'السماح بتجاوز الحرارة المحفوف بالمخاطر',
                    de: 'Riskante Wärme-Übersteuerung erlauben',
                    ru: 'Разрешить рискованный обход термозащиты',
                  ),
                ),
                subtitle: Text(
                  localizedText(
                    context,
                    en:
                        'Manual AI can ignore warm and hot throttling. Critical protection stays on.',
                    ar:
                        'يمكن للذكاء اليدوي تجاهل التقييد عند الدفء والحرارة. تبقى الحماية الحرجة مفعلة.',
                    de:
                        'Manuelle KI kann Drosselungen bei warm/heiß ignorieren. Der kritische Schutz bleibt aktiv.',
                    ru:
                        'Ручной ИИ может игнорировать ограничения при тёплом и горячем состоянии. Критическая защита остаётся включённой.',
                  ),
                ),
                value: thermalOverrideEnabled,
                onChanged: (_) => _toggleThermalOverride(
                  context,
                  ref,
                  enabled: thermalOverrideEnabled,
                ),
              ),
            ],
          );
        },
        loading: () => const SizedBox(
          height: 48,
          child: Center(child: CircularProgressIndicator()),
        ),
        error: (_, __) => Text(
          localizedText(
            context,
            en: 'Thermal state is unavailable on this platform right now.',
            ar: 'حالة الحرارة غير متاحة على هذه المنصة حاليًا.',
            de: 'Der Wärmestatus ist auf dieser Plattform derzeit nicht verfügbar.',
            ru: 'Термосостояние сейчас недоступно на этой платформе.',
          ),
          style: theme.textTheme.bodySmall,
        ),
      ),
    );
  }

  Future<void> _toggleThermalOverride(
    BuildContext context,
    WidgetRef ref, {
    required bool enabled,
  }) async {
    if (enabled) {
      await ref.read(aiThermalOverrideEnabledProvider.notifier).setValue(false);
      if (context.mounted) {
        AppTopNotification.show(
          context,
          message: localizedText(
            context,
            en: 'Risky thermal override disabled.',
            ar: 'تم إيقاف تجاوز الحرارة المحفوف بالمخاطر.',
            de: 'Riskante Wärme-Übersteuerung deaktiviert.',
            ru: 'Рискованный обход термозащиты отключён.',
          ),
        );
      }
      return;
    }

    final firstConfirmed = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AppDialogShell(
            title: localizedText(
              dialogContext,
              en: 'Allow risky thermal override?',
              ar: 'السماح بتجاوز الحرارة المحفوف بالمخاطر؟',
              de: 'Riskante Wärme-Übersteuerung erlauben?',
              ru: 'Разрешить рискованный обход термозащиты?',
            ),
            icon: Icons.warning_amber_rounded,
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: Text(appL10n(dialogContext).commonCancel),
              ),
              FilledButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: Text(appL10n(dialogContext).commonContinue),
              ),
            ],
            maxWidth: 420,
            maxHeight: 320,
            child: Text(
              localizedText(
                dialogContext,
                en:
                    'This lets manual AI work ignore warm and hot thermal throttling. Critical heat protection still stays on.',
                ar:
                    'يسمح هذا للعمل اليدوي للذكاء بتجاهل خفض الأداء عند الدفء أو السخونة. تبقى الحماية الحرارية الحرجة مفعلة.',
                de:
                    'Damit kann manuelle KI-Arbeit die Drosselung bei warmem oder heißem Gerät ignorieren. Der kritische Hitzeschutz bleibt aktiv.',
                ru:
                    'Это позволяет ручной работе ИИ игнорировать ограничения при тёплом или горячем устройстве. Критическая защита от перегрева остаётся включённой.',
              ),
            ),
          ),
        ) ??
        false;
    if (!firstConfirmed || !context.mounted) {
      return;
    }

    final finalConfirmed = await showGuardedMathConfirmationDialog(
      context,
      message: localizedText(
        context,
        en:
            'Thermal override is for deliberate manual testing only. Critical heat protection still stays active.',
        ar:
            'تجاوز الحرارة مخصص للاختبار اليدوي المتعمد فقط. تبقى الحماية الحرارية الحرجة مفعلة.',
        de:
            'Die Wärme-Übersteuerung ist nur für gezielte manuelle Tests gedacht. Der kritische Hitzeschutz bleibt aktiv.',
        ru:
            'Обход термозащиты предназначен только для осознанного ручного тестирования. Критическая защита от перегрева остаётся включённой.',
      ),
      confirmLabel: localizedText(
        context,
        en: 'Allow risky override',
        ar: 'السماح بالتجاوز المحفوف بالمخاطر',
        de: 'Riskante Übersteuerung erlauben',
        ru: 'Разрешить рискованный обход',
      ),
      confirmBackgroundColor: Colors.orange.shade700,
    );
    if (!finalConfirmed || !context.mounted) {
      return;
    }

    await ref.read(aiThermalOverrideEnabledProvider.notifier).setValue(true);
    if (context.mounted) {
      AppTopNotification.show(
        context,
        message: localizedText(
          context,
          en: 'Risky thermal override enabled for manual AI work.',
          ar: 'تم تفعيل تجاوز الحرارة المحفوف بالمخاطر للعمل اليدوي للذكاء.',
          de: 'Riskante Wärme-Übersteuerung für manuelle KI-Arbeit aktiviert.',
          ru: 'Рискованный обход термозащиты включён для ручной работы ИИ.',
        ),
      );
    }
  }
}

class _SettingsSectionCard extends StatelessWidget {
  const _SettingsSectionCard({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppTheme.panelSurfaceColor(context),
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: AppTheme.borderColorFor(context, opacity: 0.88)),
        boxShadow: AppTheme.panelShadow(context),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );
  }
}

String _thermalSummaryLine(
  BuildContext context,
  AiThermalGuardState thermalState,
  AiCoolingStatus coolingStatus,
) {
  final snapshot = thermalState.snapshot;
  final statusName =
      snapshot.thermalStatusName == 'unknown' ? '' : ' (${snapshot.thermalStatusName})';
  if (coolingStatus.isVisible) {
    return localizedText(
      context,
      en: 'Current guard level: ${coolingStatus.label}$statusName',
      ar: 'مستوى الحماية الحالي: ${coolingStatus.label}$statusName',
      de: 'Aktuelle Schutzstufe: ${coolingStatus.label}$statusName',
      ru: 'Текущий уровень защиты: ${coolingStatus.label}$statusName',
    );
  }
  return localizedText(
    context,
    en: 'Current guard level: Normal$statusName',
    ar: 'مستوى الحماية الحالي: عادي$statusName',
    de: 'Aktuelle Schutzstufe: Normal$statusName',
    ru: 'Текущий уровень защиты: Нормальный$statusName',
  );
}
