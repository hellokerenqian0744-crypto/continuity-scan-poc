#!/usr/bin/env bash
# ==============================================================================
# 连续互通文档扫描极简验证原型 (Continuity Camera POC) 一键编译与运行脚本
# ==============================================================================

set -e

# 定位当前脚本所在目录
PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "${PROJECT_DIR}"

APP_NAME="ContinuityScanPOC"
APP_BUNDLE="${APP_NAME}.app"
BUILD_DIR="${PROJECT_DIR}/.build"
SCANS_DIR="${PROJECT_DIR}/scans"

echo "============================================================"
echo " 🚀 连续互通文档扫描极简验证原型 (Continuity Camera POC)"
echo "============================================================"
echo "📍 项目根目录: ${PROJECT_DIR}"
echo "📁 扫描输出目录: ${SCANS_DIR}"

# 1. 检查环境
if ! command -v swiftc >/dev/null 2>&1; then
    echo "❌ 错误: 未检测到 swiftc 编译器，请确保已安装 Xcode 或 Command Line Tools。"
    exit 1
fi

SWIFT_VERSION="$(swiftc --version | head -n 1)"
echo "🔨 编译器版本: ${SWIFT_VERSION}"

# 2. 准备目录
mkdir -p "${SCANS_DIR}"
mkdir -p "${BUILD_DIR}"
mkdir -p "${APP_BUNDLE}/Contents/MacOS"
mkdir -p "${APP_BUNDLE}/Contents/Resources"

# 3. 编译 Swift 源码
echo "⚙️ 正在编译 Swift / AppKit 原生代码..."
swiftc -O \
    -target arm64-apple-macos14.0 \
    -framework Cocoa \
    -framework QuartzCore \
    -framework PDFKit \
    "${PROJECT_DIR}"/Sources/*.swift \
    -o "${BUILD_DIR}/${APP_NAME}"

# 4. 构建 macOS .app Bundle
echo "📦 正在打包 macOS 应用程序包 (${APP_BUNDLE})..."
cp "${BUILD_DIR}/${APP_NAME}" "${APP_BUNDLE}/Contents/MacOS/${APP_NAME}"
cp "${PROJECT_DIR}/Resources/Info.plist" "${APP_BUNDLE}/Contents/Info.plist"
echo "APPL????" > "${APP_BUNDLE}/Contents/PkgInfo"

# 5. 对应用包执行本地临时签名 (满足 macOS 权限与安全机制)
echo "✍️ 正在进行应用代码签名..."
codesign -s - --force --deep "${APP_BUNDLE}" >/dev/null 2>&1

echo "✅ 编译与打包成功！"
echo ""
echo "------------------------------------------------------------"
echo " 📖 实际运行与测试指引："
echo " 1. 前置条件："
echo "    - 确保 Mac 与 iPhone 登录【相同 Apple ID】并开启双重认证；"
echo "    - 两台设备均开启【Wi-Fi】与【蓝牙】；"
echo "    - iPhone 保持【屏幕解锁】且距离 Mac 较近。"
echo " 2. 触发扫描："
echo "    - 点击窗口顶部「📷 扫描错题 (Continuity Camera)」按钮，或在画布任意位置右键；"
echo "    - 或点击顶部菜单栏「文件 (File)」->「从 iPhone 或 iPad 导入」；"
echo "    - 选择您的 iPhone ->「扫描文稿 (Scan Documents)」。"
echo " 3. 数据落盘："
echo "    - iPhone 自动唤起扫描仪，对准纸张完成扫描并点击「存储」；"
echo "    - Mac 程序将瞬间捕获 PDF / 图像数据流，自动保存到: ${SCANS_DIR}/"
echo "    - 窗口画布将即时预览 PDF / 图像，并可在 Finder 中直接定位。"
echo " 4. 离线/单机模拟测试："
echo "    - 若手边暂无已配对 iPhone，可点击窗口「🧪 模拟回传测试」按钮，"
echo "      验证从 NSPasteboard 解析 -> PDF 自动落盘 -> 视图渲染的完整数据闭环。"
echo "------------------------------------------------------------"
echo ""

if [ "$1" == "--build-only" ]; then
    echo "✨ 仅编译模式，已构建完成: ${APP_BUNDLE}"
    exit 0
fi

echo "🚀 正在启动应用程序..."
open --env SCANS_DIR="${SCANS_DIR}" "${APP_BUNDLE}"
echo "🎉 应用程序已在桌面唤起！"
