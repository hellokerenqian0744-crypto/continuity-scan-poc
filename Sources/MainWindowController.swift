import Cocoa

/// 主窗口控制器
public final class MainWindowController: NSWindowController {

    public convenience init() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1020, height: 750),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.center()
        window.title = "连续互通文档扫描验证原型 (Continuity Camera POC)"
        window.minSize = NSSize(width: 780, height: 560)
        window.titlebarAppearsTransparent = false
        window.isMovableByWindowBackground = true

        self.init(window: window)
        self.contentViewController = ScanViewController()
    }

    /// 遵从 Apple 官方规范：窗口控制器将连续互通相机请求直接定向至内容控制器
    public override func validRequestor(forSendType sendType: NSPasteboard.PasteboardType?, returnType: NSPasteboard.PasteboardType?) -> Any? {
        if let pasteboardType = returnType, NSImage.imageTypes.contains(pasteboardType.rawValue) {
            return contentViewController
        }
        return super.validRequestor(forSendType: sendType, returnType: returnType)
    }
}
