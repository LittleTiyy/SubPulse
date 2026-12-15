#!/bin/bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP="$ROOT/dist/SubPulse.app"
cd "$ROOT"
export CLANG_MODULE_CACHE_PATH="$ROOT/.build/clang-cache"
export SWIFTPM_MODULECACHE_OVERRIDE="$ROOT/.build/swiftpm-cache"
swift build --disable-sandbox --build-system native -c release -Xswiftc -Onone --product SubPulse
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$ROOT/.build/release/SubPulse" "$APP/Contents/MacOS/SubPulse"
cp "$ROOT/Resources/Info.plist" "$APP/Contents/Info.plist"
cp "$ROOT/Resources/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"
mkdir -p "$APP/Contents/Resources/Brands"
cp "$ROOT/Resources/Brands/"*.png "$APP/Contents/Resources/Brands/" 2>/dev/null || true
codesign --force --deep --sign - "$APP"
printf '%s\n' "$APP"
