#!/bin/bash
# 编译并运行；扫描结果保存到当前目录 ./scans/
set -e
cd "$(dirname "$0")"
swiftc -O main.swift -o scan_poc
./scan_poc
