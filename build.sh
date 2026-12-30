#!/bin/bash
# 编译 WinPerfWidget.app（无 Xcode 工程，swiftc 直编）
set -euo pipefail
cd "$(dirname "$0")"

APP=build/WinPerfWidget.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

swiftc -O main.swift -o "$APP/Contents/MacOS/WinPerfWidget"
cp Info.plist "$APP/Contents/Info.plist"
[ -f AppIcon.icns ] && cp AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
codesign --force --sign - "$APP"

echo "built: $APP"
