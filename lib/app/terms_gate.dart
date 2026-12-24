import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mind_flow/app/legal_copy.dart';
import 'package:mind_flow/l10n/app_localizations.dart';
import 'package:mind_flow/theme/app_theme.dart';
import 'package:mind_flow/ui/state/locale_preferences.dart';
import 'package:shared_preferences/shared_preferences.dart';

const termsKey = 'legal.acceptedTerms';
const termsVersion = '2026-12-24-r3';
const supportEmail = 'support@qtoapp.de';
const providerDetails =
    'Ali Ajib · QtO\nc/o Federsitz Marcel Schütte\nGraefenhainweg 7A, 30519 Hannover, DE\n$supportEmail';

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
      if (mounted) {
        setState(() {
          saving = false;
          failed = true;
        });
      }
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
          title: Text(onAccept == null ? 'QtO' : copy.welcome),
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
                    child: _ReviewPane(
                      key: ValueKey(language),
                      onAccept: onAccept,
                      busy: busy,
                      failed: failed,
                      content: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(copy.terms,
                                style: theme.textTheme.headlineSmall),
                            const Text(termsVersion),
                            const SizedBox(height: 16),
                            if (onAccept != null) ...[
                              Text(copy.intro,
                                  style: theme.textTheme.titleMedium),
                              const SizedBox(height: 16),
                            ],
                            SelectableText(copy.body,
                                style: theme.textTheme.bodyLarge),
                            const SizedBox(height: 18),
                            for (final entry in const {
                              'Notice': 'Base · Gemma 3 · Notice',
                              'terms': 'Base · Gemma Terms of Use',
                              'prohibited-use':
                                  'Base · Gemma Prohibited Use Policy',
                              'apache': 'Pro · Apache License 2.0',
                            }.entries)
                              ListTile(
                                title: Text(entry.value,
                                    textDirection: TextDirection.ltr),
                                trailing:
                                    const Icon(Icons.description_outlined),
                                onTap: () async {
                                  final text = await rootBundle.loadString(
                                      'assets/legal/${entry.key}.txt');
                                  if (!context.mounted) return;
                                  Navigator.of(context)
                                      .push(MaterialPageRoute<void>(
                                    builder: (_) => Scaffold(
                                      appBar: AppBar(title: Text(entry.value)),
                                      body: SafeArea(
                                          child: SingleChildScrollView(
                                        padding: const EdgeInsets.all(20),
                                        child: SelectableText(text,
                                            textDirection: TextDirection.ltr),
                                      )),
                                    ),
                                  ));
                                },
                              ),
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
                          ]),
                    )))),
      ),
    );
  }
}

class _ReviewPane extends StatefulWidget {
  const _ReviewPane(
      {super.key,
      required this.onAccept,
      required this.busy,
      required this.failed,
      required this.content});
  final VoidCallback? onAccept;
  final bool busy;
  final bool failed;
  final Widget content;

  @override
  State<_ReviewPane> createState() => _ReviewPaneState();
}

class _ReviewPaneState extends State<_ReviewPane> {
  bool reviewed = false;

  bool checkEnd(ScrollMetrics metrics, int depth) {
    if (depth == 0 && !reviewed && metrics.extentAfter <= 0.5) {
      setState(() => reviewed = true);
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final copy = legalCopy[Localizations.localeOf(context).languageCode]!;
    final document = SingleChildScrollView(
      primary: false,
      padding: const EdgeInsets.all(22),
      child: widget.content,
    );
    if (widget.onAccept == null) return document;
    return LayoutBuilder(
        builder: (context, bounds) => Column(children: [
              Expanded(
                  child: NotificationListener<ScrollMetricsNotification>(
                      onNotification: (n) => checkEnd(n.metrics, n.depth),
                      child: NotificationListener<ScrollNotification>(
                          onNotification: (n) => checkEnd(n.metrics, n.depth),
                          child: document))),
              const Divider(height: 1),
              ConstrainedBox(
                  constraints:
                      BoxConstraints(maxHeight: bounds.maxHeight * 0.5),
                  child: SingleChildScrollView(
                      primary: false,
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (!reviewed)
                              Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: Row(children: [
                                    const Icon(Icons.arrow_downward, size: 18),
                                    const SizedBox(width: 8),
                                    Expanded(child: Text(copy.hint))
                                  ])),
                            if (widget.failed)
                              Semantics(
                                  liveRegion: true,
                                  child: Text(copy.error,
                                      style: TextStyle(
                                          color: Theme.of(context)
                                              .colorScheme
                                              .error))),
                            if (widget.busy) const LinearProgressIndicator(),
                            Semantics(
                                liveRegion: true,
                                child: FilledButton(
                                    key: const ValueKey('accept'),
                                    style: FilledButton.styleFrom(
                                        backgroundColor: Colors.amber,
                                        foregroundColor: Colors.black),
                                    onPressed: reviewed && !widget.busy
                                        ? widget.onAccept
                                        : null,
                                    child: Text(copy.accept,
                                        textAlign: TextAlign.center))),
                            TextButton(
                                key: const ValueKey('decline'),
                                onPressed: widget.busy
                                    ? null
                                    : () => SystemNavigator.pop(),
                                child: Text(copy.decline)),
                          ])))
            ]));
  }
}
