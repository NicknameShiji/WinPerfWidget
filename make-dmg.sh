#!/bin/bash
# 打 dmg：app + Applications 快捷方式
set -euo pipefail
cd "$(dirname "$0")"

./build.sh

VER="${1:-1.1.0}"
STAGE="$(mktemp -d)/dmg"
mkdir -p "$STAGE"
cp -R build/WinPerfWidget.app "$STAGE/"
ln -s /Applications "$STAGE/Applications"

hdiutil create -volname "WinPerfWidget" -srcfolder "$STAGE" -ov -format UDZO "WinPerfWidget-${VER}.dmg"
rm -rf "$(dirname "$STAGE")"
echo "built: WinPerfWidget-${VER}.dmg"
