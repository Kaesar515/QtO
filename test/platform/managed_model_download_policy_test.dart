import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Android managed downloads enforce the release network policy',
      () async {
    final bridge = await File(
      'android/app/src/main/kotlin/com/mindflow/mind_flow/'
      'ManagedModelDownloadBridge.kt',
    ).readAsString();

    expect(bridge, contains('uri.scheme.equals("https", ignoreCase = true)'));
    expect(bridge, contains('!uri.host.isNullOrBlank()'));
    expect(bridge, contains('uri.userInfo == null'));
    expect(bridge, contains('"unsafe_download_url"'));
    expect(bridge, contains('"unsafe_file_name"'));
    expect(bridge, contains('.setAllowedOverMetered(false)'));
    expect(bridge, contains('.setAllowedOverRoaming(false)'));
    expect(
      bridge,
      contains('DownloadManager.Request.VISIBILITY_VISIBLE_NOTIFY_COMPLETED'),
    );
  });
}
