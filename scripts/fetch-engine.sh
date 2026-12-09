#!/usr/bin/env bash
# 从 Cocos Creator 2.4.11 安装包里取出 cocos2d-x 引擎（918MB，不进 git）
# 用法: bash scripts/fetch-engine.sh
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DEST="$ROOT/runtime/frameworks/cocos2d-x"
ZIP_URL="${CREATOR_ZIP_URL:-https://download.cocos.com/CocosCreator/v2.4.11/CocosCreator-v2.4.11-win-20221230.zip}"
ZIP_SHA="${CREATOR_ZIP_SHA256:-8a2ee5c9d60289f0bde471d7829aa4c94d69ac529778547d85e9521d4d4006d0}"

if [ -f "$DEST/build/cocos2d_libs.xcodeproj/project.pbxproj" ]; then
  echo "[engine] 已存在 cocos2d-x 引擎，跳过: $DEST"
  exit 0
fi

TMP_DIR="${RUNNER_TEMP:-/tmp}"
ZIP="$TMP_DIR/CocosCreator-v2.4.11.zip"
if [ ! -f "$ZIP" ]; then
  echo "[engine] 下载 Creator 2.4.11（约 644MB，只需其中的 cocos2d-x 目录）..."
  curl -fL --retry 3 --retry-delay 3 -o "$ZIP" "$ZIP_URL"
fi
echo "$ZIP_SHA  $ZIP" | shasum -a 256 -c -

rm -rf "$ROOT/runtime/frameworks/_creator_tmp"
mkdir -p "$ROOT/runtime/frameworks/_creator_tmp"
echo "[engine] 解压 resources/cocos2d-x ..."
unzip -q "$ZIP" 'resources/cocos2d-x/*' -d "$ROOT/runtime/frameworks/_creator_tmp"
mv "$ROOT/runtime/frameworks/_creator_tmp/resources/cocos2d-x" "$DEST"
rm -rf "$ROOT/runtime/frameworks/_creator_tmp"
echo "[engine] 完成: $(du -sh "$DEST" | cut -f1)"
