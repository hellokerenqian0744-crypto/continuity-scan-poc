import Cocoa
import PDFKit

public protocol ScanCanvasViewDelegate: AnyObject {
    func canvasDidReceivePasteboardData(_ pasteboard: NSPasteboard)
    func canvasRequestShowMenu(at point: NSPoint, for view: NSView)
}

/// 扫描展示画布视图，支持右键直接唤起连续互通相机并接收剪贴板回调
public final class ScanCanvasView: NSView, NSServicesMenuRequestor {
    public weak var delegate: ScanCanvasViewDelegate?

    // 内部子视图
    private var pdfView: PDFView?
    private var imageView: NSImageView?
    private let placeholderView = NSStackView()
    private let placeholderIconLabel = NSTextField(labelWithString: "📄")
    private let placeholderTitleLabel = NSTextField(labelWithString: "等待错题扫描输入")
    private let placeholderSubtitleLabel = NSTextField(labelWithString: "点击上方「📷 扫描错题 (Continuity Camera)」\n或在此区域右键点击，从附近已登录同一 Apple ID 的 iPhone / iPad 扫描文稿")

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        setupUI()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupUI()
    }

    private func setupUI() {
        wantsLayer = true
        layer?.backgroundColor = NSColor.windowBackgroundColor.cgColor
        layer?.cornerRadius = 10
        layer?.borderWidth = 1.5
        layer?.borderColor = NSColor.separatorColor.cgColor

        // 占位提示视图配置
        placeholderView.orientation = .vertical
        placeholderView.alignment = .centerX
        placeholderView.spacing = 12
        placeholderView.translatesAutoresizingMaskIntoConstraints = false

        placeholderIconLabel.font = NSFont.systemFont(ofSize: 48)
        placeholderIconLabel.alignment = .center

        placeholderTitleLabel.font = NSFont.systemFont(ofSize: 18, weight: .semibold)
        placeholderTitleLabel.textColor = NSColor.labelColor
        placeholderTitleLabel.alignment = .center

        placeholderSubtitleLabel.font = NSFont.systemFont(ofSize: 13, weight: .regular)
        placeholderSubtitleLabel.textColor = NSColor.secondaryLabelColor
        placeholderSubtitleLabel.alignment = .center
        placeholderSubtitleLabel.lineBreakMode = .byWordWrapping
        placeholderSubtitleLabel.maximumNumberOfLines = 3

        placeholderView.addArrangedSubview(placeholderIconLabel)
        placeholderView.addArrangedSubview(placeholderTitleLabel)
        placeholderView.addArrangedSubview(placeholderSubtitleLabel)

        addSubview(placeholderView)
        NSLayoutConstraint.activate([
            placeholderView.centerXAnchor.constraint(equalTo: centerXAnchor),
            placeholderView.centerYAnchor.constraint(equalTo: centerYAnchor),
            placeholderView.leadingAnchor.constraint(greaterThanOrEqualTo: leadingAnchor, constant: 40),
            placeholderView.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -40)
        ])
    }

    // MARK: - 第一响应者与连续互通相机协议

    public override var acceptsFirstResponder: Bool {
        return true
    }

    public override func becomeFirstResponder() -> Bool {
        layer?.borderColor = NSColor.controlAccentColor.cgColor
        return super.becomeFirstResponder()
    }

    public override func resignFirstResponder() -> Bool {
        layer?.borderColor = NSColor.separatorColor.cgColor
        return super.resignFirstResponder()
    }

    public override func mouseDown(with event: NSEvent) {
        window?.makeFirstResponder(self)
        super.mouseDown(with: event)
    }

    /// 告知系统本视图能够接收连续互通相机的数据 (Images / PDF)
    public override func validRequestor(forSendType sendType: NSPasteboard.PasteboardType?, returnType: NSPasteboard.PasteboardType?) -> Any? {
        if let pasteboardType = returnType, NSImage.imageTypes.contains(pasteboardType.rawValue) {
            return self
        }
        return super.validRequestor(forSendType: sendType, returnType: returnType)
    }

    /// 连续互通相机扫描完成后，系统通过此方法回传数据
    public func readSelection(from pasteboard: NSPasteboard) -> Bool {
        delegate?.canvasDidReceivePasteboardData(pasteboard)
        return true
    }

    /// 右键菜单：AppKit 会自动在此上下文中注入“从 iPhone 或 iPad 导入”菜单项
    public override func menu(for event: NSEvent) -> NSMenu? {
        window?.makeFirstResponder(self)

        let menu = NSMenu(title: "Context Menu")
        let itemHeader = NSMenuItem(title: "连续互通错题扫描", action: nil, keyEquivalent: "")
        itemHeader.isEnabled = false
        menu.addItem(itemHeader)
        menu.addItem(NSMenuItem.separator())

        // 显式指定 importFromDeviceIdentifier，确保系统发现设备并挂载文稿扫描与拍照选项
        let deviceItem = NSMenuItem(title: "从 iPhone 或 iPad 导入", action: nil, keyEquivalent: "")
        deviceItem.identifier = NSMenuItem.importFromDeviceIdentifier
        menu.addItem(deviceItem)

        return menu
    }

    // MARK: - 内容渲染

    /// 显示 PDF 文档
    public func displayPDF(from url: URL) {
        clearPreview()
        placeholderView.isHidden = true

        let pdf = PDFView(frame: bounds)
        pdf.autoresizingMask = [.width, .height]
        pdf.autoScales = true
        pdf.displayMode = .singlePageContinuous
        pdf.displayDirection = .vertical
        pdf.document = PDFDocument(url: url)
        addSubview(pdf)
        self.pdfView = pdf
    }

    /// 显示图片
    public func displayImage(_ image: NSImage) {
        clearPreview()
        placeholderView.isHidden = true

        let iv = NSImageView(frame: bounds)
        iv.autoresizingMask = [.width, .height]
        iv.imageScaling = .scaleProportionallyUpOrDown
        iv.image = image
        addSubview(iv)
        self.imageView = iv
    }

    /// 清空当前预览，恢复占位提示
    public func clearPreview() {
        pdfView?.removeFromSuperview()
        pdfView = nil
        imageView?.removeFromSuperview()
        imageView = nil
        placeholderView.isHidden = false
    }
}
