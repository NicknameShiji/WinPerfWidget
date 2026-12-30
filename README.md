# WinPerfWidget

macOS 状态栏小组件：实时监视局域网内一台 Windows 机器的性能（CPU / 内存 / 多 GPU / 网速 / 磁盘），数据经 HTTP JSON 从 Windows 拉回 Mac 渲染。

![logo](logo.png)

## 架构

```
Windows (collector.ps1, HttpListener :8766)          Mac (WinPerfWidget.app)
┌────────────────────────────────────────┐           ┌─────────────────────────────┐
│ WMI/CIM: CPU% 内存 磁盘 网速(免本地化)   │  JSON     │ SwiftUI 状态栏固定槽位预览    │
│ nvidia-smi: 全部 GPU 利用率/温度/功耗/显存 │ ────────► │ 左键卷展玻璃面板 / 右键菜单    │
│ 看门狗计划任务每 5 分钟保活              │   每 2s    │ 设置页自定义显示元素          │
└────────────────────────────────────────┘           │ 断连自动重连(绿/黄/红三态)     │
                                                     └─────────────────────────────┘
```

## 功能

- **状态栏常驻预览**：状态点（绿=在线 / 黄=重连中 / 红=断开）、CPU 迷你曲线、CPU/内存/GPU%、网速——每个元素固定宽度槽位，数据跳动不影响布局
- **左键卷展**：状态栏下方淡入展开完整面板；再点或点外部收起
- **右键菜单**：设置… / 悬浮窗模式（桌面悬浮玻璃窗，位置记忆）/ 立即刷新 / 退出
- **设置页**：状态栏与面板的元素级开关，持久化到 UserDefaults
- **断连恢复**：Windows 休眠苏醒后自动续接（系统唤醒通知 + 网络路径监听 + 短超时 ephemeral session）；Windows 侧看门狗计划任务保活采集器进程
- **多 GPU**：nvidia-smi 全卡枚举，面板逐卡显示；状态栏取最高负载

## Windows 侧部署

1. 把 `collector.ps1`、`watchdog.ps1` 放到 `C:\ProgramData\WinPerf\`
2. 防火墙放行：`New-NetFirewallRule -DisplayName "WinPerf Widget 8766" -Direction Inbound -LocalPort 8766 -Protocol TCP -Action Allow`
3. 启动采集器：`Start-Process powershell.exe -WindowStyle Hidden -ArgumentList '-ExecutionPolicy','Bypass','-File','C:\ProgramData\WinPerf\collector.ps1'`
4. 计划任务：`WinPerfCollector`（登录自启采集器）、`WinPerfWatch`（每 5 分钟看门狗）

## Mac 侧部署

```bash
./build.sh                      # 编译出 build/WinPerfWidget.app
cp -R build/WinPerfWidget.app ~/Applications/
cp com.xinshiji.winperfwidget.plist ~/Library/LaunchAgents/
launchctl bootstrap gui/$(id -u) ~/Library/LaunchAgents/com.xinshiji.winperfwidget.plist
```

改 Windows IP：`main.swift` 里 `PerfModel.url`（默认 `http://192.168.5.38:8766/metrics`）。

## 开发

单文件 Swift（`main.swift`，SwiftUI + AppKit + Network），`swiftc -O` 直接编译，无 Xcode 工程、无第三方依赖。Windows 侧为单文件 PowerShell 5.1。

## License

MIT
