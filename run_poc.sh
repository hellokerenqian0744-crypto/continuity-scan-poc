#!/bin/bash
# 打包为 .app 后运行（Continuity Camera 菜单项需要真实 app 身份，裸二进制从终端启动不会出现）
set -e
cd "$(dirname "$0")"
APP=ScanPOC.app
rm -rf "$APP"; mkdir -p "$APP/Contents/MacOS"
swiftc -O main.swift -o "$APP/Contents/MacOS/ScanPOC"
cat > "$APP/Contents/Info.plist" <<PL
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>ScanPOC</string>
<key>CFBundleIdentifier</key><string>local.poc.continuityscan</string>
<key>CFBundleName</key><string>ScanPOC</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>NSPrincipalClass</key><string>NSApplication</string>
<key>NSCameraUsageDescription</key><string>Continuity Camera scan</string>
</dict></plist>
PL
codesign --force --sign - "$APP" >/dev/null 2>&1 || true
mkdir -p scans
# 以 cwd=本目录 启动，scans/ 落在此处
open -W --env SCANS_DIR="$PWD/scans" "$PWD/$APP"
