#!/usr/bin/env bash
# 发布 macOS 桌面包：release 构建 → ZIP → DMG，产物进 dist/（不入库）。
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP_DIR="$ROOT/packages/ide_app"
OUT="$ROOT/dist"
APP="$APP_DIR/build/macos/Build/Products/Release/Fide.app"
# HOME 可能被测试/CI 重定向；SDK 默认路径固定在真实用户目录，可用 FLUTTER 覆盖。
FLUTTER="${FLUTTER:-/Users/ntars/.local/flutter-3.50.0/bin/flutter}"
[ -x "$FLUTTER" ] || FLUTTER="${FLUTTER:-$(command -v flutter || true)}"
VERSION="$(sed -n 's/^version: *\([^ +]*\).*/\1/p' "$APP_DIR/pubspec.yaml" | head -1)"
[ -n "$VERSION" ] || VERSION="0.0.0"

export FLUTTER_SUPPRESS_ANALYTICS=true
# xcode-select 指向 Command Line Tools 时，flutter build 需要显式完整 Xcode。
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"

echo "==> 构建 Fide.app ($VERSION)"
cd "$APP_DIR"
"$FLUTTER" build macos --release --dart-define=FIDE_PROJECT_ROOT="$ROOT/templates/starter_app"

mkdir -p "$OUT"
"$ROOT/scripts/_stage_app.sh" "$VERSION"

echo "==> 生成 ZIP"
rm -f "$OUT/Fide-$VERSION-macos.zip"
(cd "$OUT" && zip -qry "Fide-$VERSION-macos.zip" "Fide.app")

echo "==> 生成 DMG"
rm -f "$OUT/Fide-$VERSION-macos.dmg"
hdiutil create -volname "Fide $VERSION" \
  -srcfolder "$OUT/Fide.app" -ov -format UDZO "$OUT/Fide-$VERSION-macos.dmg"

echo "发布产物："
ls -lh "$OUT/Fide-$VERSION-macos.zip" "$OUT/Fide-$VERSION-macos.dmg"
