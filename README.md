# macOS 原生连续互通文档扫描极简验证原型 (Continuity Camera POC)

本项目为针对 **Mac 端的连续互通相机（Continuity Camera - 扫描文稿 / 拍照）** 原生能力极简验证原型（POC）。

用于验证：在 Mac 端通过原生 AppKit 代码与原生窗口界面，一键枚举并唤起附近已配对 iPhone 的“原生文档扫描（Scan Documents）”功能，在手机完成扫描后无缝接收数据流（PDF / 图像）并自动落盘保存到本地 `./scans` 目录。

---

## 一、技术原理与架构

macOS 连续互通相机（Continuity Camera）是 Apple 在 macOS 10.14+ 引入的系统级服务，其底层并非单纯通过传统 URL Scheme 或私有 CLI 唤起，而是深度集成在 **AppKit 响应者链（Responder Chain）** 与 **系统服务机制（Services Architecture）** 中：

```mermaid
sequenceDiagram
    autonumber
    actor User as 用户
    participant MacApp as Mac 原型 (ContinuityScanPOC)
    participant AppKit as macOS AppKit / 系统服务
    participant iPhone as 附近 iPhone (同一 Apple ID)
    participant Disk as 本地磁盘 (./scans/)

    User->>MacApp: 点击「📷 扫描错题」或右键画布
    MacApp->>AppKit: 激活第一响应者并弹出菜单 (绑定 importFromDeviceIdentifier)
    AppKit->>AppKit: 遍历 validRequestor(forSendType:returnType:)
    MacApp-->>AppKit: 声明支持 NSImage / PDF 剪贴板类型
    AppKit->>iPhone: 发现附近配对设备，列出「拍照 / 扫描文稿」
    User->>iPhone: 点击「扫描文稿」，手机唤起原生扫描界面
    User->>iPhone: 对准试卷/错题扫描多页并点击「存储」
    iPhone->>AppKit: 无线回传扫描生成的 PDF 数据流
    AppKit->>MacApp: 将数据置于剪贴板并调用 readSelection(from: pasteboard)
    MacApp->>Disk: 自动保存为 ./scans/scan_YYYYMMDD_HHmmss.pdf
    MacApp->>User: 界面渲染 PDF 预览，记录日志，支持一键在 Finder 打开
```

### 关键实现细节
1. **设备发现与菜单集成**：
   - 在应用菜单栏（`文件` 菜单）与界面弹出菜单中配置 `NSMenuItem.importFromDeviceIdentifier` (`NSMenuItemImportFromDeviceIdentifier`)。
   - macOS 会通过低功耗蓝牙（BLE）与 Wi-Fi 自动扫描附近处于解锁状态、登录相同 Apple ID 的 iOS 设备，并动态注入「拍照 (Take Photo)」、「扫描文稿 (Scan Documents)」、「添加速绘 (Add Sketch)」子选项。
2. **响应者链验证 (`validRequestor`)**：
   - 视图控制器 `ScanViewController` 与画布 `ScanCanvasView` 均实现 `NSServicesMenuRequestor` 协议。
   - 响应 `validRequestor(forSendType:returnType:)`，向系统报告能够接收 `NSImage.imageTypes`（包含 PDF、PNG、TIFF 等 60 余种图像数据格式）。
3. **数据捕获与自动落盘 (`readSelection`)**：
   - 实现 `readSelection(from pasteboard: NSPasteboard) -> Bool`。
   - iPhone 原生扫描文稿时回传的是高质量的 **PDF 数据流**（多页合并）；若是拍照则回传高分辨率位图。
   - `ScannedItemManager` 自动解析数据类型，生成带时间戳的不重名文件（`scan_YYYYMMDD_HHmmss.pdf` 或 `.png`），保存在本地 `./scans` 目录。
4. **即时渲染与日志监控**：
   - 页面内置 `PDFView`（支持多页上下滚动、自适应缩放）与 `NSImageView`。
   - 底部提供毫秒级实时日志面板，详细记录响应者链激活、设备回传数据类型、落盘路径及字节大小。

---

## 二、目录结构

```text
.
├── README.md                      # 验证原型设计、原理与测试指引
├── run_poc.sh                     # 一键编译、打包与运行脚本
├── Resources/
│   └── Info.plist                 # Bundle 配置与相机权限描述
├── Sources/
│   ├── main.swift                 # 应用入口与生命周期启动
│   ├── AppDelegate.swift          # 主菜单构建（包含 importFromDeviceIdentifier）
│   ├── MainWindowController.swift # 主窗口控制器与响应者路由
│   ├── ScanViewController.swift   # 核心控制器：工具栏、状态、日志、readSelection
│   ├── ScanCanvasView.swift       # 画布视图：PDFView/ImageView 宿主、右键菜单
│   └── ScannedItemManager.swift   # 文件落盘逻辑：时间戳命名、格式判定、元数据提取
└── scans/                         # 自动生成的扫描文档落盘目录
```

---

## 三、快速开始与编译运行

本项目不依赖任何外部第三方 CocoaPods 或 SPM 依赖，仅基于 macOS 原生 `AppKit` 与 `PDFKit`。

### 1. 编译并直接运行
在当前工作区终端中执行：
```bash
./run_poc.sh
```
该脚本会自动完成：
- 源码优化编译 (`swiftc`)
- 打包标准 macOS 应用包 (`ContinuityScanPOC.app`)
- 自动完成本地临时签名 (`codesign`)
- 自动创建本地 `./scans` 存储目录
- 直接启动并在桌面呈现应用原生窗口

### 2. 仅编译模式
```bash
./run_poc.sh --build-only
```

---

## 四、测试指引

### 场景 A：使用真实 iPhone 进行“连续互通文档扫描”端到端测试
1. **硬件与系统准备**：
   - Mac：macOS 13.0 或更高版本（实测 macOS 14/15/26+ 均完全兼容）；
   - iPhone：iOS 12 或更高版本；
   - 确保两台设备登录 **同一个 Apple ID（iCloud 账号）**，并开启双重认证；
   - 确保两台设备均开启 **蓝牙** 与 **Wi-Fi**；
   - 保持 iPhone 处于 **屏幕解锁** 状态，且放在 Mac 电脑附近。
2. **触发扫描**：
   - 打开运行中的 `ContinuityScanPOC` 窗口；
   - **方式一（按钮）**：点击窗口顶部最显眼的 `📷 扫描错题 (Continuity Camera)` 按钮；
   - **方式二（右键）**：在中心空白画布区域直接单指轻点右键；
   - **方式三（菜单栏）**：点击 Mac 屏幕最顶部菜单栏的 `文件` -> `从 iPhone 或 iPad 导入`；
   - 稍候 1~2 秒，在弹出的菜单中可以看到您的 iPhone 名称（例如 `xxx 的 iPhone`），点击其子项 **「扫描文稿 (Scan Documents)」**。
3. **完成扫描**：
   - 您的 iPhone 屏幕将自动被唤起并进入黄色框边缘检测的原生文档扫描界面；
   - 将摄像头对准纸质试卷、错题本或书籍，扫描仪将自动抓取校正边缘，支持连续扫描多页；
   - 在 iPhone 右下角点击 **「存储 (Save)」**。
4. **验证验收标准**：
   - **数据回传**：iPhone 存储后，Mac 端日志面板立即打印 `[数据回传] 检测到剪贴板数据流，类型: com.adobe.pdf...`；
   - **自动落盘**：文件自动写入本地 `./scans/scan_YYYYMMDD_HHmmss.pdf`；
   - **内容渲染**：Mac 窗口中心区域即刻以原生 `PDFView` 渲染出刚才扫描的错题多页高清矢量文档；
   - **快捷定位**：点击窗口底部的 `在 Finder 中定位` 或顶部的 `📁 打开 scans 目录`，可直接查看落盘的扫描源文件。

---

### 场景 B：离线 / 单机纯模拟测试 (Mock Test)
若手边暂时没有可配对的 iPhone，可点击窗口顶部的 **`🧪 模拟回传测试`** 按钮：
- 原型程序将动态在内存中绘制一个典型的“高中数学导数错题摘录”矢量 PDF 文档；
- 将模拟数据压入系统剪贴板通道，直接触发 `readSelection(from:)` 回调链路；
- 验证从 **格式判定 -> 时间戳唯一命名 -> 本地磁盘写入 -> PDFView 加载渲染** 的完整数据管道。

---

## 五、验收结论与技术可行性总结

| 验证项 | 验证结果 | 说明 |
| :--- | :---: | :--- |
| **Mac 端一键呼起配对 iPhone** | **完全可行** | 通过 `NSMenuItem.importFromDeviceIdentifier` + `validRequestor` 机制，系统自动完成 BLE 握手与设备枚举，无需编写复杂的私有底层蓝牙/网络传输协议。 |
| **文档原生多页扫描与梯形校正** | **完全可行** | 依托 iOS 原生 VisionKit 扫描引擎，手机端自带文档边缘识别、角度梯形矫正、黑白滤镜增强及连续多页聚合。 |
| **数据回传与自动落盘** | **完全可行** | 用户点击 iPhone 存储后，数据以系统级剪贴板流形式推送至 Mac，通过 AppKit `readSelection` 拦截并持久化为 `./scans/scan_*.pdf`。 |
| **后续产品化集成路径** | **清晰简便** | 核心逻辑仅包含 `ScannedItemManager` 与标准 AppKit 响应者协议，可直接封装为 MenuBar 菜单栏常驻工具、SwiftUI 插件或错题本学习工具主程序的输入模块。 |

---

## 六、常见问题与排查 (Troubleshooting)

1. **点击后菜单中未显示我的 iPhone？**
   - 检查 iPhone 是否熄屏锁屏（iOS 要求设备解锁以确保隐私安全）；
   - 检查 Mac 和 iPhone 是否开启了“隔空投送”与“蓝牙”，并处于同一局域网；
   - 在 Mac 系统设置 -> Apple ID 中确认与手机登录账号一致。若偶发设备未响应，在 iPhone 上轻点一次控制中心的蓝牙开关重新激活广播即可。
2. **提示“未能从剪贴板解析出有效数据”？**
   - 确保在 iPhone 扫描界面点击的是「存储」，而不是取消；
   - 原型程序支持 PDF 与所有通用图片格式（PNG/TIFF/JPEG）。
