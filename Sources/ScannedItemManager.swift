import Cocoa
import PDFKit

/// 扫描文件的元数据模型
public struct ScannedFile {
    public enum FileType: String {
        case pdf = "PDF 文档"
        case png = "PNG 图像"
        case unknown = "未知格式"
    }

    public let fileURL: URL
    public let filename: String
    public let fileType: FileType
    public let fileSizeBytes: Int
    public let pageCount: Int?
    public let imageSize: CGSize?
    public let createdAt: Date

    public var fileSizeFormatted: String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useKB, .useMB, .useBytes]
        formatter.countStyle = .file
        return formatter.string(fromByteCount: Int64(fileSizeBytes))
    }
}

/// 扫描文件落盘与数据提取管理器
public final class ScannedItemManager {
    public static let shared = ScannedItemManager()

    /// 扫描文件存放目录
    public let scansDirectoryURL: URL

    private init() {
        if let customDir = ProcessInfo.processInfo.environment["SCANS_DIR"], !customDir.isEmpty {
            scansDirectoryURL = URL(fileURLWithPath: customDir)
        } else {
            // 优先保存在当前工作目录下的 scans/
            // 以 .app 启动时 cwd 为 "/"（只读），此时回退到 ~/Documents/scans
            let cwd = FileManager.default.currentDirectoryPath
            let base = cwd == "/" ? NSHomeDirectory() + "/Documents" : cwd
            scansDirectoryURL = URL(fileURLWithPath: base).appendingPathComponent("scans", isDirectory: true)
        }
        ensureDirectoryExists()
    }

    /// 确保输出目录存在
    public func ensureDirectoryExists() {
        do {
            try FileManager.default.createDirectory(at: scansDirectoryURL, withIntermediateDirectories: true, attributes: nil)
        } catch {
            NSLog("[ScannedItemManager] 创建扫描目录失败: \(error)")
        }
    }

    /// 从 NSPasteboard 中提取扫描文档或图片数据并落盘保存
    public func saveScannedItem(from pasteboard: NSPasteboard) -> Result<ScannedFile, Error> {
        ensureDirectoryExists()

        let availableTypes = pasteboard.types?.map { $0.rawValue } ?? []
        NSLog("[ScannedItemManager] 收到剪贴板数据，包含类型: \(availableTypes)")

        // 1. 优先检测是否为 PDF 文档数据 (iPhone 原生扫描文稿通常生成 PDF 数据流)
        if pasteboard.canReadItem(withDataConformingToTypes: [NSPasteboard.PasteboardType.pdf.rawValue, "com.adobe.pdf"]) {
            if let pdfData = pasteboard.data(forType: .pdf) ?? pasteboard.data(forType: NSPasteboard.PasteboardType("com.adobe.pdf")), !pdfData.isEmpty {
                return savePDFData(pdfData)
            }
        }

        // 2. 检测是否为 PNG / TIFF / JPEG 等图像数据 (拍照或单张扫描)
        let imageTypes = [NSPasteboard.PasteboardType.png.rawValue, NSPasteboard.PasteboardType.tiff.rawValue, "public.png", "public.tiff", "public.jpeg"]
        if pasteboard.canReadItem(withDataConformingToTypes: imageTypes) {
            if let pngData = pasteboard.data(forType: .png), !pngData.isEmpty {
                return saveImageData(pngData, format: .png)
            }
            if let tiffData = pasteboard.data(forType: .tiff), !tiffData.isEmpty {
                if let bitmap = NSBitmapImageRep(data: tiffData),
                   let convertedPNG = bitmap.representation(using: .png, properties: [:]) {
                    return saveImageData(convertedPNG, format: .png)
                }
                return saveImageData(tiffData, format: .png)
            }
        }

        // 3. 通用 NSImage 降级回退
        if let image = NSImage(pasteboard: pasteboard) {
            if let tiffData = image.tiffRepresentation,
               let bitmap = NSBitmapImageRep(data: tiffData),
               let pngData = bitmap.representation(using: .png, properties: [:]) {
                return saveImageData(pngData, format: .png, size: image.size)
            }
        }

        let error = NSError(
            domain: "ScannedItemManager",
            code: -1,
            userInfo: [NSLocalizedDescriptionKey: "未能从剪贴板解析出有效的 PDF 或图像数据流 (类型: \(availableTypes))"]
        )
        return .failure(error)
    }

    /// 保存 PDF 数据到 scans 目录
    public func savePDFData(_ data: Data) -> Result<ScannedFile, Error> {
        let destinationURL = generateUniqueFileURL(extension: "pdf")
        do {
            try data.write(to: destinationURL, options: .atomic)

            var pageCount: Int? = nil
            if let pdfDoc = PDFDocument(data: data) {
                pageCount = pdfDoc.pageCount
            }

            let file = ScannedFile(
                fileURL: destinationURL,
                filename: destinationURL.lastPathComponent,
                fileType: .pdf,
                fileSizeBytes: data.count,
                pageCount: pageCount,
                imageSize: nil,
                createdAt: Date()
            )
            NSLog("[ScannedItemManager] 成功保存 PDF 文档: \(destinationURL.path), 页数: \(pageCount ?? 1), 大小: \(data.count) 字节")
            return .success(file)
        } catch {
            return .failure(error)
        }
    }

    /// 保存图像数据到 scans 目录
    public func saveImageData(_ data: Data, format: ScannedFile.FileType, size: CGSize? = nil) -> Result<ScannedFile, Error> {
        let fileExtension = (format == .pdf) ? "pdf" : "png"
        let destinationURL = generateUniqueFileURL(extension: fileExtension)
        do {
            try data.write(to: destinationURL, options: .atomic)

            var resolvedSize = size
            if resolvedSize == nil, let image = NSImage(data: data) {
                resolvedSize = image.size
            }

            let file = ScannedFile(
                fileURL: destinationURL,
                filename: destinationURL.lastPathComponent,
                fileType: format,
                fileSizeBytes: data.count,
                pageCount: nil,
                imageSize: resolvedSize,
                createdAt: Date()
            )
            NSLog("[ScannedItemManager] 成功保存图像文件: \(destinationURL.path), 尺寸: \(resolvedSize ?? .zero), 大小: \(data.count) 字节")
            return .success(file)
        } catch {
            return .failure(error)
        }
    }

    /// 生成带时间戳且不重名的文件路径
    private func generateUniqueFileURL(extension ext: String) -> URL {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd_HHmmss"
        let timestamp = formatter.string(from: Date())

        var candidate = scansDirectoryURL.appendingPathComponent("scan_\(timestamp).\(ext)")
        var index = 1
        while FileManager.default.fileExists(atPath: candidate.path) {
            candidate = scansDirectoryURL.appendingPathComponent("scan_\(timestamp)_\(index).\(ext)")
            index += 1
        }
        return candidate
    }
}
