#!/bin/bash
set -eu
cd "$(dirname "$0")"
dest="../窗巢.app/Contents"
mkdir -p "$dest/MacOS"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$dest/Resources" "$tmp/WindowNest.iconset"
swift Icon.swift "$tmp/WindowNest.iconset"
iconutil -c icns "$tmp/WindowNest.iconset" -o "$dest/Resources/WindowNest.icns"
cp Info.plist "$dest/"
swiftc -swift-version 5 -O Access.swift Layout.swift main.swift -o "$dest/MacOS/WindowNest"
codesign --force --sign - "../窗巢.app"
