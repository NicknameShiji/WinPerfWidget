import SwiftUI
import AppKit
import Network

// MARK: - Data Model

enum ConnState {
    case online, reconnecting, offline
    var color: Color {
        switch self {
        case .online: return .green
        case .reconnecting: return .yellow
        case .offline: return .red
        }
    }
}

final class PerfModel: ObservableObject {
    @Published var state: ConnState = .offline
    @Published var host = "DESKTOP-XIN"
    @Published var ts = "--:--:--"
    @Published var cpu = 0.0
    @Published var cpuHistory: [Double] = Array(repeating: 0, count: 60)
    @Published var ramUsed = 0.0
    @Published var ramTotal = 0.0
    @Published var ramPct = 0.0
    struct GpuInfo: Identifiable {
        let id = UUID()
        let name, detail: String
        let util: Double
    }
    @Published var gpus: [GpuInfo] = []
    @Published var gpuUtil = 0.0
    @Published var netDown = 0.0
    @Published var netUp = 0.0
    @Published var disks: [DiskInfo] = []
    @Published var uptime = "--"

    struct DiskInfo: Identifiable {
        let id = UUID()
        let label, freeText: String
        let usedPct: Double
    }

    static var url: URL {
        let s = WidgetSettings.shared.serverUrl.trimmingCharacters(in: .whitespaces)
        return URL(string: s.isEmpty ? "http://192.168.5.38:8766/metrics" : s)
            ?? URL(string: "http://192.168.5.38:8766/metrics")!
    }

    /// 独立 ephemeral session：休眠苏醒后不复用死连接，短超时快速失败转重连态
    static let session: URLSession = {
        let c = URLSessionConfiguration.ephemeral
        c.timeoutIntervalForRequest = 3
        c.timeoutIntervalForResource = 6
        c.waitsForConnectivity = false
        c.requestCachePolicy = .reloadIgnoringLocalCacheData
        return URLSession(configuration: c)
    }()

    private var failStreak = 0

    func poll() {
        var req = URLRequest(url: Self.url)
        req.timeoutInterval = 4
        req.cachePolicy = .reloadIgnoringLocalCacheData
        Self.session.dataTask(with: req) { data, _, err in
            DispatchQueue.main.async {
                guard let data, err == nil,
                      let o = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else {
                    self.failStreak += 1
                    self.state = self.failStreak >= 2 ? .offline : .reconnecting
                    return
                }
                self.failStreak = 0
                self.state = .online
                self.host = o["host"] as? String ?? self.host
                self.ts = o["ts"] as? String ?? "--:--:--"
                self.cpu = o["cpu"] as? Double ?? 0
                self.cpuHistory.append(self.cpu)
                if self.cpuHistory.count > 60 {
                    self.cpuHistory.removeFirst(self.cpuHistory.count - 60)
                }
                if let r = o["ram"] as? [String: Any] {
                    self.ramUsed = r["usedGB"] as? Double ?? 0
                    self.ramTotal = r["totalGB"] as? Double ?? 0
                    self.ramPct = r["pct"] as? Double ?? 0
                }
                var gs: [[String: Any]] = []
                if let arr = o["gpus"] as? [[String: Any]] { gs = arr }
                self.gpus = gs.enumerated().map { _, g in
                    let name = (g["name"] as? String ?? "")
                        .replacingOccurrences(of: "NVIDIA GeForce ", with: "")
                        .replacingOccurrences(of: "NVIDIA ", with: "")
                    let util = g["util"] as? Double ?? 0
                    let memU = g["memUsed"] as? Double ?? 0
                    let memT = g["memTot"] as? Double ?? 0
                    let temp = g["tempC"] as? Double ?? 0
                    let watt = g["powerW"] as? Double ?? 0
                    return GpuInfo(name: name,
                                   detail: String(format: "%.0f°C · %.0fW · %.1f/%.0fG", temp, watt, memU, memT),
                                   util: util)
                }
                self.gpuUtil = self.gpus.map(\.util).max() ?? 0
                if let n = o["net"] as? [String: Any] {
                    self.netDown = n["downMBs"] as? Double ?? 0
                    self.netUp = n["upMBs"] as? Double ?? 0
                }
                var ds: [[String: Any]] = []
                if let arr = o["disks"] as? [[String: Any]] { ds = arr }
                else if let one = o["disks"] as? [String: Any] { ds = [one] }
                self.disks = ds.compactMap { d in
                    guard let m = d["mount"] as? String else { return nil }
                    let free = d["freeGB"] as? Double ?? 0
                    return DiskInfo(label: m.replacingOccurrences(of: "\\", with: ""),
                                    freeText: String(format: "%.0fG", free),
                                    usedPct: d["usedPct"] as? Double ?? 0)
                }
                self.uptime = o["uptime"] as? String ?? "--"
            }
        }.resume()
    }
}

// MARK: - Settings (用户自定义显示元素)

final class WidgetSettings: ObservableObject {
    static let shared = WidgetSettings()
    private let d = UserDefaults.standard
    var onRelayout: (() -> Void)?

    // 状态栏预览元素
    @Published var mbDot: Bool { didSet { save() } }
    @Published var mbSpark: Bool { didSet { save() } }
    @Published var mbCpu: Bool { didSet { save() } }
    @Published var mbRam: Bool { didSet { save() } }
    @Published var mbGpu: Bool { didSet { save() } }
    @Published var mbNet: Bool { didSet { save() } }
    // 卷展面板元素
    @Published var pnlCpu: Bool { didSet { save() } }
    @Published var pnlRam: Bool { didSet { save() } }
    @Published var pnlGpu: Bool { didSet { save() } }
    @Published var pnlNet: Bool { didSet { save() } }
    @Published var pnlDisks: Bool { didSet { save() } }
    // 连接（普适性：别人装在自己的 Mac + Windows 上时改这里）
    @Published var serverUrl: String { didSet { save() } }
    @Published var pollInterval: Double { didSet { save() } }

    init() {
        d.register(defaults: [
            "mbDot": true, "mbSpark": true, "mbCpu": true, "mbRam": true,
            "mbGpu": true, "mbNet": false,
            "pnlCpu": true, "pnlRam": true, "pnlGpu": true, "pnlNet": true, "pnlDisks": true,
            "serverUrl": "http://192.168.5.38:8766/metrics", "pollInterval": 2.0,
        ])
        serverUrl = d.string(forKey: "serverUrl") ?? "http://192.168.5.38:8766/metrics"
        pollInterval = d.double(forKey: "pollInterval") == 0 ? 2.0 : d.double(forKey: "pollInterval")
        mbDot = d.bool(forKey: "mbDot")
        mbSpark = d.bool(forKey: "mbSpark")
        mbCpu = d.bool(forKey: "mbCpu")
        mbRam = d.bool(forKey: "mbRam")
        mbGpu = d.bool(forKey: "mbGpu")
        mbNet = d.bool(forKey: "mbNet")
        pnlCpu = d.bool(forKey: "pnlCpu")
        pnlRam = d.bool(forKey: "pnlRam")
        pnlGpu = d.bool(forKey: "pnlGpu")
        pnlNet = d.bool(forKey: "pnlNet")
        pnlDisks = d.bool(forKey: "pnlDisks")
    }

    private func save() {
        d.set(mbDot, forKey: "mbDot")
        d.set(mbSpark, forKey: "mbSpark")
        d.set(mbCpu, forKey: "mbCpu")
        d.set(mbRam, forKey: "mbRam")
        d.set(mbGpu, forKey: "mbGpu")
        d.set(mbNet, forKey: "mbNet")
        d.set(pnlCpu, forKey: "pnlCpu")
        d.set(pnlRam, forKey: "pnlRam")
        d.set(pnlGpu, forKey: "pnlGpu")
        d.set(pnlNet, forKey: "pnlNet")
        d.set(pnlDisks, forKey: "pnlDisks")
        d.set(serverUrl, forKey: "serverUrl")
        d.set(pollInterval, forKey: "pollInterval")
        onRelayout?()
    }
}

// MARK: - Menu Bar Preview（固定宽度元素槽位，数据变化不跳宽）

struct Sparkline: Shape {
    let values: [Double]
    func path(in rect: CGRect) -> Path {
        var p = Path()
        guard values.count > 1 else { return p }
        let n = values.count
        for (i, v) in values.enumerated() {
            let x = rect.minX + rect.width * CGFloat(i) / CGFloat(n - 1)
            let y = rect.minY + rect.height * (1 - CGFloat(min(max(v, 0), 100) / 100))
            if i == 0 { p.move(to: CGPoint(x: x, y: y)) } else { p.addLine(to: CGPoint(x: x, y: y)) }
        }
        return p
    }
}

/// 状态指示灯：Windows 四格徽标造型，按连接状态染色
struct WinLogo: View {
    var color: Color
    var size: CGFloat = 10
    private var gap: CGFloat { size * 0.14 }
    private var pane: CGFloat { (size - gap) / 2 }
    var body: some View {
        VStack(spacing: gap) {
            HStack(spacing: gap) {
                RoundedRectangle(cornerRadius: pane * 0.16).fill(color)
                RoundedRectangle(cornerRadius: pane * 0.16).fill(color)
            }
            HStack(spacing: gap) {
                RoundedRectangle(cornerRadius: pane * 0.16).fill(color)
                RoundedRectangle(cornerRadius: pane * 0.16).fill(color)
            }
        }
        .frame(width: size, height: size)
    }
}

/// 状态栏按钮上的宿主视图：不拦截鼠标事件，让 NSStatusItem 的 button 收到点击
final class PassthroughHosting<Content: View>: NSHostingView<Content> {
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}

struct MenuBarView: View {
    @ObservedObject var model: PerfModel
    @ObservedObject var settings = WidgetSettings.shared

    var body: some View {
        HStack(spacing: 6) {
            if settings.mbDot {
                WinLogo(color: model.state.color, size: 9)
                    .frame(width: 10)
            }
            if settings.mbSpark {
                Sparkline(values: model.cpuHistory)
                    .stroke(model.state == .online ? Color.cyan : Color.gray,
                            style: StrokeStyle(lineWidth: 1.2, lineCap: .round, lineJoin: .round))
                    .frame(width: 46, height: 13)
            }
            if settings.mbCpu {
                Text(String(format: "%3.0f%%", model.cpu))
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .frame(width: 34, alignment: .trailing)
            }
            if settings.mbRam {
                Text(String(format: "%3.0f%%", model.ramPct))
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .frame(width: 34, alignment: .trailing)
            }
            if settings.mbGpu {
                Text(String(format: "%3.0f%%", model.gpuUtil))
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .frame(width: 34, alignment: .trailing)
            }
            if settings.mbNet {
                HStack(spacing: 4) {
                    Text(String(format: "↓%5.1f", model.netDown))
                        .frame(width: 40, alignment: .trailing)
                    Text(String(format: "↑%5.1f", model.netUp))
                        .frame(width: 40, alignment: .trailing)
                }
                .font(.system(size: 10, weight: .medium, design: .monospaced))
                .foregroundStyle(.secondary)
            }
        }
    }
}

// MARK: - Expanded Panel

struct MetricBar: View {
    let pct: Double
    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.white.opacity(0.14))
                Capsule()
                    .fill(pct > 85 ? Color.red : pct > 65 ? Color.orange : Color.cyan)
                    .frame(width: max(3, geo.size.width * min(max(pct, 0), 100) / 100))
            }
        }
        .frame(height: 6)
        .animation(.easeOut(duration: 0.4), value: pct)
    }
}

struct Row: View {
    let label: String
    let pct: Double
    let value: String
    var icon: String? = nil
    var body: some View {
        HStack(spacing: 6) {
            if let icon, let img = NSImage(named: icon) {
                Image(nsImage: img)
                    .resizable()
                    .interpolation(.high)
                    .frame(width: 13, height: 13)
            }
            Text(label)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.secondary)
                .frame(width: 34, alignment: .leading)
            MetricBar(pct: pct)
            Text(value)
                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                .frame(width: 78, alignment: .trailing)
        }
    }
}

struct WidgetView: View {
    @ObservedObject var model: PerfModel
    @ObservedObject var settings = WidgetSettings.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 6) {
                WinLogo(color: model.state.color, size: 10)
                Text(model.host)
                    .font(.system(size: 12, weight: .bold))
                Spacer()
                Text(model.state == .online ? model.uptime
                     : model.state == .reconnecting ? "重连中…" : "离线")
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(.secondary)
            }
            Divider().opacity(0.3)

            if settings.pnlCpu {
                Row(label: "CPU", pct: model.cpu, value: String(format: "%.0f%%", model.cpu),
                    icon: "metric_cpu")
            }
            if settings.pnlRam {
                Row(label: "内存", pct: model.ramPct,
                    value: String(format: "%.1f/%.0fG", model.ramUsed, model.ramTotal),
                    icon: "metric_ram")
            }
            if settings.pnlGpu && !model.gpus.isEmpty {
                ForEach(Array(model.gpus.enumerated()), id: \.element.id) { idx, g in
                    Row(label: "GPU\(idx)", pct: g.util, value: String(format: "%.0f%%", g.util),
                        icon: "metric_gpu")
                    Text(g.name + "  " + g.detail)
                        .font(.system(size: 9))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            if settings.pnlNet {
                HStack(spacing: 12) {
                    if let img = NSImage(named: "metric_net") {
                        Image(nsImage: img)
                            .resizable()
                            .interpolation(.high)
                            .frame(width: 13, height: 13)
                    }
                    HStack(spacing: 3) {
                        Image(systemName: "arrow.down")
                        Text(String(format: "%.1f", model.netDown))
                    }
                    HStack(spacing: 3) {
                        Image(systemName: "arrow.up")
                        Text(String(format: "%.1f", model.netUp))
                    }
                    Text("MB/s")
                        .foregroundStyle(.tertiary)
                    Spacer()
                }
                .font(.system(size: 11, weight: .medium, design: .monospaced))
            }
            if settings.pnlDisks {
                ForEach(model.disks) { d in
                    Row(label: d.label, pct: d.usedPct, value: d.freeText, icon: "metric_disk")
                }
            }
            HStack {
                Text(model.ts)
                Spacer()
                Text("每 2s 刷新")
            }
            .font(.system(size: 9, design: .monospaced))
            .foregroundStyle(.tertiary)
        }
        .padding(14)
        .frame(width: 264)
        .background {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(.ultraThinMaterial)
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(Color.white.opacity(0.12), lineWidth: 1)
        }
    }
}

// MARK: - Settings Window

struct SettingsView: View {
    @ObservedObject var settings = WidgetSettings.shared

    var body: some View {
        Form {
            Section("连接") {
                TextField("采集器地址", text: $settings.serverUrl)
                    .font(.system(size: 12, design: .monospaced))
                Picker("刷新间隔", selection: $settings.pollInterval) {
                    Text("1s").tag(1.0)
                    Text("2s").tag(2.0)
                    Text("5s").tag(5.0)
                    Text("10s").tag(10.0)
                }
                .pickerStyle(.segmented)
            }
            Section("状态栏预览（元素宽度固定，只随开关变化）") {
                Toggle("状态点（绿=在线 黄=重连 红=断开）", isOn: $settings.mbDot)
                Toggle("CPU 迷你曲线", isOn: $settings.mbSpark)
                Toggle("CPU 占用 %", isOn: $settings.mbCpu)
                Toggle("内存占用 %", isOn: $settings.mbRam)
                Toggle("GPU 占用 %", isOn: $settings.mbGpu)
                Toggle("网络速度 ↓↑", isOn: $settings.mbNet)
            }
            Section("卷展面板") {
                Toggle("CPU", isOn: $settings.pnlCpu)
                Toggle("内存", isOn: $settings.pnlRam)
                Toggle("GPU（含温度/功耗/显存）", isOn: $settings.pnlGpu)
                Toggle("网络速度", isOn: $settings.pnlNet)
                Toggle("磁盘", isOn: $settings.pnlDisks)
            }
            Section {
                Text("断连恢复：Windows 休眠/苏醒后自动续接，无需重启小组件；黄点表示正在重连。Windows 侧采集器另有 5 分钟看门狗计划任务，进程挂了会自动拉起。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .frame(width: 400, height: 480)
    }
}

// MARK: - App

final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate, NSMenuDelegate {
    let model = PerfModel()
    var statusItem: NSStatusItem!
    var dropdown: NSPanel!
    var floating: NSPanel?
    var settingsWindow: NSWindow?
    var pollTimer: Timer?
    var outsideMonitor: Any?
    var pathMonitor: NWPathMonitor?
    var lastPoll = Date.distantPast
    var dropdownVisible = false
    private let frameKey = "WinPerfFloatingFrame"

    static func dlog(_ s: String) {
        let line = "\(Date().formatted()) \(s)\n"
        let path = "/tmp/winperf.log"
        if let h = FileHandle(forWritingAtPath: path) {
            h.seekToEndOfFile()
            h.write(line.data(using: .utf8)!)
            try? h.close()
        } else {
            try? line.write(toFile: path, atomically: true, encoding: .utf8)
        }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: 172)
        if let button = statusItem.button {
            button.title = ""
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
            button.action = #selector(statusClicked)
            button.target = self
            let hosting = PassthroughHosting(rootView: MenuBarView(model: model))
            hosting.translatesAutoresizingMaskIntoConstraints = false
            button.addSubview(hosting)
            NSLayoutConstraint.activate([
                hosting.leadingAnchor.constraint(equalTo: button.leadingAnchor, constant: 4),
                hosting.trailingAnchor.constraint(equalTo: button.trailingAnchor, constant: -4),
                hosting.topAnchor.constraint(equalTo: button.topAnchor),
                hosting.bottomAnchor.constraint(equalTo: button.bottomAnchor),
            ])
        }
        WidgetSettings.shared.onRelayout = { [weak self] in self?.relayoutStatus() }
        relayoutStatus()

        dropdown = makeGlassPanel(width: 264)
        dropdown.contentView = NSHostingView(rootView: WidgetView(model: model))

        model.poll()
        lastPoll = Date()
        pollTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            guard let self,
                  Date().timeIntervalSince(self.lastPoll) >= WidgetSettings.shared.pollInterval else { return }
            self.lastPoll = Date()
            self.model.poll()
        }

        // 断连恢复：系统苏醒 / 网络恢复 → 立即补采
        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(systemWake),
            name: NSWorkspace.didWakeNotification, object: nil)
        let pm = NWPathMonitor()
        pm.pathUpdateHandler = { [weak self] path in
            if path.status == .satisfied { self?.model.poll() }
        }
        pm.start(queue: DispatchQueue.global(qos: .utility))
        pathMonitor = pm

        AppDelegate.dlog("launched")
        NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .leftMouseUp, .rightMouseUp, .rightMouseDown]) { ev in
            AppDelegate.dlog("local \(ev.type.rawValue) win=\(ev.window?.className ?? "nil") loc=\(ev.locationInWindow)")
            return ev
        }

        if ProcessInfo.processInfo.arguments.contains("--demo-dropdown") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { [weak self] in
                self?.showDropdown()
            }
        }
        if ProcessInfo.processInfo.arguments.contains("--demo-settings") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) { [weak self] in
                self?.showSettings()
            }
        }
    }

    @objc func systemWake(_ n: Notification) {
        AppDelegate.dlog("system wake → repoll")
        model.poll()
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in self?.model.poll() }
        DispatchQueue.main.asyncAfter(deadline: .now() + 5) { [weak self] in self?.model.poll() }
    }

    /// 状态栏长度 = 固定元素槽位之和；只有开关变化才变，数据变化不变
    func relayoutStatus() {
        let s = WidgetSettings.shared
        var w: CGFloat = 8
        var n = 0
        func add(_ on: Bool, _ width: CGFloat) {
            guard on else { return }
            w += (n > 0 ? 6 : 0) + width
            n += 1
        }
        add(s.mbDot, 10)
        add(s.mbSpark, 46)
        add(s.mbCpu, 34)
        add(s.mbRam, 34)
        add(s.mbGpu, 34)
        add(s.mbNet, 84)
        statusItem.length = max(w, 40)
    }

    func makeGlassPanel(width: CGFloat) -> NSPanel {
        let p = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: width, height: 380),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered, defer: false)
        p.isFloatingPanel = true
        p.level = .floating
        p.backgroundColor = .clear
        p.isOpaque = false
        p.hasShadow = true
        p.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary]
        p.hidesOnDeactivate = false
        return p
    }

    // MARK: Status item clicks

    @objc func statusClicked() {
        let t = NSApp.currentEvent.map { $0.type.rawValue } ?? 999
        AppDelegate.dlog("statusClicked event=\(t)")
        if NSApp.currentEvent?.type == .rightMouseUp {
            showStatusMenu()
        } else {
            toggleDropdown()
        }
    }

    func showStatusMenu() {
        let menu = NSMenu()
        let settingsItem = NSMenuItem(title: "设置…", action: #selector(showSettings), keyEquivalent: ",")
        settingsItem.target = self
        menu.addItem(settingsItem)
        let floatItem = NSMenuItem(title: "悬浮窗模式", action: #selector(toggleFloating), keyEquivalent: "")
        floatItem.target = self
        floatItem.state = (floating != nil) ? .on : .off
        menu.addItem(floatItem)
        let refresh = NSMenuItem(title: "立即刷新", action: #selector(refreshNow), keyEquivalent: "")
        refresh.target = self
        menu.addItem(refresh)
        menu.addItem(.separator())
        let quit = NSMenuItem(title: "退出 WinPerfWidget", action: #selector(quitApp), keyEquivalent: "")
        quit.target = self
        menu.addItem(quit)
        menu.delegate = self
        statusItem.menu = menu
        statusItem.button?.performClick(nil)
    }

    func menuDidClose(_ menu: NSMenu) {
        statusItem.menu = nil
    }

    @objc func refreshNow() { model.poll() }
    @objc func quitApp() { NSApp.terminate(nil) }

    @objc func showSettings() {
        if let w = settingsWindow {
            w.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }
        let w = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 400, height: 480),
            styleMask: [.titled, .closable], backing: .buffered, defer: false)
        w.title = "WinPerfWidget 设置"
        w.contentView = NSHostingView(rootView: SettingsView())
        w.isReleasedWhenClosed = false
        w.center()
        settingsWindow = w
        NSApp.activate(ignoringOtherApps: true)
        w.makeKeyAndOrderFront(nil)
    }

    // MARK: Dropdown (卷展面板)

    @objc func toggleDropdown() {
        if dropdownVisible { hideDropdown() } else { showDropdown() }
    }

    func showDropdown() {
        guard let button = statusItem.button, let win = button.window else {
            AppDelegate.dlog("showDropdown: no button/window")
            return
        }
        let w: CGFloat = 264
        let h = max(dropdown.contentView?.fittingSize.height ?? 380, 260)
        AppDelegate.dlog("showDropdown win=\(win.frame) h=\(h)")
        var x = win.frame.maxX - w
        if let screen = win.screen ?? NSScreen.main {
            x = max(x, screen.visibleFrame.minX + 8)
        }
        let y = win.frame.minY - h - 4
        dropdown.setFrame(NSRect(x: x, y: y, width: w, height: h), display: false)
        dropdown.alphaValue = 0
        dropdown.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.18
            dropdown.animator().alphaValue = 1
            dropdown.animator().setFrame(NSRect(x: x, y: y - 10, width: w, height: h), display: true)
            dropdown.animator().setFrame(NSRect(x: x, y: y, width: w, height: h), display: true)
        }
        dropdownVisible = true
        outsideMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            self?.hideDropdown()
        }
    }

    func hideDropdown() {
        guard dropdownVisible else { return }
        AppDelegate.dlog("hideDropdown")
        dropdownVisible = false
        if let m = outsideMonitor {
            NSEvent.removeMonitor(m)
            outsideMonitor = nil
        }
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.15
            dropdown.animator().alphaValue = 0
        }, completionHandler: { [weak self] in
            self?.dropdown.orderOut(nil)
        })
    }

    // MARK: Floating window mode

    @objc func toggleFloating() {
        if let f = floating {
            f.orderOut(nil)
            floating = nil
            return
        }
        let p = makeGlassPanel(width: 252)
        p.isMovableByWindowBackground = true
        p.delegate = self
        let host = NSHostingView(rootView: WidgetView(model: model))
        p.contentView = host
        let fit = host.fittingSize
        p.setContentSize(NSSize(width: 252, height: max(fit.height, 260)))
        if let s = UserDefaults.standard.string(forKey: frameKey),
           let f = NSRectFromString(s) as NSRect? {
            p.setFrame(f, display: true)
        } else if let screen = NSScreen.main {
            let vf = screen.visibleFrame
            p.setFrameOrigin(NSPoint(x: vf.maxX - 252 - 24, y: vf.maxY - p.frame.height - 24))
        }
        p.orderFrontRegardless()
        floating = p
    }

    func windowDidMove(_ notification: Notification) {
        if notification.object as? NSWindow === floating {
            UserDefaults.standard.set(NSStringFromRect(floating!.frame), forKey: frameKey)
        }
    }
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let delegate = AppDelegate()
app.delegate = delegate
app.run()
