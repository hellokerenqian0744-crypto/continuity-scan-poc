import AppKit

// 极简 POC：通过 NSServicesMenuRequestor 接收 Continuity Camera（扫描文档）回传数据

final class ScanView: NSView, NSServicesMenuRequestor {
    var onStatus: ((String) -> Void)?
    private let scansDir = URL(fileURLWithPath: ProcessInfo.processInfo.environment["SCANS_DIR"] ?? NSHomeDirectory() + "/Desktop/scans")

    override var acceptsFirstResponder: Bool { true }

    // 声明可接收的类型，系统据此在菜单中显示 “Import from iPhone → Scan Documents”
    override func validRequestor(forSendType sendType: NSPasteboard.PasteboardType?,
                                returnType: NSPasteboard.PasteboardType?) -> Any? {
        if sendType == nil, let r = returnType, Self.accepted.contains(r) { return self }
        return super.validRequestor(forSendType: sendType, returnType: returnType)
    }

    static let accepted: [NSPasteboard.PasteboardType] = [.pdf, .png, .tiff]

    func readSelection(from pboard: NSPasteboard) -> Bool {
        try? FileManager.default.createDirectory(at: scansDir, withIntermediateDirectories: true)
        let ts = Int(Date().timeIntervalSince1970)
        for (type, ext) in [(NSPasteboard.PasteboardType.pdf, "pdf"), (.png, "png"), (.tiff, "tiff")] {
            if let data = pboard.data(forType: type) {
                let url = scansDir.appendingPathComponent("scan_\(ts).\(ext)")
                do {
                    try data.write(to: url)
                    onStatus?("已保存: \(url.path) (\(data.count) bytes)")
                    print("SAVED \(url.path)")
                    return true
                } catch { onStatus?("写入失败: \(error)"); return false }
            }
        }
        onStatus?("剪贴板无可识别数据: \(pboard.types ?? [])")
        return false
    }

    // 右键菜单中也会出现 Import from iPhone
    override func menu(for event: NSEvent) -> NSMenu? {
        let m = NSMenu()
        m.addItem(withTitle: "扫描错题 (Continuity Camera)", action: nil, keyEquivalent: "")
        return m
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    var window: NSWindow!
    func applicationDidFinishLaunching(_ n: Notification) {
        NSApp.servicesProvider = nil
        let view = ScanView(frame: NSRect(x: 0, y: 0, width: 480, height: 200))
        let label = NSTextField(labelWithString: "点击本窗口 → 菜单栏 File ▸ Import from iPhone or iPad ▸ Scan Documents\n（或右键窗口）")
        label.frame = NSRect(x: 20, y: 80, width: 440, height: 60)
        view.addSubview(label)
        view.onStatus = { label.stringValue = $0 }
        window = NSWindow(contentRect: view.frame, styleMask: [.titled, .closable],
                          backing: .buffered, defer: false)
        window.title = "Continuity Scan POC"
        window.contentView = view
        window.makeKeyAndOrderFront(nil)
        window.makeFirstResponder(view)
        NSApp.activate(ignoringOtherApps: true)
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ s: NSApplication) -> Bool { true }
}

let app = NSApplication.shared
app.setActivationPolicy(.regular)
let menu = NSMenu(); let appItem = NSMenuItem(); menu.addItem(appItem)
let appMenu = NSMenu(); appMenu.addItem(withTitle: "Quit", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
appItem.submenu = appMenu
let fileItem = NSMenuItem(title: "File", action: nil, keyEquivalent: ""); menu.addItem(fileItem)
fileItem.submenu = NSMenu(title: "File")
let editItem = NSMenuItem(title: "Edit", action: nil, keyEquivalent: ""); menu.addItem(editItem)
editItem.submenu = NSMenu(title: "Edit")
app.mainMenu = menu
let delegate = AppDelegate(); app.delegate = delegate
app.run()
