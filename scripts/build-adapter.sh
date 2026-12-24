#!/bin/bash
# 把 mediaremote-adapter 的源码编成 MediaRemoteAdapter.framework（Apple 芯片和 Intel 通用，最低 macOS 14）。
# 用法：bash scripts/build-adapter.sh <输出目录>
# 编译参数和上游 CMakeLists.txt 一致，只用 Xcode 命令行工具自带的 clang，不需要 cmake。
set -euo pipefail
[ $# = 1 ] || { echo "用法: build-adapter.sh <输出目录>" >&2; exit 2; }
cd "$(dirname "$0")/.."
SRC="$PWD/mediaremote-adapter"
[ -d "$SRC/src/adapter" ] || { echo "缺少 mediaremote-adapter 源码，先运行 scripts/setup.sh" >&2; exit 1; }
mkdir -p "$1"
FW="$(cd "$1" && pwd)/MediaRemoteAdapter.framework"
rm -rf "$FW"
mkdir -p "$FW/Versions/A/Headers" "$FW/Versions/A/Resources"
clang -dynamiclib -O2 -fobjc-arc -fvisibility=default \
  -arch arm64 -arch x86_64 -mmacosx-version-min=14.0 \
  -I "$SRC/include" -I "$SRC/src" \
  "$SRC"/src/adapter/*.m "$SRC"/src/private/*.m "$SRC"/src/utility/*.m \
  -framework Foundation -framework AppKit -framework UniformTypeIdentifiers \
  -install_name @rpath/MediaRemoteAdapter.framework/Versions/A/MediaRemoteAdapter \
  -o "$FW/Versions/A/MediaRemoteAdapter"
cp "$SRC/include/MediaRemoteAdapter.h" "$FW/Versions/A/Headers/"
cat > "$FW/Versions/A/Resources/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleExecutable</key><string>MediaRemoteAdapter</string>
  <key>CFBundleIdentifier</key><string>com.vandenbe.MediaRemoteAdapter</string>
  <key>CFBundleName</key><string>MediaRemoteAdapter</string>
  <key>CFBundlePackageType</key><string>FMWK</string>
  <key>CFBundleShortVersionString</key><string>0.1</string>
  <key>CFBundleVersion</key><string>0.1.0</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
</dict></plist>
PLIST
ln -s A "$FW/Versions/Current"
for item in MediaRemoteAdapter Headers Resources; do ln -s "Versions/Current/$item" "$FW/$item"; done
codesign --force --sign - "$FW"
