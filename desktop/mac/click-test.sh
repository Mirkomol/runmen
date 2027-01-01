#!/bin/sh
# Opens test copies of the Mac app and switches pages, searches, resizes and changes
# the language at random. Takes about a minute; run build.sh first.
# SEED=7 tries another order. SOURCES=folder tests other sources.
set -eu
cd "$(dirname "$0")/../.."

SEED=${SEED:-1}
SOURCES=${SOURCES:-desktop/mac}
work=$(mktemp -d)
ids=
finish() {
  for id in $ids; do defaults delete "$id" >/dev/null 2>&1 || true; done
  rm -rf "$work"
}
trap finish EXIT

ditto dist/mac/Runmen.app "$work/base.app"
swiftc -O -wmo -D CLICK_TEST -swift-version 5 -parse-as-library -target "$(uname -m)-apple-macos14.0" \
  -o "$work/base.app/Contents/MacOS/Runmen" "$SOURCES"/*.swift desktop/mac/tests/Clicks.swift

pids=
for kinds in page page,inspector page,search page,language page,inspector,search,size,language; do
  name=$(echo "$kinds" | tr , -)
  id=local.runmen.click-test.$name
  ids="$ids $id"
  app=$work/$name.app
  cp -Rc "$work/base.app" "$app"
  /usr/libexec/PlistBuddy -c "Set CFBundleIdentifier $id" "$app/Contents/Info.plist"
  codesign --force --sign - "$app" 2>/dev/null
  (
    code=0
    perl -e 'alarm 100; exec @ARGV' "$app/Contents/MacOS/Runmen" -log "$work/$name.log" -kinds "$kinds" \
      -steps "${STEPS:-100}" -seed "$SEED" -menuBar NO >"$work/$name.err" 2>&1 || code=$?
    echo "$name: exit $code after $(grep -c . "$work/$name.log") lines, last: $(tail -1 "$work/$name.log")"
    grep -m1 -o 'NSToolbar.*not allowed' "$work/$name.err" || true
    exit $code
  ) &
  pids="$pids $!"
done
failed=0
for pid in $pids; do wait "$pid" || failed=1; done
[ $failed = 0 ] && echo "Click test passed" || { echo "Click test FAILED"; exit 1; }
