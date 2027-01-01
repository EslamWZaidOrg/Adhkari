#!/usr/bin/env bash
# Runs tool/screenshot_tour.dart on an iPhone simulator and captures each screen
# it names. Fails when the app cannot finish the tour or a channel is missing.
set -euo pipefail

out="${1:-screenshots}"
log="$out/run.log"
mkdir -p "$out"

device="$(xcrun simctl list devices available -j |
  jq -r '[.devices | to_entries[] | select(.key | contains("iOS")) | .value[]
    | select(.name | test("^iPhone"))] | last | .udid')"
xcrun simctl boot "$device"
xcrun simctl bootstatus "$device" -b
# The first screenshot of a new simulator takes many seconds: get it over with,
# or the first screens are captured after the app has moved on.
xcrun simctl io "$device" screenshot "$out/warmup.png"
rm "$out/warmup.png"

flutter run -d "$device" -t tool/screenshot_tour.dart --flavor prod \
  </dev/null >"$log" 2>&1 &
runner=$!

taken=''
# The first build takes several minutes.
for _ in $(seq 1 900); do
  for name in $(grep -o 'TOUR [0-9][0-9]_[a-z_]*' "$log" | awk '{print $2}' || true); do
    case " $taken " in
      *" $name "*) ;;
      *)
        xcrun simctl io "$device" screenshot "$out/$name.png"
        taken="$taken $name"
        ;;
    esac
  done
  grep -q 'TOUR done\|TOUR-FAILED' "$log" && break
  kill -0 "$runner" 2>/dev/null || break
  sleep 1
done
kill "$runner" 2>/dev/null || true

cat "$log"
grep -q 'TOUR done' "$log" || { echo 'ERROR: the tour did not finish' >&2; exit 1; }
if grep -E 'MissingPluginException|Startup services failed|Sync failed|Unhandled Exception|EXCEPTION CAUGHT' "$log"; then
  echo 'ERROR: the app reported errors during the tour' >&2
  exit 1
fi
