import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('localized arb files keep parity with english and contain no corruption',
      () {
    final english = _readArbFile('lib/l10n/app_en.arb');
    final englishKeys = _messageKeys(english);
    const localeFiles = <String>[
      'lib/l10n/app_ar.arb',
      'lib/l10n/app_de.arb',
      'lib/l10n/app_ru.arb',
    ];

    for (final filePath in localeFiles) {
      final localized = _readArbFile(filePath);
      final localizedKeys = _messageKeys(localized);

      expect(
        localizedKeys,
        englishKeys,
        reason: '$filePath must match app_en.arb keys.',
      );

      final corruptedEntries = localized.entries.where((entry) {
        if (entry.key.startsWith('@')) {
          return false;
        }
        final value = entry.value;
        if (value is! String) {
          return false;
        }
        return _looksCorrupted(value);
      }).toList(growable: false);

      expect(
        corruptedEntries,
        isEmpty,
        reason:
            '$filePath still contains corrupted or fallback English strings: '
            '${corruptedEntries.map((entry) => entry.key).join(', ')}',
      );
    }
  });
}

Map<String, dynamic> _readArbFile(String path) {
  final file = File(path);
  expect(file.existsSync(), isTrue, reason: 'Missing ARB file: $path');
  return jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
}

Set<String> _messageKeys(Map<String, dynamic> arb) {
  return arb.keys
      .where((key) => !key.startsWith('@'))
      .toSet();
}

bool _looksCorrupted(String value) {
  const suspiciousFragments = <String>[
    '??',
    'Ã',
    '�',
    'f?r',
    'wÃ',
    'Gerat',
    'Men?',
    'Restore from file',
  ];
  return suspiciousFragments.any(value.contains);
}
