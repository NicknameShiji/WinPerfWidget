# WinPerfWidget

A macOS menu bar widget that streams live performance metrics from a Windows machine on your LAN: CPU, RAM, every GPU, network throughput, disks, uptime.

![banner](banner.png)

The Windows side is a single-file PowerShell collector exposing JSON over HTTP; the Mac side is a single-file SwiftUI app. No Xcode project, no third-party dependencies on either end.

## Architecture

```
Windows (collector.ps1, HttpListener :8766)          Mac (WinPerfWidget.app)
┌────────────────────────────────────────┐           ┌─────────────────────────────┐
│ WMI/CIM: CPU% RAM disks net (no locale  │  JSON     │ fixed-slot menu bar preview │
│  issues); nvidia-smi: all GPUs, or WMI  │ ────────► │ left-click unfold panel     │
│  GPU counters as fallback               │   every   │ right-click menu: settings, │
│ watchdog scheduled task keeps it alive  │   N sec   │ floating window, refresh    │
└────────────────────────────────────────┘           │ auto-reconnect after sleep   │
                                                     └─────────────────────────────┘
```

## Features

- **Menu bar preview**: status dot (green online / yellow reconnecting / red offline), CPU sparkline, CPU / RAM / GPU % and net speed — every element is a fixed-width slot, so live data never makes the icon jitter; which elements show is up to you in Settings
- **Unfold panel**: left-click expands a glass panel under the status item (0.18s fade + slide); click again or click away to collapse
- **Per-element settings**: toggle each metric in the menu bar and in the panel; collector URL and poll interval (1/2/5/10s) configurable; persisted in UserDefaults
- **Reconnect after disconnect**: Windows sleep/wake is handled automatically (system wake notification + network path monitor + short-timeout ephemeral session); a watchdog scheduled task on Windows restarts the collector if it ever dies
- **Multi-GPU**: every NVIDIA card listed individually; on AMD/Intel/iGPU machines the collector falls back to locale-independent WMI GPU performance counters
- **Iconography**: metric glyphs from iconfont (Alibaba Iconfont), rendered as transparent PNGs and bundled in the app

## Install — Windows side

Elevated PowerShell, from a checkout or the release zip:

```powershell
.\install-windows.ps1            # optional: -Port 8766
```

That copies `collector.ps1` + `watchdog.ps1` to `C:\ProgramData\WinPerf`, opens the firewall port, starts the collector, and registers two scheduled tasks (`WinPerfCollector` at logon, `WinPerfWatch` every 5 min). `uninstall-windows.ps1` removes everything.

## Install — Mac side

From source:

```bash
./install-mac.sh        # builds, installs to ~/Applications, registers LaunchAgent
./uninstall-mac.sh
```

Or from the **dmg** in Releases: drag the app to `/Applications`. The app is ad-hoc signed and not notarized, so on first launch Gatekeeper may block it — right-click → Open once, or:

```bash
xattr -dr com.apple.quarantine /Applications/WinPerfWidget.app
```

Then register autostart:

```bash
mkdir -p ~/Library/LaunchAgents
sed "s|__APP_PATH__|/Applications/WinPerfWidget.app|" \
  "/Applications/WinPerfWidget.app/Contents/Resources/com.xinshiji.winperfwidget.plist.tmpl" \
  > ~/Library/LaunchAgents/com.xinshiji.winperfwidget.plist
launchctl bootstrap gui/$(id -u) ~/Library/LaunchAgents/com.xinshiji.winperfwidget.plist
```

Then right-click the menu bar widget → **Settings…** → set the collector address to `http://<windows-ip>:8766/metrics`.

### Agent auto-configuration

Paste [AGENT_PROMPT.md](AGENT_PROMPT.md) into any agent on your Mac (MCode / Claude Code / Cursor…): it clones the repo, runs both installers, points the widget at your Windows machine's IP, and verifies end to end.

## Notes & limits

- The collector binds all interfaces with **no auth** — LAN/home use only; don't expose it to the internet
- The collector runs in the user session: it stops when Windows is at the lock screen before login
- Windows PowerShell 5.1+, macOS 14+ (SwiftUI `Form.section`, `NWPathMonitor`)
- Metric glyphs: Alibaba Iconfont (iconfont.cn), icons used as-is under their site license

## License

MIT
