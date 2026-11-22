#!/usr/bin/env bash
# 统一桌面构建入口：macOS 本地产出 ZIP + DMG；Windows/Linux 直接产出可执行 bundle。
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP_DIR="$ROOT/packages/ide_app"
FLUTTER="${FLUTTER:-$(command -v flutter || true)}"
[ -x "$FLUTTER" ] || { echo "flutter not found; set FLUTTER=/path/to/flutter" >&2; exit 1; }
cd "$APP_DIR"
case "$(uname -s)" in
  Darwin) "$ROOT/scripts/release_macos.sh" ;;
  Linux)  "$FLUTTER" build linux --release ;;
  MINGW*|MSYS*|CYGWIN*)
    "$FLUTTER" build windows --release
    mkdir -p "$ROOT/dist"
    cp -R "$APP_DIR/build/windows/x64/runner/Release" "$ROOT/dist/Fide-windows-x64"
    ;;
  *) echo "Unsupported platform: $(uname -s)" >&2; exit 1 ;;
esac
