#!/usr/bin/env bash
# 把构建出的 .app 复制到 dist，并附上可审计的元信息。
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="$ROOT/dist"
APP="$ROOT/packages/ide_app/build/macos/Build/Products/Release/Fide.app"
VERSION="${1:-dev}"

[ -d "$APP" ] || { echo "找不到 $APP，请先构建 release" >&2; exit 1; }
mkdir -p "$OUT"
rm -rf "$OUT/Fide.app"
cp -R "$APP" "$OUT/Fide.app"
cat > "$OUT/BUILD_INFO.txt" <<EOF
Fide $VERSION
built: $(date -u +%Y-%m-%dT%H:%M:%SZ)
source: $(git -C "$ROOT" rev-parse --short HEAD 2>/dev/null || echo unknown)
license: MIT (app/templates/docs), Apache-2.0 (core/SDK/blocks)
EOF

# 发布产物版本必须与源码版本一致，避免「脚本读 0.2.0、app 内显示 0.1.0」。
BUNDLE_VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$OUT/Fide.app/Contents/Info.plist" 2>/dev/null || echo unknown)"
if [ "$BUNDLE_VERSION" != "$VERSION" ]; then
  echo "版本不一致：pubspec=$VERSION app=$BUNDLE_VERSION" >&2
  exit 1
fi
