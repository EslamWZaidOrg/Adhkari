#!/usr/bin/env bash
# Fails if the given APK requests the INTERNET permission, or the location in
# the background.
set -euo pipefail

apk="$1"
sdk="${ANDROID_HOME:?ANDROID_HOME is not set}"
aapt2="$(find "$sdk/build-tools" -name aapt2 | sort -V | tail -n 1)"

permissions="$("$aapt2" dump permissions "$apk")"
echo "$permissions"

if grep -q "android.permission.INTERNET" <<<"$permissions"; then
  echo "ERROR: $apk requests INTERNET" >&2
  exit 1
fi

if grep -q "android.permission.ACCESS_BACKGROUND_LOCATION" <<<"$permissions"; then
  echo "ERROR: $apk requests the location in the background" >&2
  exit 1
fi
