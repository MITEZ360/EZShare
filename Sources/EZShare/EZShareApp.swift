import SwiftUI
import AppKit

@main
enum Launcher {
    static func main() {
        if CommandLine.arguments.contains("--headless") {
            HeadlessRunner.run()
        } else {
            EZShareApp.main()
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    static weak var shared: AppDelegate?
    private var statusItem: NSStatusItem?
    weak var model: AppModel?
    /// 主窗口引用。必须强持有：切到 accessory 后窗口 canBecomeMain 会变 false，
    /// 引用一旦丢失（weak 被释放）就再也找不回来，表现为托盘点「显示」毫无反应。
    var mainWindow: NSWindow?

    override init() {
        super.init()
        AppDelegate.shared = self
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        // 关闭窗口只隐藏，不退出；服务继续在后台运行。
        false
    }

    /// 点 Dock 图标 / 重新打开 App 时把主窗口叫回来
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag, let window = resolveMainWindow() {
            showMainWindow(window)
        }
        return true
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        setupMenuBar()
        handleSnapshotRequest()
    }

    /// 诊断入口：`EZShare --snapshot <out.png> [--autostart]`。
    /// 把主窗口内容渲染成 PNG 后退出，用于无法获得屏幕录制权限时检查界面。
    private func handleSnapshotRequest() {
        let args = CommandLine.arguments
        guard let index = args.firstIndex(of: "--snapshot"), index + 1 < args.count else { return }
        let path = args[index + 1]
        let autostart = args.contains("--autostart")

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
            if autostart { self?.model?.start() }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.6) { [weak self] in
            defer { NSApp.terminate(nil) }
            guard let window = self?.resolveMainWindow(),
                  let view = window.contentView else {
                FileHandle.standardError.write(Data("SNAPSHOT: no window\n".utf8))
                return
            }
            if let sizeIndex = CommandLine.arguments.firstIndex(of: "--size"),
               sizeIndex + 1 < CommandLine.arguments.count {
                let parts = CommandLine.arguments[sizeIndex + 1].split(separator: "x")
                if parts.count == 2, let w = Double(parts[0]), let h = Double(parts[1]) {
                    window.setContentSize(NSSize(width: w, height: h))
                    window.layoutIfNeeded()
                    view.layoutSubtreeIfNeeded()
                }
            }
            view.layoutSubtreeIfNeeded()
            if CommandLine.arguments.contains("--scroll-end") {
                // 验证滚动：把列表滚到底部，截图应显示最后一项
                if let scroll = Self.findListScrollView(in: view) {
                    let docHeight = scroll.documentView?.bounds.height ?? 0
                    let viewport = scroll.contentView.bounds.height
                    let maxY = max(0, docHeight - viewport)
                    print("SNAPSHOT scroll: doc=\(Int(docHeight)) viewport=\(Int(viewport)) maxY=\(Int(maxY))")
                    scroll.contentView.scroll(to: NSPoint(x: 0, y: maxY))
                    scroll.reflectScrolledClipView(scroll.contentView)
                    view.layoutSubtreeIfNeeded()
                }
            }
            var written = false
            if let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) {
                view.cacheDisplay(in: view.bounds, to: rep)
                if let png = rep.representation(using: .png, properties: [:]) {
                    try? png.write(to: URL(fileURLWithPath: path))
                    written = true
                }
            }
            // 同时导出一份 PDF：控件（NSSwitch 等）在 PDF 绘制路径下的外观更接近真机
            if let pdf = view.dataWithPDF(inside: view.bounds) as Data? {
                try? pdf.write(to: URL(fileURLWithPath: path + ".pdf"))
            }
            print(written ? "SNAPSHOT_OK \(path)" : "SNAPSHOT_FAIL")
        }
    }

    /// 找出内容超出视口的那个 NSScrollView（即文件/文本列表）
    private static func findListScrollView(in view: NSView) -> NSScrollView? {
        var all: [NSScrollView] = []
        func walk(_ v: NSView) {
            if let scroll = v as? NSScrollView { all.append(scroll) }
            for sub in v.subviews { walk(sub) }
        }
        walk(view)
        return all
            .filter { ($0.documentView?.bounds.height ?? 0) > $0.contentView.bounds.height + 1 }
            .max { lhs, rhs in
                lhs.frame.width * lhs.frame.height < rhs.frame.width * rhs.frame.height
            }
    }

    /// 由界面里的 WindowAccessor 回调，锁定真正的主窗口
    func attach(window: NSWindow) {
        if mainWindow === window { return }
        mainWindow = window
        window.isReleasedWhenClosed = false
        window.delegate = self
    }

    /// 找主窗口：优先用已锁定的引用；没有再按「非面板 + 有标题栏」筛，
    /// 不能用 canBecomeMain 判断——隐藏状态下它返回 false，会筛出 nil。
    private func resolveMainWindow() -> NSWindow? {
        if let window = mainWindow { return window }
        let found = NSApp.windows.first {
            !($0 is NSPanel) && $0.styleMask.contains(.titled)
        }
        if let found = found {
            attach(window: found)
        }
        return found
    }

    private func setupMenuBar() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = item.button {
            if let url = Bundle.main.url(forResource: "BrandMark", withExtension: "png"),
               let image = NSImage(contentsOf: url) {
                image.size = NSSize(width: 18, height: 18)
                button.image = image
            } else {
                button.title = "EZ"
            }
            button.toolTip = "EZShare"
        }
        let menu = NSMenu()
        menu.addItem(withTitle: "显示 EZShare", action: #selector(toggleMainWindow(_:)), keyEquivalent: "")
        menu.addItem(withTitle: "启动 / 停止共享", action: #selector(toggleShare(_:)), keyEquivalent: "")
        menu.addItem(NSMenuItem.separator())
        menu.addItem(withTitle: "退出 EZShare", action: #selector(quitApp(_:)), keyEquivalent: "q")
        menu.delegate = self
        item.menu = menu
        statusItem = item
    }

    @objc private func toggleMainWindow(_ sender: Any?) {
        guard let window = resolveMainWindow() else {
            // 窗口还没建好（启动瞬间点菜单），稍后再试
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak self] in
                self?.toggleMainWindow(nil)
            }
            return
        }
        if window.isVisible {
            hideMainWindow(window)
        } else {
            showMainWindow(window)
        }
    }

    private func hideMainWindow(_ window: NSWindow) {
        window.orderOut(nil)
        NSApp.setActivationPolicy(.accessory)
    }

    private func showMainWindow(_ window: NSWindow) {
        NSApp.setActivationPolicy(.regular)
        activateApp()
        window.makeKeyAndOrderFront(nil)
        // 从 accessory 切回 regular 时，第一次 orderFront 偶尔不生效，补一次
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { [weak self, weak window] in
            guard let self = self, let window = window, !window.isVisible else { return }
            self.activateApp()
            window.orderFrontRegardless()
            window.makeKey()
        }
    }

    private func activateApp() {
        if #available(macOS 14.0, *) {
            NSApp.activate()
        } else {
            NSApp.activate(ignoringOtherApps: true)
        }
    }

    @objc private func toggleShare(_ sender: Any?) {
        model?.toggle()
    }

    @objc private func quitApp(_ sender: Any?) {
        NSApp.terminate(nil)
    }
}

extension AppDelegate: NSWindowDelegate {
    /// 点红叉 / Cmd+W 只隐藏窗口，不销毁，保证托盘能再叫出来
    func windowShouldClose(_ sender: NSWindow) -> Bool {
        hideMainWindow(sender)
        return false
    }
}

extension AppDelegate: NSMenuDelegate {
    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.items.first?.title = (resolveMainWindow()?.isVisible ?? false) ? "隐藏 EZShare" : "显示 EZShare"
    }
}

/// 把 SwiftUI 的主窗口交给 AppDelegate，用于托盘的显示 / 隐藏。
/// 用 viewDidMoveToWindow 而不是 makeNSView 里的 async：后者执行时 view 往往还没挂到窗口上，
/// window 为 nil，主窗口就一直没被锁定（v0.0.13 托盘「显示」失灵的根因）。
struct WindowAccessor: NSViewRepresentable {
    final class ProxyView: NSView {
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            guard let window = window else { return }
            AppDelegate.shared?.attach(window: window)
        }
    }

    func makeNSView(context: Context) -> NSView { ProxyView() }
    func updateNSView(_ nsView: NSView, context: Context) {}
}

struct EZShareApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @StateObject private var model = AppModel()

    var body: some Scene {
        WindowGroup("EZShare") {
            ContentView()
                .environmentObject(model)
                .background(WindowAccessor())
                .onAppear { AppDelegate.shared?.model = model }
        }
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentMinSize)
        .commands {
            CommandGroup(replacing: .newItem) {}
            CommandMenu("共享") {
                Button(model.isRunning ? "停止共享" : "启动共享") {
                    model.toggle()
                }
                .keyboardShortcut("r", modifiers: .command)

                Button("在浏览器中打开") {
                    if let url = model.primaryURL { model.openInBrowser(url) }
                }
                .keyboardShortcut("o", modifiers: .command)
                .disabled(model.primaryURL == nil)

                Button("复制访问地址") {
                    if let url = model.primaryURL { model.copy(url) }
                }
                .keyboardShortcut("c", modifiers: [.command, .shift])
                .disabled(model.primaryURL == nil)

                Divider()

                Button("在访达中显示共享目录") {
                    model.revealInFinder()
                }
            }
        }
    }
}

/// 命令行模式：便于在终端或 CI 中直接验证 HTTP 服务。
enum HeadlessRunner {
    private static var keepAlive: HTTPServer?

    static func run() {
        var root = FileManager.default.currentDirectoryPath
        var port: UInt16 = 8080
        var requireCode = false
        var code = ""

        let arguments = CommandLine.arguments
        var index = 1
        while index < arguments.count {
            switch arguments[index] {
            case "--root" where index + 1 < arguments.count:
                root = arguments[index + 1]
                index += 1
            case "--port" where index + 1 < arguments.count:
                port = UInt16(arguments[index + 1]) ?? port
                index += 1
            case "--code" where index + 1 < arguments.count:
                requireCode = true
                code = arguments[index + 1]
                index += 1
            default:
                break
            }
            index += 1
        }

        let settings = ShareSettings(
            rootPath: root,
            allowUpload: true,
            allowDelete: true,
            requireCode: requireCode,
            accessCode: code
        )
        let server = HTTPServer(router: Router(config: ConfigStore(settings)))
        server.onLog = { log in
            print("[\(log.status)] \(log.method) \(log.path) \(log.bytes)B \(log.peer)")
        }
        server.onState = { state in
            switch state {
            case .running(let port):
                print("EZShare listening on http://0.0.0.0:\(port) root=\(root)")
            case .failed(let message):
                print("EZShare failed: \(message)")
                exit(1)
            default:
                break
            }
        }
        keepAlive = server
        server.start(preferredPort: port)
        RunLoop.main.run()
    }
}
