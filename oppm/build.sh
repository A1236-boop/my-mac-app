#!/bin/bash
set -e
P="$(cd "$(dirname "$0")" && pwd)"
APP="/Applications/一页纸项目管理.app"
OUT="$P/Output/一页纸项目管理.app"

echo "==> 编译 SwiftUI 应用"
mkdir -p "$OUT/Contents/MacOS" "$OUT/Contents/Resources"
swiftc -O -swift-version 5 -parse-as-library "$P"/Sources/*.swift -o "$OUT/Contents/MacOS/OPPMStudio"
cp "$P/Info.plist" "$OUT/Contents/Info.plist"
if [ -f "$P/Assets/AppIcon.icns" ]; then
  cp "$P/Assets/AppIcon.icns" "$OUT/Contents/Resources/AppIcon.icns"
fi

echo "==> 安装到 /Applications"
rm -rf "$APP"
cp -R "$OUT" "$APP"

echo "==> 完成: $APP"
echo "版本: $(plutil -p "$APP/Contents/Info.plist" | grep CFBundleShortVersionString)"
