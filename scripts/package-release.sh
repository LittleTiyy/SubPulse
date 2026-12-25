#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DIST="$ROOT/dist"
APP="$DIST/SubPulse.app"
VER="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$ROOT/Resources/Info.plist")"
BASE="SubPulse-${VER}-universal"

cd "$ROOT"

echo "==> Building arm64 slice..."
CLANG_MODULE_CACHE_PATH="$ROOT/.build/clang-cache-arm64" \
SWIFTPM_MODULECACHE_OVERRIDE="$ROOT/.build/swiftpm-cache-arm64" \
swift build --disable-sandbox --build-system native -c release -Xswiftc -Onone --arch arm64 --product SubPulse

echo "==> Building x86_64 slice..."
CLANG_MODULE_CACHE_PATH="$ROOT/.build/clang-cache-x86_64" \
SWIFTPM_MODULECACHE_OVERRIDE="$ROOT/.build/swiftpm-cache-x86_64" \
swift build --disable-sandbox --build-system native -c release -Xswiftc -Onone --arch x86_64 --product SubPulse

ARM_BIN="$ROOT/.build/arm64-apple-macosx/release/SubPulse"
X86_BIN="$ROOT/.build/x86_64-apple-macosx/release/SubPulse"

echo "==> Assembling universal SubPulse.app..."
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources/Brands"
lipo -create "$ARM_BIN" "$X86_BIN" -output "$APP/Contents/MacOS/SubPulse"
cp "$ROOT/Resources/Info.plist" "$APP/Contents/Info.plist"
cp "$ROOT/Resources/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"
cp "$ROOT/Resources/Brands/"*.png "$APP/Contents/Resources/Brands/" 2>/dev/null || true

codesign --force --deep --sign - "$APP"
codesign --verify --deep --strict "$APP"

echo "==> Creating ZIP..."
rm -f "$DIST/${BASE}.zip"
ditto -c -k --sequesterRsrc --keepParent "$APP" "$DIST/${BASE}.zip"

echo "==> Creating DMG..."
STAGE="$(mktemp -d /tmp/subpulse-dmg.XXXXXX)"
trap 'rm -rf "$STAGE"' EXIT
cp -R "$APP" "$STAGE/SubPulse.app"
ln -s /Applications "$STAGE/Applications"
rm -f "$DIST/${BASE}.dmg"
hdiutil create -volname "SubPulse ${VER}" -srcfolder "$STAGE" -ov -format UDZO "$DIST/${BASE}.dmg"
hdiutil verify "$DIST/${BASE}.dmg"

(cd "$DIST" && shasum -a 256 "${BASE}.dmg" "${BASE}.zip" > SHA256SUMS.txt)

echo "==> Done:"
lipo -info "$APP/Contents/MacOS/SubPulse"
ls -lh "$DIST/${BASE}.dmg" "$DIST/${BASE}.zip" "$DIST/SHA256SUMS.txt"
cat "$DIST/SHA256SUMS.txt"
