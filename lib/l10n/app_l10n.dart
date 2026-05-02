import 'package:flutter/widgets.dart';
import 'package:mind_flow/l10n/app_localizations.dart';
import 'package:mind_flow/l10n/app_localizations_en.dart';

AppLocalizations appL10n(BuildContext context) {
  return AppLocalizations.of(context) ?? AppLocalizationsEn();
}

String localizedText(
  BuildContext context, {
  required String en,
  String? ar,
  String? de,
  String? ru,
}) {
  switch (Localizations.localeOf(context).languageCode) {
    case 'ar':
      return ar ?? en;
    case 'de':
      return de ?? en;
    case 'ru':
      return ru ?? en;
    default:
      return en;
  }
}

bool isArabicLocale(BuildContext context) {
  return Localizations.localeOf(context).languageCode == 'ar';
}
