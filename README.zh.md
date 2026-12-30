# WinPerfWidget（中文说明）

macOS 状态栏小组件：实时拉取局域网内一台 Windows 机器的性能数据——CPU、内存、每一块 GPU、网速、磁盘、uptime。

Windows 侧是单文件 PowerShell 采集器（HTTP JSON），Mac 侧是单文件 SwiftUI app。两边都没有 Xcode 工程、没有第三方依赖。

![banner](banner.png)

## 功能

- **状态栏常驻预览**：状态点（绿=在线 / 黄=重连中 / 红=断开）、CPU 迷你曲线、CPU / 内存 / GPU 百分比、网速——每个元素都是固定宽度槽位，数据跳动不会让图标乱晃；显示哪些元素在设置里自己勾
- **左键卷展**：状态栏下方淡入展开玻璃面板（0.18s），再点或点外部收起
- **设置页**：状态栏与面板的元素级开关、采集器地址、刷新间隔（1/2/5/10 秒），持久化保存
- **断连恢复**：Windows 休眠苏醒后自动续接（系统唤醒通知 + 网络路径监听 + 短超时 ephemeral session）；Windows 侧看门狗计划任务保活采集器
- **多 GPU**：N 卡全卡逐卡显示；AMD / Intel / 核显机器回退到与系统语言无关的 WMI GPU 性能计数器
- **图例**：metric 图标取自阿里图标库 iconfont.cn，渲染为透明 PNG 随 app 打包

## 安装

**Windows 侧**（管理员 PowerShell）：

```powershell
.\install-windows.ps1        # 可选 -Port 8766
```

复制 collector.ps1 + watchdog.ps1 到 `C:\ProgramData\WinPerf`，开防火墙端口，启动采集器，注册两个计划任务（登录自启 + 每 5 分钟看门狗）。卸载跑 `uninstall-windows.ps1`。

**Mac 侧**：

```bash
./install-mac.sh       # 编译、装到 ~/Applications、注册 LaunchAgent
./uninstall-mac.sh
```

然后右键状态栏小组件 → **设置…** → 把采集器地址改成 `http://<windows-ip>:8766/metrics`。

## 限制

- 采集器绑所有网卡且**无鉴权**——仅限家庭/局域网使用，别暴露公网
- 采集器跑在用户会话里：Windows 停在登录界面（未登录）时不工作
- 要求 Windows PowerShell 5.1+、macOS 14+

## 许可

MIT
