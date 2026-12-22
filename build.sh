#!/bin/sh
set -eu
cd "$(dirname "$0")"
for arch in arm64 amd64; do
  root="dist/$arch/Runmen.app/Contents"
  mkdir -p "$root/MacOS" "$root/Resources"
  cp Info.plist "$root/"
  cp Runmen.icns "$root/Resources/"
  cp LICENSE-lucide "$root/Resources/"
  cp LICENSE-purego "$root/Resources/"
  GOOS=darwin GOARCH=$arch CGO_ENABLED=0 go build -trimpath -ldflags="-s -w" -o "$root/MacOS/Runmen" .
  if [ "$(uname)" = Darwin ]; then
    codesign --force --sign - "dist/$arch/Runmen.app"
  fi
  (cd "dist/$arch" && zip -qr "../Runmen-$arch.zip" Runmen.app)
done
if [ "$(uname)" = Darwin ]; then
  mkdir -p dist/universal
  cp -R dist/arm64/Runmen.app dist/universal/
  lipo -create dist/arm64/Runmen.app/Contents/MacOS/Runmen dist/amd64/Runmen.app/Contents/MacOS/Runmen -output dist/universal/Runmen.app/Contents/MacOS/Runmen
  codesign --force --sign - dist/universal/Runmen.app
else
  python3 universal.py
fi
(cd dist/universal && zip -qr ../Runmen-universal.zip Runmen.app)
