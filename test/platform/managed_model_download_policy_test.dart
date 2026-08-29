import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Android managed downloads enforce the release network policy',
      () async {
    final bridge = await File(
      'android/app/src/main/kotlin/de/qtoapp/qto/'
      'ManagedModelDownloadBridge.kt',
    ).readAsString();

    expect(bridge, contains('uri.scheme.equals("https", ignoreCase = true)'));
    expect(bridge, contains('!uri.host.isNullOrBlank()'));
    expect(bridge, contains('uri.userInfo == null'));
    expect(bridge, contains('"unsafe_download_url"'));
    expect(bridge, contains('"unsafe_file_name"'));
    expect(bridge, contains('"isActiveNetworkMetered"'));
    expect(bridge, contains('ConnectivityManager'));
    expect(bridge, contains('connectivityManager.isActiveNetworkMetered'));
    expect(
      bridge,
      contains('arguments?.get("allowMetered") as? Boolean ?: false'),
    );
    expect(bridge, contains('.setAllowedOverMetered(allowMetered)'));
    expect(bridge, contains('.setAllowedOverRoaming(false)'));
    expect(
      bridge,
      contains('DownloadManager.Request.VISIBILITY_VISIBLE_NOTIFY_COMPLETED'),
    );
  });
}
