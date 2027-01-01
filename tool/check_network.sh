#!/usr/bin/env bash
# Checks what the given APK may do on the network. INTERNET is allowed, for the
# online library, the news and push; ACCESS_NETWORK_STATE for Firebase Cloud
# Messaging. No other network permission, no cleartext traffic and no analytics,
# advertising or tracking library. Nor the location in the background.
set -euo pipefail

apk="$1"
sdk="${ANDROID_HOME:?ANDROID_HOME is not set}"
aapt2="$(find "$sdk/build-tools" -name aapt2 | sort -V | tail -n 1)"
failed=0

fail() {
  echo "ERROR: $apk $1" >&2
  failed=1
}

permissions="$("$aapt2" dump permissions "$apk")"
echo "$permissions"

extra='android\.permission\.(CHANGE_NETWORK_STATE|ACCESS_WIFI_STATE|CHANGE_WIFI_STATE|CHANGE_WIFI_MULTICAST_STATE|NEARBY_WIFI_DEVICES|BLUETOOTH[A-Z_]*|NFC)|com\.google\.android\.gms\.permission\.AD_ID'
if grep -Eq "$extra" <<<"$permissions"; then
  fail "asks for a network permission it does not need"
fi

if grep -q "android.permission.ACCESS_BACKGROUND_LOCATION" <<<"$permissions"; then
  fail "requests the location in the background"
fi

manifest="$("$aapt2" dump xmltree --file AndroidManifest.xml "$apk")"
if ! grep -Eq 'usesCleartextTraffic\(0x[0-9a-f]+\)=(false|\(type 0x12\)0x0)' <<<"$manifest"; then
  fail "does not forbid cleartext traffic"
fi

# Class names of the usual trackers, in the code of the app. Messaging brings the
# empty interface "analytics/connector", which does nothing without analytics.
trackers='com/google/firebase/analytics(/[a-z]+)?|com/google/android/gms/analytics|com/google/android/gms/measurement|com/google/firebase/crashlytics|com/crashlytics|io/sentry|com/appsflyer|com/adjust/sdk|com/mixpanel|com/amplitude|com/facebook/appevents|com/onesignal'
dex="$(unzip -p "$apk" 'classes*.dex' 2>/dev/null | grep -Eao "$trackers" | grep -vx 'com/google/firebase/analytics/connector' | sort -u || true)"
if [ -n "$dex" ]; then
  echo "$dex" >&2
  fail "contains an analytics library"
fi

exit "$failed"
