# Changelog

## v1.1.0

- `.dmg` installer in releases (app + Applications shortcut); LaunchAgent plist template bundled inside the app for dmg-only installs
- `AGENT_PROMPT.md`: copy-paste prompt that lets any agent on your Mac install both sides and wire the collector URL automatically
- Status indicator is now the Windows four-pane logo, tinted by connection state
- Metric glyphs from Alibaba Iconfont (CPU chip, GPU card, RAM stick, HDD, net rocket) rendered to transparent PNGs and bundled; panel rows and net row use them
- Settings: collector URL and poll interval (1/2/5/10s) configurable, persisted
- Collector: `-Port` parameter; GPU fallback to WMI `Win32_PerfFormattedData_GPUPerformanceCounters_GPUAdapter` for non-NVIDIA machines
- One-shot installers: `install-windows.ps1` / `uninstall-windows.ps1` / `install-mac.sh` / `uninstall-mac.sh`; LaunchAgent plist templated for any `$HOME`
- Bilingual README (EN primary + zh), CHANGELOG, GitHub Actions release workflow

## v1.0.0

- First public release: macOS menu bar widget (fixed-slot preview, unfold panel, floating window mode, per-element settings, tri-state reconnect indicator), Windows PowerShell collector (WMI/CIM + nvidia-smi multi-GPU), watchdog scheduled task, MIT license
