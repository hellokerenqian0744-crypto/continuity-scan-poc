import Cocoa
import PDFKit

/// 连续互通文档扫描原型主控制器
public final class ScanViewController: NSViewController, ScanCanvasViewDelegate, NSServicesMenuRequestor {

    // MARK: - UI 组件
    private let topBar = NSStackView()
    private let scanButton = NSButton()
    private let openFolderButton = NSButton()
    private let mockScanButton = NSButton()
    private let clearButton = NSButton()
    private let statusLabel = NSTextField(labelWithString: "🟢 连续互通就绪")

    private let canvasView = ScanCanvasView()

    // 底部控制与日志区域
    private let bottomContainer = NSStackView()
    private let lastScannedInfoLabel = NSTextField(labelWithString: "暂无扫描文件")
    private let revealInFinderButton = NSButton()
    private let logTextView = NSTextView()
    private let logScrollView = NSScrollView()

    // 最近扫描的文件
    private var lastScannedFile: ScannedFile?

    // MARK: - 生命周期

    public override func loadView() {
        let container = NSView()
        container.wantsLayer = true
        container.layer?.backgroundColor = NSColor.windowBackgroundColor.cgColor
        self.view = container
    }

    public override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        canvasView.delegate = self
        appendLog("【系统初始化】连续互通文档扫描验证原型已加载")
        appendLog("【存储目录】\(ScannedItemManager.shared.scansDirectoryURL.path)")
        appendLog("【就绪状态】AppKit 第一响应者链及 validRequestor 监听已就绪")
    }

    public override func viewDidAppear() {
        super.viewDidAppear()
        view.window?.makeFirstResponder(canvasView)
    }

    // MARK: - UI 布局设置

    private func setupUI() {
        setupTopBar()
        setupBottomPanel()

        canvasView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(topBar)
        view.addSubview(canvasView)
        view.addSubview(bottomContainer)

        NSLayoutConstraint.activate([
            // 顶部工具栏
            topBar.topAnchor.constraint(equalTo: view.topAnchor, constant: 14),
            topBar.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            topBar.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            topBar.heightAnchor.constraint(equalToConstant: 38),

            // 画布居中
            canvasView.topAnchor.constraint(equalTo: topBar.bottomAnchor, constant: 12),
            canvasView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            canvasView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            canvasView.bottomAnchor.constraint(equalTo: bottomContainer.topAnchor, constant: -12),

            // 底部日志与信息区
            bottomContainer.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            bottomContainer.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            bottomContainer.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -14),
            bottomContainer.heightAnchor.constraint(equalToConstant: 160)
        ])
    }

    private func setupTopBar() {
        topBar.orientation = .horizontal
        topBar.alignment = .centerY
        topBar.spacing = 10
        topBar.translatesAutoresizingMaskIntoConstraints = false

        // 核心扫描按钮
        scanButton.title = "📷 扫描错题 (Continuity Camera)"
        scanButton.bezelStyle = .rounded
        scanButton.controlSize = .large
        scanButton.font = NSFont.systemFont(ofSize: 14, weight: .bold)
        scanButton.target = self
        scanButton.action = #selector(scanButtonClicked(_:))
        topBar.addArrangedSubview(scanButton)

        // 打开目录按钮
        openFolderButton.title = "📁 打开 scans 目录"
        openFolderButton.bezelStyle = .rounded
        openFolderButton.controlSize = .regular
        openFolderButton.target = self
        openFolderButton.action = #selector(openFolderButtonClicked(_:))
        topBar.addArrangedSubview(openFolderButton)

        // 模拟测试回传按钮
        mockScanButton.title = "🧪 模拟回传测试"
        mockScanButton.bezelStyle = .rounded
        mockScanButton.controlSize = .regular
        mockScanButton.target = self
        mockScanButton.action = #selector(mockScanButtonClicked(_:))
        topBar.addArrangedSubview(mockScanButton)

        // 清空按钮
        clearButton.title = "🗑️ 清除预览"
        clearButton.bezelStyle = .rounded
        clearButton.controlSize = .regular
        clearButton.target = self
        clearButton.action = #selector(clearButtonClicked(_:))
        topBar.addArrangedSubview(clearButton)

        // 弹性占位
        let spacer = NSView()
        spacer.setContentHuggingPriority(.defaultLow, for: .horizontal)
        topBar.addArrangedSubview(spacer)

        // 状态指示
        statusLabel.font = NSFont.systemFont(ofSize: 12, weight: .medium)
        statusLabel.textColor = NSColor.secondaryLabelColor
        topBar.addArrangedSubview(statusLabel)
    }

    private func setupBottomPanel() {
        bottomContainer.orientation = .vertical
        bottomContainer.alignment = .leading
        bottomContainer.spacing = 6
        bottomContainer.translatesAutoresizingMaskIntoConstraints = false

        // 状态信息行
        let infoBar = NSStackView()
        infoBar.orientation = .horizontal
        infoBar.alignment = .centerY
        infoBar.spacing = 8
        infoBar.translatesAutoresizingMaskIntoConstraints = false

        lastScannedInfoLabel.font = NSFont.systemFont(ofSize: 12, weight: .medium)
        lastScannedInfoLabel.textColor = NSColor.labelColor
        infoBar.addArrangedSubview(lastScannedInfoLabel)

        revealInFinderButton.title = "在 Finder 中定位"
        revealInFinderButton.bezelStyle = .inline
        revealInFinderButton.controlSize = .small
        revealInFinderButton.target = self
        revealInFinderButton.action = #selector(revealInFinderClicked(_:))
        revealInFinderButton.isHidden = true
        infoBar.addArrangedSubview(revealInFinderButton)

        bottomContainer.addArrangedSubview(infoBar)

        // 日志控制台
        logTextView.isEditable = false
        logTextView.isSelectable = true
        logTextView.font = NSFont.monospacedSystemFont(ofSize: 11, weight: .regular)
        logTextView.textColor = NSColor.secondaryLabelColor
        logTextView.backgroundColor = NSColor.controlBackgroundColor

        logScrollView.documentView = logTextView
        logScrollView.hasVerticalScroller = true
        logScrollView.hasHorizontalScroller = false
        logScrollView.autohidesScrollers = true
        logScrollView.borderType = .bezelBorder
        logScrollView.translatesAutoresizingMaskIntoConstraints = false

        bottomContainer.addArrangedSubview(logScrollView)

        NSLayoutConstraint.activate([
            infoBar.widthAnchor.constraint(equalTo: bottomContainer.widthAnchor),
            logScrollView.widthAnchor.constraint(equalTo: bottomContainer.widthAnchor),
            logScrollView.heightAnchor.constraint(equalToConstant: 130)
        ])
    }

    // MARK: - 事件响应

    /// 点击“扫描错题 (Continuity Camera)”按钮：呼出连续互通菜单
    @objc private func scanButtonClicked(_ sender: NSButton) {
        appendLog("【操作】点击「扫描错题」按钮，准备弹出连续互通菜单...")
        view.window?.makeFirstResponder(canvasView)

        let menu = NSMenu(title: "连续互通错题扫描")
        let header = NSMenuItem(title: "选择附近的设备进行扫描 / 拍照：", action: nil, keyEquivalent: "")
        header.isEnabled = false
        menu.addItem(header)
        menu.addItem(NSMenuItem.separator())

        // 关键：挂载系统导入标识符
        let cameraMenuItem = NSMenuItem(title: "从 iPhone 或 iPad 导入", action: nil, keyEquivalent: "")
        cameraMenuItem.identifier = NSMenuItem.importFromDeviceIdentifier
        menu.addItem(cameraMenuItem)

        menu.addItem(NSMenuItem.separator())
        let tipItem = NSMenuItem(title: "提示：需保持 iPhone 屏幕解锁并在同一 Wi-Fi/蓝牙范围", action: nil, keyEquivalent: "")
        tipItem.isEnabled = false
        menu.addItem(tipItem)

        // 优先使用上下文菜单方式弹出（触发系统服务插件动态加载）
        if let event = NSApp.currentEvent {
            NSMenu.popUpContextMenu(menu, with: event, for: sender)
        } else {
            let point = NSPoint(x: 0, y: sender.bounds.height)
            menu.popUp(positioning: nil, at: point, in: sender)
        }
    }

    @objc private func openFolderButtonClicked(_ sender: NSButton) {
        let scansDir = ScannedItemManager.shared.scansDirectoryURL
        ScannedItemManager.shared.ensureDirectoryExists()
        NSWorkspace.shared.open(scansDir)
        appendLog("【操作】已在 Finder 中打开扫描输出目录: \(scansDir.path)")
    }

    @objc private func mockScanButtonClicked(_ sender: NSButton) {
        appendLog("【测试】触发模拟错题文档回传流程...")
        performMockScan()
    }

    @objc private func clearButtonClicked(_ sender: NSButton) {
        canvasView.clearPreview()
        lastScannedFile = nil
        lastScannedInfoLabel.stringValue = "预览已清空"
        revealInFinderButton.isHidden = true
        appendLog("【操作】已清空当前画布预览")
    }

    @objc private func revealInFinderClicked(_ sender: NSButton) {
        guard let file = lastScannedFile else { return }
        NSWorkspace.shared.activateFileViewerSelecting([file.fileURL])
    }

    // MARK: - 连续互通与响应者链处理

    public override func validRequestor(forSendType sendType: NSPasteboard.PasteboardType?, returnType: NSPasteboard.PasteboardType?) -> Any? {
        if let pasteboardType = returnType, NSImage.imageTypes.contains(pasteboardType.rawValue) {
            return self
        }
        return super.validRequestor(forSendType: sendType, returnType: returnType)
    }

    public func readSelection(from pasteboard: NSPasteboard) -> Bool {
        handleIncomingPasteboard(pasteboard)
        return true
    }

    public func canvasDidReceivePasteboardData(_ pasteboard: NSPasteboard) {
        handleIncomingPasteboard(pasteboard)
    }

    public func canvasRequestShowMenu(at point: NSPoint, for view: NSView) {
        scanButtonClicked(scanButton)
    }

    /// 核心数据处理：接收 NSPasteboard 中的 PDF 或图像数据并完成落盘与展示
    private func handleIncomingPasteboard(_ pasteboard: NSPasteboard) {
        let types = pasteboard.types?.map { $0.rawValue } ?? []
        appendLog("【数据回传】检测到剪贴板数据流，类型: \(types.joined(separator: ", "))")

        let result = ScannedItemManager.shared.saveScannedItem(from: pasteboard)
        switch result {
        case .success(let scannedFile):
            self.lastScannedFile = scannedFile
            appendLog("【落盘成功】文件已自动保存: \(scannedFile.filename) (\(scannedFile.fileSizeFormatted), \(scannedFile.fileType.rawValue))")
            appendLog("【完整路径】\(scannedFile.fileURL.path)")

            // 更新 UI 提示与展示
            DispatchQueue.main.async { [weak self] in
                guard let self = self else { return }
                self.lastScannedInfoLabel.stringValue = "✅ 已保存: \(scannedFile.filename) (\(scannedFile.fileSizeFormatted))"
                self.revealInFinderButton.isHidden = false

                if scannedFile.fileType == .pdf {
                    self.canvasView.displayPDF(from: scannedFile.fileURL)
                } else if let image = NSImage(contentsOf: scannedFile.fileURL) {
                    self.canvasView.displayImage(image)
                }
            }

        case .failure(let error):
            appendLog("【落盘失败】解析剪贴板数据错误: \(error.localizedDescription)")
            NSSound.beep()
        }
    }

    // MARK: - 模拟测试数据生成 (Mock Scan)

    private func performMockScan() {
        // 创建一个包含错题样本的模拟 PDF 文档并推送到剪贴板，验证完整链路
        let pdfData = generateMockQuestionPDFData()
        let pboard = NSPasteboard.general
        pboard.clearContents()
        pboard.setData(pdfData, forType: .pdf)

        appendLog("【测试】已向 NSPasteboard 注入模拟错题文档数据 (PDF: \(pdfData.count) 字节)")
        // 调用 readSelection 验证提取和落盘
        _ = readSelection(from: pboard)
    }

    private func generateMockQuestionPDFData() -> Data {
        let pageRect = CGRect(x: 0, y: 0, width: 595, height: 842) // A4 尺寸
        let pdfData = NSMutableData()
        guard let consumer = CGDataConsumer(data: pdfData as CFMutableData),
              let context = CGContext(consumer: consumer, mediaBox: nil, nil) else {
            return Data()
        }

        var box = pageRect
        context.beginPage(mediaBox: &box)

        // 绘制模拟文档背景
        context.setFillColor(CGColor(gray: 0.98, alpha: 1.0))
        context.fill(pageRect)

        // 绘制标题与错题内容
        let titleAttributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.boldSystemFont(ofSize: 22),
            .foregroundColor: NSColor.labelColor
        ]
        let bodyAttributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 14),
            .foregroundColor: NSColor.labelColor
        ]
        let noteAttributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 12),
            .foregroundColor: NSColor.secondaryLabelColor
        ]

        let titleStr = NSAttributedString(string: "高中数学典型错题摘录 (Continuity Camera 模拟)", attributes: titleAttributes)
        let bodyStr = NSAttributedString(string: "【题目】已知函数 f(x) = ln(x) - ax^2 + (2-a)x 在 (0, +∞) 上单调递减，求实数 a 的取值范围。\n\n【解题关键点】\n1. 求导得 f'(x) = 1/x - 2ax + (2-a) = (-2ax^2 + (2-a)x + 1) / x\n2. 函数在 (0, +∞) 上单调递减，等价于对任意 x > 0，f'(x) ≤ 0 恒成立；\n3. 分离参数或判别式讨论：当 a ≥ 1 时满足条件。\n\n【订正总结】注意导数符号与定义域边界，避免忽略 x > 0 的限制条件。", attributes: bodyAttributes)
        let stampStr = NSAttributedString(string: "生成时间: \(Date()) | 连续互通原生扫描 POC 验证通过", attributes: noteAttributes)

        titleStr.draw(at: CGPoint(x: 50, y: 760))
        bodyStr.draw(in: CGRect(x: 50, y: 350, width: 495, height: 380))
        stampStr.draw(at: CGPoint(x: 50, y: 60))

        context.endPage()
        context.closePDF()
        return pdfData as Data
    }

    // MARK: - 日志工具

    private func appendLog(_ message: String) {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss"
        let timestamp = formatter.string(from: Date())
        let formattedMessage = "[\(timestamp)] \(message)\n"

        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            self.logTextView.string += formattedMessage
            self.logTextView.scrollToEndOfDocument(nil)
        }
        NSLog(message)
    }
}
