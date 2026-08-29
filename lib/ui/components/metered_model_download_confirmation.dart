import 'package:flutter/material.dart';
import 'package:mind_flow/ai/model_presentation.dart';
import 'package:mind_flow/l10n/app_l10n.dart';
import 'package:mind_flow/platform/android_managed_model_download_bridge.dart';
import 'package:mind_flow/ui/components/app_dialog_shell.dart';

class ManagedModelDownloadNetworkDecision {
  const ManagedModelDownloadNetworkDecision({
    required this.proceed,
    required this.allowMetered,
  });

  static const canceled = ManagedModelDownloadNetworkDecision(
    proceed: false,
    allowMetered: false,
  );
  static const unmetered = ManagedModelDownloadNetworkDecision(
    proceed: true,
    allowMetered: false,
  );
  static const meteredConfirmed = ManagedModelDownloadNetworkDecision(
    proceed: true,
    allowMetered: true,
  );

  final bool proceed;
  final bool allowMetered;
}

Future<ManagedModelDownloadNetworkDecision> confirmManagedModelDownloadNetwork(
  BuildContext context, {
  required AndroidManagedModelDownloadBridge bridge,
  required String modelDisplayName,
  required int expectedSizeBytes,
}) async {
  var isMetered = false;
  try {
    isMetered = await bridge.isActiveNetworkMetered();
  } catch (_) {
    isMetered = true;
  }
  if (!isMetered) {
    return ManagedModelDownloadNetworkDecision.unmetered;
  }
  if (!context.mounted) {
    return ManagedModelDownloadNetworkDecision.canceled;
  }

  final confirmed = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) => AppDialogShell(
      title: localizedText(
        dialogContext,
        en: 'Use mobile data?',
        ar: 'هل تريد استخدام بيانات الهاتف؟',
        de: 'Mobile Daten verwenden?',
        ru: 'Использовать мобильный интернет?',
      ),
      icon: Icons.signal_cellular_alt_rounded,
      maxWidth: 460,
      maxHeight: 330,
      bodyPadding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            localizedText(
              dialogContext,
              en: '$modelDisplayName needs ${formatManagedModelSizeGb(expectedSizeBytes)}. You are using mobile data or another metered network. Your provider may charge you.',
              ar: 'يحتاج $modelDisplayName إلى ${formatManagedModelSizeGb(expectedSizeBytes)}. أنت تستخدم بيانات الهاتف أو شبكة محدودة أخرى، وقد تفرض شركة الاتصالات رسوماً.',
              de: '$modelDisplayName benötigt ${formatManagedModelSizeGb(expectedSizeBytes)}. Du verwendest mobile Daten oder ein anderes getaktetes Netzwerk. Dein Anbieter kann dafür Gebühren berechnen.',
              ru: 'Для $modelDisplayName требуется ${formatManagedModelSizeGb(expectedSizeBytes)}. Используется мобильная или другая тарифицируемая сеть. Оператор может взимать плату.',
            ),
          ),
          const SizedBox(height: 12),
          Text(
            localizedText(
              dialogContext,
              en: 'This approval applies only to this download. Downloads while roaming remain blocked.',
              ar: 'تنطبق هذه الموافقة على هذا التنزيل فقط. تظل التنزيلات أثناء التجوال محظورة.',
              de: 'Diese Zustimmung gilt nur für diesen Download. Downloads im Roaming bleiben gesperrt.',
              ru: 'Разрешение действует только для этой загрузки. Загрузки в роуминге останутся заблокированы.',
            ),
          ),
          const Spacer(),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: Text(
                  localizedText(
                    dialogContext,
                    en: 'Cancel',
                    ar: 'إلغاء',
                    de: 'Abbrechen',
                    ru: 'Отмена',
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: Text(
                  localizedText(
                    dialogContext,
                    en: 'Use mobile data',
                    ar: 'استخدام بيانات الهاتف',
                    de: 'Mobile Daten verwenden',
                    ru: 'Использовать мобильный интернет',
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );

  return confirmed == true
      ? ManagedModelDownloadNetworkDecision.meteredConfirmed
      : ManagedModelDownloadNetworkDecision.canceled;
}
