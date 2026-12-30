#!/bin/bash
set -euo pipefail
launchctl bootout "gui/$(id -u)/com.xinshiji.winperfwidget" 2>/dev/null || true
rm -f "$HOME/Library/LaunchAgents/com.xinshiji.winperfwidget.plist"
rm -rf "$HOME/Applications/WinPerfWidget.app"
echo "WinPerfWidget uninstalled."
