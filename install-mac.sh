#!/bin/bash
# WinPerf macOS widget installer: builds, installs to ~/Applications, registers LaunchAgent
set -euo pipefail
cd "$(dirname "$0")"

./build.sh

APP="$HOME/Applications/WinPerfWidget.app"
mkdir -p "$HOME/Applications"
rm -rf "$APP"
cp -R build/WinPerfWidget.app "$APP"

PLIST="$HOME/Library/LaunchAgents/com.xinshiji.winperfwidget.plist"
mkdir -p "$HOME/Library/LaunchAgents"
sed "s|__APP_PATH__|$APP|" com.xinshiji.winperfwidget.plist.tmpl > "$PLIST"

launchctl bootout "gui/$(id -u)/com.xinshiji.winperfwidget" 2>/dev/null || true
launchctl bootstrap "gui/$(id -u)" "$PLIST"

echo "installed: $APP"
echo "next: right-click the menu bar widget -> Settings -> set the collector URL (http://<windows-ip>:8766/metrics)"
