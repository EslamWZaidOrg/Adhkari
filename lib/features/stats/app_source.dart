/// Where this copy of the app came from, as one of a few coarse words for the
/// anonymous daily totals. Nothing finer leaves the phone.
library;

import 'package:adhkari/core/host.dart';
import 'package:adhkari/core/platform.dart';
import 'package:flutter/services.dart';

const _play = 'com.android.vending';

/// Other stores. Anything else that installs, a browser, a file manager, the
/// package installer or a messaging app, means the APK file.
const _stores = {
  'com.amazon.venezia',
  'com.sec.android.app.samsungapps',
  'com.huawei.appmarket',
  'com.hihonor.appmarket',
  'com.xiaomi.market',
  'com.xiaomi.mipicks',
  'com.oppo.market',
  'com.heytap.market',
  'com.bbk.appstore',
  'com.vivo.appstore',
  'com.transsion.phoenix',
  'com.apkpure.aegon',
  'cm.aptoide.pt',
  'org.fdroid.fdroid',
};

/// [raw] is the installing package on Android and the name of the receipt on
/// an iPhone; null when the phone names none.
String appSourceOf(String? raw, {required bool ios}) {
  if (ios) return raw == 'sandboxReceipt' ? 'testflight' : 'appstore';
  if (raw == _play) return 'play';
  return _stores.contains(raw) ? 'other' : 'apk';
}

/// 'unknown' when the phone cannot be asked.
Future<String> readAppSource(PlatformBridge platform) async {
  try {
    return appSourceOf(await platform.installSource(), ios: isIOS);
  } on PlatformException {
    return 'unknown';
  } on MissingPluginException {
    return 'unknown';
  }
}
