#!/bin/sh
set -eu
cd "$(dirname "$0")"
for arch in arm64 amd64; do
  root="dist/$arch/Runmen.app/Contents"
  mkdir -p "$root/MacOS" "$root/Resources"
  cp Info.plist "$root/"
  cp Runmen.icns "$root/Resources/"
  GOOS=darwin GOARCH=$arch CGO_ENABLED=0 go build -trimpath -ldflags="-s -w" -o "$root/MacOS/Runmen" .
  if [ "$(uname)" = Darwin ]; then
    codesign --force --sign - "dist/$arch/Runmen.app"
  fi
  (cd "dist/$arch" && zip -qr "../Runmen-$arch.zip" Runmen.app)
done
