#!/usr/bin/env bash
# 从 Cocos Creator 2.4.11 安装包里取出 cocos2d-x 引擎（918MB，不进 git）
# 下载 644MB 大包容易被 CDN 重置（curl 92 / HTTP2 INTERNAL_ERROR），这里做断点续传重试。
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
EXPECTED=644091660

for i in $(seq 1 15); do
  if [ -f "$ZIP" ]; then
    SIZE=$(stat -f%z "$ZIP" 2>/dev/null || stat -c%s "$ZIP")
    if [ "$SIZE" -eq "$EXPECTED" ]; then
      echo "[engine] 已下载完整 ($SIZE bytes)"
      break
    fi
    echo "[engine] 已下载 $SIZE/$EXPECTED bytes，继续续传（第 $i 次尝试）..."
  else
    echo "[engine] 下载 Creator 2.4.11（约 644MB，第 $i 次尝试）..."
  fi
  # -C - 断点续传；--http1.1 规避 CDN 的 HTTP/2 reset；失败不退出，交给外层循环
  if curl -fL --http1.1 -C - --connect-timeout 30 --speed-limit 1024 --speed-time 60 \
       -o "$ZIP" "$ZIP_URL"; then
    :
  else
    echo "[engine] 本轮下载中断（curl exit=$?），5 秒后重试"
    sleep 5
  fi
done

SIZE=$(stat -f%z "$ZIP" 2>/dev/null || stat -c%s "$ZIP")
if [ "$SIZE" -ne "$EXPECTED" ]; then
  echo "[engine] 下载不完整: $SIZE/$EXPECTED" >&2
  exit 1
fi
echo "$ZIP_SHA  $ZIP" | shasum -a 256 -c -

rm -rf "$ROOT/runtime/frameworks/_creator_tmp"
mkdir -p "$ROOT/runtime/frameworks/_creator_tmp"
echo "[engine] 解压 resources/cocos2d-x ..."
unzip -q "$ZIP" 'resources/cocos2d-x/*' -d "$ROOT/runtime/frameworks/_creator_tmp"
mv "$ROOT/runtime/frameworks/_creator_tmp/resources/cocos2d-x" "$DEST"
rm -rf "$ROOT/runtime/frameworks/_creator_tmp"
echo "[engine] 完成: $(du -sh "$DEST" | cut -f1)"