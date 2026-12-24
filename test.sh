#!/bin/bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd)"
cd "$ROOT"
export CLANG_MODULE_CACHE_PATH="$ROOT/.build/clang-cache"
export SWIFTPM_MODULECACHE_OVERRIDE="$ROOT/.build/swiftpm-cache"

DEV_DIR="$(xcode-select -p)"
FRAMEWORK_DIR="$DEV_DIR/Library/Developer/Frameworks"
EXTRA_FLAGS=()
if [ -d "$FRAMEWORK_DIR/Testing.framework" ]; then
  EXTRA_FLAGS+=(
    -Xswiftc "-F$FRAMEWORK_DIR"
    -Xlinker "-F$FRAMEWORK_DIR"
    -Xlinker -rpath -Xlinker "$FRAMEWORK_DIR"
  )
fi

swift test --disable-sandbox --build-system native --disable-xctest --enable-swift-testing "${EXTRA_FLAGS[@]}"
swift build --disable-sandbox --build-system native --product SubPulse
