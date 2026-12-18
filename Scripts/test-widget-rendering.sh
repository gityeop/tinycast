#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
products="${1:?Pass the Debug derived data directory}/Build/Products/Debug"
binaries="$products/Oncast.app/Contents/MacOS"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
cp "$binaries/../Resources/Assets.car" "$tmp/"
echo '{"CFBundleIdentifier"="com.oncast.widget-test";}' > "$tmp/Info.plist"
swiftc -swift-version 6 -parse-as-library -I "$products" "$binaries/Oncast.debug.dylib" \
    -Xlinker -rpath -Xlinker "$binaries" Tests/widget-rendering-test.swift -o "$tmp/check"
"$tmp/check"
