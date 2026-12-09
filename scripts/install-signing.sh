#!/usr/bin/env bash
# 在 macOS runner 上安装 p12 证书 + mobileprovision 描述文件。
# 需要环境变量：
#   BUILD_CERTIFICATE_BASE64  p12 文件 Base64
#   P12_PASSWORD              p12 导出密码
#   PROVISIONING_PROFILE_BASE64  .mobileprovision Base64
#   PROVISIONING_PROFILE_SPECIFIER  与 profile 名称或 UUID 一致（用于 build setting）
#   KEYCHAIN_PASSWORD         临时钥匙串密码（可选）
#   TEAM_ID                   10 位 Team ID
set -euo pipefail
: "${BUILD_CERTIFICATE_BASE64:?缺少 BUILD_CERTIFICATE_BASE64}"
: "${P12_PASSWORD:?缺少 P12_PASSWORD}"
: "${PROVISIONING_PROFILE_BASE64:?缺少 PROVISIONING_PROFILE_BASE64}"
: "${PROVISIONING_PROFILE_SPECIFIER:?缺少 PROVISIONING_PROFILE_SPECIFIER}"

KEYCHAIN_PASSWORD="${KEYCHAIN_PASSWORD:-ci_keychain_password}"
CERT="$RUNNER_TEMP/build_certificate.p12"
PROFILE="$RUNNER_TEMP/profile.mobileprovision"

echo "$BUILD_CERTIFICATE_BASE64" | base64 -d > "$CERT"
echo "$PROVISIONING_PROFILE_BASE64" | base64 -d > "$PROFILE"

security create-keychain -p "$KEYCHAIN_PASSWORD" build.keychain
security set-keychain-settings -lut 21600 build.keychain
security unlock-keychain -p "$KEYCHAIN_PASSWORD" build.keychain
security import "$CERT" -k build.keychain -P "$P12_PASSWORD" -T /usr/bin/codesign -T /usr/bin/security
security set-key-partition-list -S apple-tool:,apple:,codesign: -s -k "$KEYCHAIN_PASSWORD" build.keychain >/dev/null
security list-keychains -d user -s build.keychain
security default-keychain -s build.keychain
security find-identity -v -p codesigning build.keychain | head -5

mkdir -p "$HOME/Library/MobileDevice/Provisioning Profiles"
cp "$PROFILE" "$HOME/Library/MobileDevice/Provisioning Profiles/"
PROFILE_PLIST="$RUNNER_TEMP/profile_decoded.plist"
security cms -D -i "$PROFILE" > "$PROFILE_PLIST"
PROFILE_UUID="$(plutil -extract UUID raw -o - "$PROFILE_PLIST")"
PROFILE_NAME="$(plutil -extract Name raw -o - "$PROFILE_PLIST")"
echo "[sign] profile UUID=$PROFILE_UUID  Name=$PROFILE_NAME"
if [ -n "${GITHUB_ENV:-}" ]; then
  echo "PROFILE_UUID=$PROFILE_UUID" >> "$GITHUB_ENV"
  echo "PROFILE_NAME=$PROFILE_NAME" >> "$GITHUB_ENV"
fi
# 若外部没有提供 specifier，用 UUID；工作流里已经要求提供
echo "[sign] 证书与描述文件安装完成"
