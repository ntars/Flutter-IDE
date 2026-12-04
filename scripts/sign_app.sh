#!/usr/bin/env bash
# 对 Fide.app 进行代码签名和公证。
# 此脚本仅生成，不执行（需人工确认并拥有 Developer ID 证书）。
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="$ROOT/dist"
APP="$OUT/Fide.app"

# 需要人工提供的变量：
# DEVELOPER_ID: "Developer ID Application: Your Name (TEAM_ID)"
# KEYCHAIN_PROFILE: 钥匙串配置名（可选，默认 System）

[ -d "$APP" ] || { echo "找不到 $APP，请先运行 release_macos.sh" >&2; exit 1; }

echo "==> 代码签名 Fide.app"
codesign --force --deep \
  --sign "${DEVELOPER_ID:?请设置 DEVELOPER_ID 环境变量}" \
  --timestamp \
  --options runtime \
  "$APP"

echo "==> 生成签名摘要"
codesign -d --verbose=4 "$APP" 2>&1 | head -20

echo "==> 生成签名报告"
cat > "$OUT/SIGNING_REPORT.txt" <<EOF
Fide $VERSION
signed: $(date -u +%Y-%m-%dT%H:%M:%SZ)
signer: $DEVELOPER_ID
source: $(git -C "$ROOT" rev-parse --short HEAD 2>/dev/null || echo unknown)
EOF

echo "签名完成。下一步：运行 notarize_app.sh 进行公证。"
