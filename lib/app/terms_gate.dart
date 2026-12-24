import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mind_flow/app/legal_copy.dart';
import 'package:mind_flow/l10n/app_localizations.dart';
import 'package:mind_flow/theme/app_theme.dart';
import 'package:mind_flow/ui/state/locale_preferences.dart';
import 'package:shared_preferences/shared_preferences.dart';

const termsKey = 'legal.acceptedTerms';
const termsVersion = '2026-12-24';
const providerDetails =
    'Ali Ajib · QtO\nc/o Federsitz Marcel Schütte\nGraefenhainweg 7A, 30519 Hannover, DE\nsupport@qtoapp.de';

bool hasCurrentTerms(SharedPreferences prefs) =>
    prefs.get(termsKey) == termsVersion;

String legalTitle(BuildContext context) =>
    legalCopy[Localizations.localeOf(context).languageCode]!.title;

void showLegalDocuments(BuildContext context) {
  Navigator.of(context, rootNavigator: true).push(
    MaterialPageRoute<void>(builder: (_) => const LegalDocuments()),
  );
}

class TermsGate extends StatefulWidget {
  const TermsGate(
      {super.key, required this.preferences, required this.onAccepted});
  final SharedPreferences preferences;
  final Future<void> Function() onAccepted;

  @override
  State<TermsGate> createState() => _TermsGateState();
}

class _TermsGateState extends State<TermsGate> {
  late Locale? locale = localeFromPreference(
      widget.preferences.getString(appLocalePreferenceKey));
  bool saving = false;
  bool failed = false;

  Future<void> accept() async {
    if (saving) return;
    setState(() {
      saving = true;
      failed = false;
    });
    try {
      if (!await widget.preferences.setString(termsKey, termsVersion)) {
        throw StateError('Terms were not saved');
      }
    } catch (_) {
      if (mounted)
        setState(() {
          saving = false;
          failed = true;
        });
      return;
    }
    if (mounted) await widget.onAccepted();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        locale: locale,
        supportedLocales: supportedAppLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: LegalDocuments(
          onAccept: accept,
          busy: saving,
          failed: failed,
          onLanguage: (value) => setState(() => locale = Locale(value)),
        ),
      );
}

class LegalDocuments extends StatelessWidget {
  const LegalDocuments(
      {super.key,
      this.onAccept,
      this.onLanguage,
      this.busy = false,
      this.failed = false});
  final VoidCallback? onAccept;
  final ValueChanged<String>? onLanguage;
  final bool busy;
  final bool failed;

  @override
  Widget build(BuildContext context) {
    final language = Localizations.localeOf(context).languageCode;
    final copy = legalCopy[language]!;
    final theme = Theme.of(context);
    return Directionality(
      textDirection: language == 'ar' ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('QtO'),
          actions: [
            if (onLanguage != null)
              PopupMenuButton<String>(
                icon: const Icon(Icons.language),
                onSelected: busy ? null : onLanguage,
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'en', child: Text('English')),
                  PopupMenuItem(value: 'de', child: Text('Deutsch')),
                  PopupMenuItem(value: 'ar', child: Text('العربية')),
                  PopupMenuItem(value: 'ru', child: Text('Русский')),
                ],
              ),
          ],
        ),
        body: SafeArea(
            child: Center(
                child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: SingleChildScrollView(
            key: ValueKey(language),
            padding: const EdgeInsets.all(22),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(copy.terms, style: theme.textTheme.headlineSmall),
                  const Text(termsVersion),
                  const SizedBox(height: 16),
                  if (onAccept != null) ...[
                    Text(copy.intro, style: theme.textTheme.titleMedium),
                    const SizedBox(height: 16),
                  ],
                  SelectableText(copy.body, style: theme.textTheme.bodyLarge),
                  const SizedBox(height: 18),
                  ExpansionTile(
                    key: const ValueKey('privacy'),
                    initiallyExpanded: onAccept == null,
                    title: Text(copy.privacy),
                    children: [
                      SelectableText(copy.notice,
                          style: theme.textTheme.bodyLarge)
                    ],
                  ),
                  const SizedBox(height: 16),
                  const SelectableText(providerDetails,
                      textDirection: TextDirection.ltr),
                  if (onAccept != null) ...[
                    const SizedBox(height: 24),
                    if (failed)
                      Semantics(
                          liveRegion: true,
                          child: Text(copy.error,
                              style:
                                  TextStyle(color: theme.colorScheme.error))),
                    if (busy) const LinearProgressIndicator(),
                    FilledButton(
                        key: const ValueKey('accept'),
                        onPressed: busy ? null : onAccept,
                        child: Text(copy.accept)),
                    TextButton(
                        key: const ValueKey('decline'),
                        onPressed: busy ? null : () => SystemNavigator.pop(),
                        child: Text(copy.decline)),
                  ],
                ]),
          ),
        ))),
      ),
    );
  }
}
