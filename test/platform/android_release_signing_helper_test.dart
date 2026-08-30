import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('signed AAB helper keeps release passwords ephemeral', () async {
    final helper = await File(
      'tools/build_signed_android_bundle.ps1',
    ).readAsString();

    expect(helper, contains('Read-Host \$Prompt -AsSecureString'));
    expect(helper, contains('build appbundle --release'));
    expect(helper, contains('SIGNED_AAB_BUILD_OK'));
    expect(helper, contains('Get-FileHash'));
    expect(helper, contains('-Dorg.gradle.daemon=false'));
    expect(helper, contains('finally {'));

    for (final variableName in <String>[
      'MINDFLOW_RELEASE_STORE_FILE',
      'MINDFLOW_RELEASE_STORE_PASSWORD',
      'MINDFLOW_RELEASE_KEY_ALIAS',
      'MINDFLOW_RELEASE_KEY_PASSWORD',
    ]) {
      expect(helper, contains(variableName));
    }

    expect(helper, isNot(contains('storePassword=')));
    expect(helper, isNot(contains('keyPassword=')));
  });

  test('Windows launcher invokes only the reviewed signing helper', () async {
    final launcher = await File(
      'tools/build_signed_android_bundle.cmd',
    ).readAsString();

    expect(launcher, contains('build_signed_android_bundle.ps1'));
    expect(launcher, contains('-NoProfile'));
    expect(launcher, contains('pause'));
    expect(launcher, isNot(contains('MINDFLOW_RELEASE_STORE_PASSWORD=')));
    expect(launcher, isNot(contains('MINDFLOW_RELEASE_KEY_PASSWORD=')));
  });
}
