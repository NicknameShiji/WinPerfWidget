# Agent 自动配置提示词

把下面整段复制粘贴给你 Mac 上的任意 Agent（MCode / Claude Code / Cursor 等），它会自动完成双端安装和配置：

```text
请帮我安装并配置 WinPerfWidget（开源项目 https://github.com/NicknameShiji/WinPerfWidget ，macOS 状态栏小组件，实时显示局域网 Windows 机器的 CPU/内存/GPU/网速/磁盘）：

1. Mac 端：git clone 该仓库到临时目录，进入目录运行 ./install-mac.sh（swiftc 编译、装到 ~/Applications、注册 LaunchAgent 自启）。如果提示缺少 swiftc，先让我装 Xcode Command Line Tools 再继续。
2. Windows 端：我的 Windows 机器在局域网，地址是 <在这里填 Windows 的 IP，例如 192.168.1.50>。如果你有远程控制那台 Windows 的能力（SSH / WinRM / windows-remote 之类），就用管理员 PowerShell 远程运行仓库里的 install-windows.ps1；没有的话，给我一条能在 Windows 上直接粘贴运行的单行命令（下载仓库 zip 解压后执行 install-windows.ps1）。
3. 配置采集器地址：把 WinPerfWidget 的采集器 URL 改成 http://<Windows IP>:8766/metrics。可以直接写 defaults：defaults write com.xinshiji.winperfwidget serverUrl -string "http://<Windows IP>:8766/metrics"，然后 killall WinPerfWidget 让它重启生效（LaunchAgent 会拉起）。
4. 验证：curl http://<Windows IP>:8766/metrics 应返回含 cpu/ram/gpus 的 JSON；macOS 状态栏应出现绿色 Windows 四格徽标。黄色=重连中、红色=Windows 未登录或断网。
5. 任何一步失败就把完整报错给我，不要跳过或假装成功。
```

## 备用：纯手动配置采集器地址

不想让 Agent 碰 defaults 的话，右键状态栏小组件 → 设置… → 「连接」里填采集器地址即可，立即生效。
