#!/usr/bin/env bash
# 一键构建 iOS IPA：
#   - 有证书 secrets → 签名构建 IPA
#   - 无证书 secrets → 未签名构建 .ipa（Windows 上可用 Sideloadly/AltStore 自签安装）
# 用法: bash scripts/build-ipa.sh
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PROJ="$ROOT/runtime/frameworks/runtime-src/proj.ios_mac"
OUT="$ROOT/out"
mkdir -p "$OUT/logs"

VERSION="${VERSION:-1.0.10}"
BUILD_NUMBER="${BUILD_NUMBER:-11}"
BUNDLE_ID="${BUNDLE_ID:-com.fengxin.qipai}"
DISPLAY_NAME="${DISPLAY_NAME:-封心棋牌}"
SCHEME="Fengxin"
APP_NAME="HelloJavascript-mobile"

echo "=== 版本: $VERSION ($BUILD_NUMBER)  BundleID=$BUNDLE_ID  签名=${BUILD_CERTIFICATE_BASE64:+是} ==="
xcodebuild -version || true

cd "$PROJ"

# 1) 注入版本号 / Bundle ID / 显示名
plutil -replace CFBundleIdentifier -string "$BUNDLE_ID" ios/Info.plist
plutil -replace CFBundleShortVersionString -string "$VERSION" ios/Info.plist
plutil -replace CFBundleVersion -string "$BUILD_NUMBER" ios/Info.plist
plutil -replace CFBundleDisplayName -string "$DISPLAY_NAME" ios/Info.plist
plutil -replace CFBundleName -string "$DISPLAY_NAME" ios/Info.plist

COMMON_SETTINGS=(
  -project HelloJavascript.xcodeproj
  -scheme "$SCHEME"
  -configuration Release
  -sdk iphoneos
  -destination 'generic/platform=iOS'
  -destination-timeout 60
  IPHONEOS_DEPLOYMENT_TARGET=12.0
  ARCHS=arm64
  ENABLE_BITCODE=NO
  ENABLE_USER_SCRIPT_SANDBOXING=NO
  SWIFT_VERSION=5.0
)

if [ -n "${BUILD_CERTIFICATE_BASE64:-}" ]; then
  echo "=== 签名构建（手动签名） ==="
  : "${TEAM_ID:?缺少 TEAM_ID secret}"
  PROFILE_SPEC="${PROVISIONING_PROFILE_SPECIFIER:-${PROFILE_UUID:-}}"
  : "${PROFILE_SPEC:?缺少 PROVISIONING_PROFILE_SPECIFIER（可用 install-signing.sh 打印的 UUID）}"
  IDENTITY="${CODE_SIGN_IDENTITY:-}"
  if [ -z "$IDENTITY" ]; then
    IDENTITY="$(security find-identity -v -p codesigning build.keychain | grep -m1 -o '"[^"]*"' | tr -d '"' || true)"
  fi
  echo "codesign identity: $IDENTITY"
  xcodebuild "${COMMON_SETTINGS[@]}" \
    -archivePath "$OUT/Fengxin.xcarchive" \
    archive \
    CODE_SIGN_STYLE=Manual \
    DEVELOPMENT_TEAM="$TEAM_ID" \
    CODE_SIGN_IDENTITY="$IDENTITY" \
    PROVISIONING_PROFILE_SPECIFIER="$PROFILE_SPEC" \
    PRODUCT_BUNDLE_IDENTIFIER="$BUNDLE_ID" \
    | tee "$OUT/logs/xcodebuild-archive.log"
  APP="$(find "$OUT/Fengxin.xcarchive/Products/Applications" -maxdepth 1 -name '*.app' | head -1)"
  [ -n "$APP" ] || { echo "未找到归档 app"; exit 1; }
  echo "[sign] app: $APP"
  echo "[sign] embedded profile: $APP/embedded.mobileprovision"
  IPA="$OUT/fengxin-qipai-signed-$VERSION-$BUILD_NUMBER.ipa"
else
  echo "=== 未签名构建（CODE_SIGNING_ALLOWED=NO） ==="
  xcodebuild "${COMMON_SETTINGS[@]}" \
    -derivedDataPath "$OUT/dd" \
    CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY="" \
    EXPANDED_CODE_SIGN_IDENTITY="" PROVISIONING_PROFILE_SPECIFIER="" \
    ENABLE_USER_SCRIPT_SANDBOXING=NO \
    build | tee "$OUT/logs/xcodebuild-unsigned.log"
  APP="$(find "$OUT/dd/Build/Products/Release-iphoneos" -maxdepth 1 -name '*.app' | head -1)"
  [ -n "$APP" ] || { echo "未找到 .app"; exit 1; }
  echo "[unsigned] app: $APP"
  IPA="$OUT/fengxin-qipai-unsigned-$VERSION-$BUILD_NUMBER.ipa"
fi

# 2) 打包 IPA（Payload 目录结构）
rm -rf "$OUT/Payload"
mkdir -p "$OUT/Payload"
cp -R "$APP" "$OUT/Payload/"
( cd "$OUT" && zip -qry "$IPA" Payload )
rm -rf "$OUT/Payload"
echo "[ipa] $(ls -lh "$IPA" | awk '{print $5, $9}')"
echo "[ipa] SHA256: $(shasum -a 256 "$IPA" | cut -d' ' -f1)"

# 3) 输出给 CI 的路径
if [ -n "${GITHUB_OUTPUT:-}" ]; then
  echo "ipa_path=$IPA" >> "$GITHUB_OUTPUT"
fi
