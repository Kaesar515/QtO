import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const _applicationId = 'de.qtoapp.qto';
const _formerApplicationId = 'com.mindflow.mind_flow';

void main() {
  test('Android uses the permanent QtO application identity', () async {
    final appGradle = await File('android/app/build.gradle').readAsString();
    final manifest =
        await File('android/app/src/main/AndroidManifest.xml').readAsString();

    expect(appGradle, contains('namespace = "$_applicationId"'));
    expect(appGradle, contains('applicationId = "$_applicationId"'));
    expect(appGradle, isNot(contains(_formerApplicationId)));
    expect(
      manifest,
      contains(r'android:authorities="${applicationId}.fileprovider"'),
    );

    for (final className in <String>[
      'AiBackgroundDrainService',
      'MainActivity',
      'ManagedModelDownloadBridge',
      'ReminderReceiver',
      'SplashActivity',
      'ThermalGuardBridge',
    ]) {
      final source = await File(
        'android/app/src/main/kotlin/de/qtoapp/qto/$className.kt',
      ).readAsString();
      expect(source, startsWith('package $_applicationId\n'));
    }
  });

  test('baseline profile targets the permanent QtO application identity',
      () async {
    final buildFile = await File(
      'android/baselineprofile/build.gradle.kts',
    ).readAsString();
    final generator = await File(
      'android/baselineprofile/src/main/kotlin/de/qtoapp/qto/'
      'baselineprofile/BaselineProfileGenerator.kt',
    ).readAsString();

    expect(
      buildFile,
      contains('namespace = "$_applicationId.baselineprofile"'),
    );
    expect(generator, startsWith('package $_applicationId.baselineprofile\n'));
    expect(
      generator,
      contains('private const val PACKAGE_NAME = "$_applicationId"'),
    );
    expect(generator, isNot(contains(_formerApplicationId)));
  });
}
