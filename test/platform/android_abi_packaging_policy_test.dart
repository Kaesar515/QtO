import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Android packaging excludes unsupported 32-bit native ABIs', () async {
    final appGradle = await File('android/app/build.gradle').readAsString();

    expect(appGradle, contains('abiFilters "arm64-v8a"'));
    expect(appGradle, contains('"lib/armeabi-v7a/**"'));
    expect(appGradle, contains('"lib/x86/**"'));
    expect(appGradle, contains('"lib/x86_64/**"'));
    expect(appGradle, contains('if (!includeX8664)'));
  });
}
