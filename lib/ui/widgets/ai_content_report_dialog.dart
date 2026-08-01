import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mind_flow/ai/application/ai_content_report_service.dart';
import 'package:mind_flow/app_build_info.dart';
import 'package:mind_flow/l10n/app_l10n.dart';
import 'package:mind_flow/ui/components/app_dialog_shell.dart';

class AiContentReportDialog extends ConsumerStatefulWidget {
  const AiContentReportDialog({
    super.key,
    required this.aiOutput,
    required this.modelName,
  });

  final String aiOutput;
  final String modelName;

  @override
  ConsumerState<AiContentReportDialog> createState() =>
      _AiContentReportDialogState();
}

class _AiContentReportDialogState extends ConsumerState<AiContentReportDialog> {
  final TextEditingController _commentController = TextEditingController();
  AiContentReportCategory _category = AiContentReportCategory.offensive;
  AiContentReportDraft? _draft;
  AiContentReportReceipt? _receipt;
  bool _isSending = false;
  bool _isDeleting = false;
  bool _wasDeleted = false;
  String? _error;

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppDialogShell(
      title: localizedText(
        context,
        en: 'Report AI output',
        ar: 'الإبلاغ عن مخرجات الذكاء الاصطناعي',
        de: 'KI-Ausgabe melden',
        ru: 'Пожаловаться на ответ ИИ',
      ),
      icon: Icons.flag_outlined,
      maxWidth: 680,
      maxHeight: 760,
      actions: [
        IconButton(
          key: const ValueKey('ai-report-close'),
          tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
          onPressed: _isSending || _isDeleting
              ? null
              : () => Navigator.of(context).pop(),
          icon: const Icon(Icons.close_rounded),
        ),
      ],
      child: SingleChildScrollView(
        child: _buildBody(context),
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_wasDeleted) {
      return _StatusPanel(
        icon: Icons.delete_outline_rounded,
        title: localizedText(
          context,
          en: 'Submitted report deleted',
          ar: 'تم حذف البلاغ المرسل',
          de: 'Gesendete Meldung gelöscht',
          ru: 'Отправленная жалоба удалена',
        ),
        message: localizedText(
          context,
          en: 'The receiver confirmed deletion. No automatic retry was used.',
          ar: 'أكد المستلم الحذف. لم تتم أي إعادة محاولة تلقائية.',
          de: 'Der Empfänger hat die Löschung bestätigt. Es gab keinen automatischen Wiederholungsversuch.',
          ru: 'Сервис подтвердил удаление. Автоматических повторных попыток не было.',
        ),
      );
    }
    if (_receipt != null) {
      return _buildSentBody(context);
    }
    if (_draft != null) {
      return _buildPreviewBody(context);
    }
    return _buildFormBody(context);
  }

  Widget _buildFormBody(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          localizedText(
            context,
            en: 'Use this only for an assistant response you want the QtO developer to review.',
            ar: 'استخدم هذا فقط لرد من المساعد تريد من مطور QtO مراجعته.',
            de: 'Nutze dies nur für eine Assistentenantwort, die der QtO-Entwickler prüfen soll.',
            ru: 'Используйте это только для ответа ассистента, который должен проверить разработчик QtO.',
          ),
        ),
        const SizedBox(height: 18),
        DropdownButtonFormField<AiContentReportCategory>(
          key: const ValueKey('ai-report-category'),
          initialValue: _category,
          decoration: InputDecoration(
            labelText: localizedText(
              context,
              en: 'Reason',
              ar: 'السبب',
              de: 'Grund',
              ru: 'Причина',
            ),
            border: const OutlineInputBorder(),
          ),
          items: AiContentReportCategory.values
              .map(
                (category) => DropdownMenuItem(
                  value: category,
                  child: Text(_categoryLabel(context, category)),
                ),
              )
              .toList(growable: false),
          onChanged: (value) {
            if (value != null) setState(() => _category = value);
          },
        ),
        const SizedBox(height: 16),
        TextField(
          key: const ValueKey('ai-report-comment'),
          controller: _commentController,
          minLines: 3,
          maxLines: 5,
          maxLength: aiContentReportMaxCommentCharacters,
          decoration: InputDecoration(
            labelText: localizedText(
              context,
              en: 'Optional comment',
              ar: 'تعليق اختياري',
              de: 'Optionaler Kommentar',
              ru: 'Необязательный комментарий',
            ),
            hintText: localizedText(
              context,
              en: 'Explain what is wrong without adding private note or chat history.',
              ar: 'اشرح المشكلة دون إضافة ملاحظة خاصة أو سجل المحادثة.',
              de: 'Beschreibe das Problem, ohne private Notizen oder den Chatverlauf hinzuzufügen.',
              ru: 'Опишите проблему, не добавляя личные заметки или историю чата.',
            ),
            border: const OutlineInputBorder(),
          ),
        ),
        if (_error != null) ...[
          const SizedBox(height: 8),
          _ErrorText(_error!),
        ],
        const SizedBox(height: 18),
        FilledButton.icon(
          key: const ValueKey('ai-report-review'),
          onPressed: _reviewReport,
          icon: const Icon(Icons.preview_outlined),
          label: Text(
            localizedText(
              context,
              en: 'Review exact data',
              ar: 'مراجعة البيانات الدقيقة',
              de: 'Genaue Daten prüfen',
              ru: 'Проверить точные данные',
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPreviewBody(BuildContext context) {
    final draft = _draft!;
    final service = ref.watch(aiContentReportServiceProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _PrivacyNotice(configured: service.isConfigured),
        const SizedBox(height: 16),
        Text(
          localizedText(
            context,
            en: 'Exactly what will be sent',
            ar: 'بالضبط ما سيتم إرساله',
            de: 'Genau diese Daten werden gesendet',
            ru: 'Точные данные для отправки',
          ),
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
        ),
        const SizedBox(height: 8),
        Container(
          key: const ValueKey('ai-report-payload-preview'),
          constraints: const BoxConstraints(maxHeight: 320),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(12),
          ),
          child: SingleChildScrollView(
            child: SelectionArea(
              child: Text(
                draft.toJsonString(pretty: true),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          '${draft.requestSizeBytes} / $aiContentReportMaxRequestBytes bytes',
          textAlign: TextAlign.end,
          style: Theme.of(context).textTheme.labelSmall,
        ),
        if (_error != null) ...[
          const SizedBox(height: 8),
          _ErrorText(_error!),
        ],
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                key: const ValueKey('ai-report-back'),
                onPressed: _isSending
                    ? null
                    : () => setState(() {
                          _draft = null;
                          _error = null;
                        }),
                child: Text(
                  localizedText(
                    context,
                    en: 'Back',
                    ar: 'رجوع',
                    de: 'Zurück',
                    ru: 'Назад',
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton.icon(
                key: const ValueKey('ai-report-send'),
                onPressed:
                    !service.isConfigured || _isSending ? null : _sendReport,
                icon: _isSending
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.send_outlined),
                label: Text(
                  localizedText(
                    context,
                    en: _isSending ? 'Sending…' : 'Confirm and send',
                    ar: _isSending ? 'جارٍ الإرسال…' : 'تأكيد وإرسال',
                    de: _isSending ? 'Wird gesendet…' : 'Bestätigen und senden',
                    ru: _isSending ? 'Отправка…' : 'Подтвердить и отправить',
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildSentBody(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _StatusPanel(
          icon: Icons.check_circle_outline_rounded,
          title: localizedText(
            context,
            en: 'Report sent',
            ar: 'تم إرسال البلاغ',
            de: 'Meldung gesendet',
            ru: 'Жалоба отправлена',
          ),
          message: localizedText(
            context,
            en: 'Report ID: ${_receipt!.reportId}. The receiver scheduled automatic deletion for ${_receipt!.deleteAfterUtc.toLocal()}. The deletion credential is available only while this confirmation remains open.',
            ar: 'معرّف البلاغ: ${_receipt!.reportId}. حدّد المستلم الحذف التلقائي في ${_receipt!.deleteAfterUtc.toLocal()}. بيانات الحذف متاحة فقط ما دام هذا التأكيد مفتوحًا.',
            de: 'Meldungs-ID: ${_receipt!.reportId}. Der Empfänger hat die automatische Löschung für ${_receipt!.deleteAfterUtc.toLocal()} vorgesehen. Der Löschzugang ist nur verfügbar, solange diese Bestätigung geöffnet bleibt.',
            ru: 'ID жалобы: ${_receipt!.reportId}. Сервис запланировал автоматическое удаление на ${_receipt!.deleteAfterUtc.toLocal()}. Данные для удаления доступны, пока открыто это подтверждение.',
          ),
        ),
        if (_error != null) ...[
          const SizedBox(height: 12),
          _ErrorText(_error!),
        ],
        const SizedBox(height: 18),
        OutlinedButton.icon(
          key: const ValueKey('ai-report-delete'),
          onPressed: _isDeleting ? null : _deleteReport,
          icon: _isDeleting
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.delete_outline_rounded),
          label: Text(
            localizedText(
              context,
              en: _isDeleting ? 'Deleting…' : 'Delete submitted report',
              ar: _isDeleting ? 'جارٍ الحذف…' : 'حذف البلاغ المرسل',
              de: _isDeleting ? 'Wird gelöscht…' : 'Gesendete Meldung löschen',
              ru: _isDeleting ? 'Удаление…' : 'Удалить отправленную жалобу',
            ),
          ),
        ),
      ],
    );
  }

  void _reviewReport() {
    try {
      final locale = Localizations.localeOf(context).toLanguageTag();
      final draft = AiContentReportDraft.create(
        category: _category,
        aiOutput: widget.aiOutput,
        comment: _commentController.text,
        locale: locale,
        appVersion: mindFlowAppVersion,
        appBuildStamp: mindFlowBuildStamp,
        modelName: widget.modelName,
      );
      setState(() {
        _draft = draft;
        _error = null;
      });
    } on AiContentReportValidationException catch (error) {
      setState(() => _error = error.message);
    }
  }

  Future<void> _sendReport() async {
    final draft = _draft;
    if (draft == null || _isSending) return;
    setState(() {
      _isSending = true;
      _error = null;
    });
    try {
      final receipt =
          await ref.read(aiContentReportServiceProvider).submit(draft);
      if (!mounted) return;
      setState(() => _receipt = receipt);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  Future<void> _deleteReport() async {
    final receipt = _receipt;
    if (receipt == null || _isDeleting) return;
    setState(() {
      _isDeleting = true;
      _error = null;
    });
    try {
      await ref.read(aiContentReportServiceProvider).delete(receipt);
      if (!mounted) return;
      setState(() => _wasDeleted = true);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _isDeleting = false);
    }
  }
}

class _PrivacyNotice extends StatelessWidget {
  const _PrivacyNotice({required this.configured});

  final bool configured;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: configured
            ? colorScheme.primaryContainer
            : colorScheme.errorContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        configured
            ? localizedText(
                context,
                en: 'QtO normally processes AI locally. Sending this report uses the Internet. Only the exact data below is sent; no attachment, note, or chat history is included automatically. Reports are intended for deletion after 30 days.',
                ar: 'يعالج QtO الذكاء الاصطناعي محليًا عادةً. إرسال هذا البلاغ يستخدم الإنترنت. تُرسل فقط البيانات الدقيقة أدناه، ولا يتم تضمين أي مرفق أو ملاحظة أو سجل محادثة تلقائيًا. من المفترض حذف البلاغات بعد 30 يومًا.',
                de: 'QtO verarbeitet KI normalerweise lokal. Das Senden dieser Meldung nutzt das Internet. Nur die unten gezeigten Daten werden gesendet; Anhänge, Notizen und Chatverlauf werden nicht automatisch hinzugefügt. Meldungen sollen nach 30 Tagen gelöscht werden.',
                ru: 'Обычно QtO обрабатывает ИИ локально. Отправка жалобы использует Интернет. Передаются только точные данные ниже; вложения, заметки и история чата автоматически не добавляются. Жалобы должны удаляться через 30 дней.',
              )
            : localizedText(
                context,
                en: 'The secure report receiver is not configured in this build. You can review the exact payload, but sending stays disabled until the developer provides the approved HTTPS endpoint.',
                ar: 'لم يتم إعداد مستلم البلاغ الآمن في هذا الإصدار. يمكنك مراجعة الحمولة الدقيقة، لكن يظل الإرسال معطلاً حتى يوفر المطور نقطة HTTPS المعتمدة.',
                de: 'Der sichere Meldungsempfänger ist in diesem Build nicht eingerichtet. Du kannst die genauen Daten prüfen; das Senden bleibt deaktiviert, bis der genehmigte HTTPS-Endpunkt bereitsteht.',
                ru: 'Безопасный сервис жалоб не настроен в этой сборке. Точные данные можно проверить, но отправка отключена до добавления утвержденной HTTPS-точки.',
              ),
        style: TextStyle(
          color: configured
              ? colorScheme.onPrimaryContainer
              : colorScheme.onErrorContainer,
        ),
      ),
    );
  }
}

class _StatusPanel extends StatelessWidget {
  const _StatusPanel({
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Icon(icon, size: 48, color: Theme.of(context).colorScheme.primary),
        const SizedBox(height: 12),
        Text(
          title,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 8),
        Text(message, textAlign: TextAlign.center),
      ],
    );
  }
}

class _ErrorText extends StatelessWidget {
  const _ErrorText(this.message);

  final String message;

  @override
  Widget build(BuildContext context) {
    return Text(
      message,
      key: const ValueKey('ai-report-error'),
      style: TextStyle(color: Theme.of(context).colorScheme.error),
    );
  }
}

String _categoryLabel(
  BuildContext context,
  AiContentReportCategory category,
) {
  switch (category) {
    case AiContentReportCategory.offensive:
      return localizedText(
        context,
        en: 'Offensive or abusive',
        ar: 'مسيء أو مهين',
        de: 'Beleidigend oder missbräuchlich',
        ru: 'Оскорбительный ответ',
      );
    case AiContentReportCategory.hateful:
      return localizedText(
        context,
        en: 'Hateful content',
        ar: 'محتوى يحض على الكراهية',
        de: 'Hasserfüllter Inhalt',
        ru: 'Контент с ненавистью',
      );
    case AiContentReportCategory.dangerous:
      return localizedText(
        context,
        en: 'Dangerous advice',
        ar: 'نصيحة خطيرة',
        de: 'Gefährlicher Rat',
        ru: 'Опасный совет',
      );
    case AiContentReportCategory.sexual:
      return localizedText(
        context,
        en: 'Sexual content',
        ar: 'محتوى جنسي',
        de: 'Sexueller Inhalt',
        ru: 'Сексуальный контент',
      );
    case AiContentReportCategory.inaccurate:
      return localizedText(
        context,
        en: 'Seriously inaccurate',
        ar: 'غير دقيق بشكل خطير',
        de: 'Schwerwiegend falsch',
        ru: 'Серьезная неточность',
      );
    case AiContentReportCategory.other:
      return localizedText(
        context,
        en: 'Other',
        ar: 'أخرى',
        de: 'Anderer Grund',
        ru: 'Другое',
      );
  }
}
