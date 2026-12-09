#!/usr/bin/env bash
# 生成 OTA 安装用 manifest.plist（企业签名/Ad-Hoc 分发）
# 需要环境变量: OTA_BASE_URL（IPA 所在的 HTTPS 目录，如 https://www.fengxin.fun/ios）
#              IPA_FILE（默认取 out 下最新的 signed ipa）
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="$ROOT/out"
BUNDLE_ID="${BUNDLE_ID:-com.fengxin.qipai}"
DISPLAY_NAME="${DISPLAY_NAME:-封心棋牌}"
VERSION="${VERSION:-1.0.10}"
BASE="${OTA_BASE_URL:-}"
IPA_FILE="${IPA_FILE:-$(ls -t "$OUT"/*.ipa 2>/dev/null | head -1 || true)}"

if [ -z "$BASE" ] || [ -z "$IPA_FILE" ]; then
  echo "[manifest] 跳过：需要 OTA_BASE_URL 与 out 下 ipa 文件"
  exit 0
fi
IPA_NAME="$(basename "$IPA_FILE")"
cat > "$OUT/manifest.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>items</key>
  <array>
    <dict>
      <key>assets</key>
      <array>
        <dict>
          <key>kind</key><string>software-package</string>
          <key>url</key><string>${BASE%/}/${IPA_NAME}</string>
        </dict>
      </array>
      <key>metadata</key>
      <dict>
        <key>bundle-identifier</key><string>${BUNDLE_ID}</string>
        <key>bundle-version</key><string>${VERSION}</string>
        <key>kind</key><string>software</string>
        <key>title</key><string>${DISPLAY_NAME}</string>
      </dict>
    </dict>
  </array>
</dict>
</plist>
PLIST
echo "[manifest] 已生成 out/manifest.plist → ${BASE%/}/${IPA_NAME}"
echo "下载页 a 标签示例: <a href=\"itms-services://?action=download-manifest&url=${BASE%/}/manifest.plist\">安装</a>"
