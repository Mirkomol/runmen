#!/bin/sh
# Builds dist/mac/Runmen.app and the Runmen.zip for a release. Needs Go and the Xcode Command Line Tools.
# While developing, FAST=1 builds only for this Mac and without optimising.
set -eu
cd "$(dirname "$0")/../.."

VERSION=${VERSION:-2.0.0}
ARCHS=${ARCHS:-x86_64 arm64}
OPTIMISE="-O -wmo"
if [ -n "${FAST:-}" ]; then
  ARCHS=$(uname -m)
  OPTIMISE="-Onone -j4"
fi
APP=dist/mac/Runmen.app
WORK=dist/mac/work
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Helpers" "$APP/Contents/Resources" "$WORK/icon.iconset"

pids=
services=
apps=
for arch in $ARCHS; do
  goarch=$arch
  [ "$arch" = x86_64 ] && goarch=amd64
  CGO_ENABLED=0 GOOS=darwin GOARCH=$goarch go build -trimpath -ldflags="-s -w" -o "$WORK/service-$arch" . &
  pids="$pids $!"
  # shellcheck disable=SC2086
  swiftc $OPTIMISE -swift-version 5 -parse-as-library -target "$arch-apple-macos14.0" -o "$WORK/app-$arch" desktop/mac/*.swift &
  pids="$pids $!"
  services="$services $WORK/service-$arch"
  apps="$apps $WORK/app-$arch"
done
for pid in $pids; do wait "$pid"; done # stops at the first failed build
# shellcheck disable=SC2086
lipo -create $services -output "$APP/Contents/Helpers/runmen"
# shellcheck disable=SC2086
lipo -create $apps -output "$APP/Contents/MacOS/Runmen"

ICON=$APP/Contents/Resources/icon.icns
if [ ! -f "$ICON" ] || [ desktop/mac/icon.svg -nt "$ICON" ]; then
  for size in 16 32 128 256 512; do
    double=$((size * 2))
    sips -s format png -z $size $size desktop/mac/icon.svg --out "$WORK/icon.iconset/icon_${size}x$size.png" >/dev/null
    sips -s format png -z $double $double desktop/mac/icon.svg --out "$WORK/icon.iconset/icon_${size}x$size@2x.png" >/dev/null
  done
  iconutil -c icns "$WORK/icon.iconset" -o "$ICON"
fi
cp LICENSE-lucide LICENSE-purego "$APP/Contents/Resources/"

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleIdentifier</key><string>com.mirkomol.runmen</string>
  <key>CFBundleName</key><string>Runmen</string>
  <key>CFBundleExecutable</key><string>Runmen</string>
  <key>CFBundleIconFile</key><string>icon</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$VERSION</string>
  <key>CFBundleVersion</key><string>$VERSION</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>LSApplicationCategoryType</key><string>public.app-category.developer-tools</string>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSAppTransportSecurity</key><dict><key>NSAllowsLocalNetworking</key><true/></dict>
</dict>
</plist>
PLIST
codesign --force --options runtime --sign - "$APP/Contents/Helpers/runmen"
codesign --force --options runtime --sign - "$APP"
codesign --verify --deep --strict "$APP"
[ -n "${FAST:-}" ] || ditto -c -k --norsrc --noextattr --keepParent "$APP" dist/mac/Runmen.zip
echo "Built $APP $VERSION"
